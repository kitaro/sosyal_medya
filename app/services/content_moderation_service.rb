class ContentModerationService
  Result = Struct.new(:flagged, :source, :reason, :details, keyword_init: true) do
    def flagged? = flagged
  end

  SAFE_RESULT = Result.new(flagged: false, source: nil, reason: nil, details: {}).freeze

  # Google Vision SafeSearch eşikleri — LIKELY ve VERY_LIKELY flaglenir
  VISION_FLAGGED_LEVELS = %w[LIKELY VERY_LIKELY].freeze

  # OpenAI Moderation API — kendi skor eşiklerimiz
  # OpenAI'ın varsayılan eşikleri çok düşük olabiliyor ve politik/günlük metinlerde
  # false positive üretiyor. Kendi eşiklerimizle kontrol ediyoruz.
  OPENAI_SCORE_THRESHOLDS = {
    'sexual'                 => 0.70,
    'sexual/minors'          => 0.50,
    'hate'                   => 0.75,
    'hate/threatening'       => 0.60,
    'harassment'             => 0.75,
    'harassment/threatening'  => 0.60,
    'self-harm'              => 0.70,
    'self-harm/intent'       => 0.60,
    'self-harm/instructions' => 0.60,
    'violence'               => 0.75,
    'violence/graphic'       => 0.70,
  }.freeze

  def initialize(post)
    @post = post
  end

  # Senkron yerel filtre — controller'dan kaydetmeden önce çağrılır
  def self.quick_check(text)
    return SAFE_RESULT if text.blank?

    new(nil).send(:check_local_filter, text)
  end

  # Asenkron tam kontrol — ModerationJob'dan çağrılır (OpenAI + Vision)
  def check!
    moderation = @post.content_moderation || @post.create_content_moderation!(status: 'pending')

    # 1. OpenAI Moderation API (detaylı metin analizi)
    # Not: Yerel kelime listesi controller'da senkron kontrol edilir
    if @post.content.present? && openai_configured?
      result = check_openai(@post.content)
      return flag!(moderation, result) if result.flagged?
    end

    # 3. Google Cloud Vision SafeSearch (resim analizi)
    if vision_configured?
      @post.post_images.each do |image|
        result = check_image(image.image_url)
        return flag!(moderation, result) if result.flagged?
      end
    end

    # Tüm kontroller geçti
    moderation.update!(status: 'approved')
  end

  private

  # ─── Yerel Kelime Listesi ───

  def check_local_filter(text)
    normalized = normalize_text(text)

    word_lists.each do |category, words|
      words.each do |word|
        if word_boundary_match?(normalized, word)
          return Result.new(
            flagged: true,
            source: 'local_filter',
            reason: category,
            details: { matched_word: word, category: category }
          )
        end
      end
    end

    SAFE_RESULT
  end

  # Unicode-aware kelime sınırı kontrolü
  # .include? yerine kullanılır — "kazananı" içinde "ananı" gibi false positive'leri önler
  # \p{L} tüm Unicode harfleri kapsar (ı, ş, ğ, ü, ö, ç dahil)
  def word_boundary_match?(text, word)
    pattern = /(?<!\p{L})#{Regexp.escape(word)}(?!\p{L})/
    text.match?(pattern)
  end

  def normalize_text(text)
    text.downcase(:turkic)
        .gsub(/[0-9]/, '')          # rakamları kaldır
        .gsub(/(.)\1{2,}/, '\1\1') # tekrarlayan harfleri azalt (fuuuck → fuuck)
        .strip
  end

  def word_lists
    @word_lists ||= begin
      lists = {}
      Dir.glob(Rails.root.join('config/moderation/profanity_*.yml')).each do |file|
        data = YAML.load_file(file) || {}
        data.each do |category, words|
          lists[category] ||= []
          lists[category].concat(Array(words).map(&:downcase))
        end
      end
      lists.transform_values!(&:uniq)
      lists
    end
  end

  # ─── OpenAI Moderation API ───

  def check_openai(text)
    client = OpenAI::Client.new
    response = client.moderations(parameters: { input: text })

    result = response.dig('results', 0)
    return SAFE_RESULT unless result

    scores = result['category_scores'] || {}

    # Önemli skorları logla (> 0.1 olanlar)
    notable = scores.select { |_, v| v.to_f > 0.1 }
    if notable.any?
      post_id = @post&.id || 'N/A'
      Rails.logger.info "[Moderation] Post ##{post_id} OpenAI flagged=#{result['flagged']} scores: #{notable.map { |k, v| "#{k}=#{v.round(3)}" }.join(', ')}"
    end

    # Kendi eşik değerlerimize göre kontrol et — OpenAI'ın flagged değerine körü körüne güvenmiyoruz
    exceeded = scores.select do |category, score|
      threshold = OPENAI_SCORE_THRESHOLDS[category] || 0.70
      score.to_f >= threshold
    end

    if exceeded.any?
      top_category = exceeded.max_by { |_, score| score.to_f }.first
      reason = map_openai_category(top_category)

      Result.new(
        flagged: true,
        source: 'openai',
        reason: reason,
        details: {
          openai_categories: exceeded.keys,
          openai_scores: exceeded.transform_values { |v| v.to_f.round(4) },
          top_category: top_category
        }
      )
    else
      SAFE_RESULT
    end
  rescue => e
    Rails.logger.error "[Moderation] OpenAI API error: #{e.message}"
    SAFE_RESULT # API hatası durumunda engelleme
  end

  def map_openai_category(category)
    case category
    when /hate/           then 'hate_speech'
    when /sexual/         then 'sexual'
    when /violence/       then 'violence'
    when /self-harm/      then 'self_harm'
    when /harassment/     then 'harassment'
    else category.tr('/', '_')
    end
  end

  # ─── Google Cloud Vision SafeSearch ───

  def check_image(image_url)
    require 'google/cloud/vision'

    client = Google::Cloud::Vision.image_annotator
    response = client.safe_search_detection(image: image_url)

    safe_search = response.responses.first&.safe_search_annotation
    return SAFE_RESULT unless safe_search

    flagged_categories = {}
    %i[adult violence racy].each do |category|
      level = safe_search.send(category).to_s
      if VISION_FLAGGED_LEVELS.include?(level)
        flagged_categories[category] = level
      end
    end

    if flagged_categories.any?
      top_category = flagged_categories.keys.first.to_s
      Result.new(
        flagged: true,
        source: 'google_vision',
        reason: top_category,
        details: {
          safe_search: {
            adult: safe_search.adult.to_s,
            violence: safe_search.violence.to_s,
            racy: safe_search.racy.to_s,
            medical: safe_search.medical.to_s
          },
          flagged_categories: flagged_categories.transform_keys(&:to_s)
        }
      )
    else
      SAFE_RESULT
    end
  rescue => e
    Rails.logger.error "[Moderation] Google Vision API error: #{e.message}"
    SAFE_RESULT
  end

  # ─── Ortak ───

  def flag!(moderation, result)
    moderation.update!(
      status: 'rejected',
      flagged_by: result.source,
      rejection_reason: result.reason,
      details: result.details
    )

    @post.soft_delete!

    NotificationService.notify(
      recipient: @post.user,
      actor: system_user,
      notifiable: @post,
      type: 'content_moderated'
    )
  end

  def system_user
    @system_user ||= User.find_by(username: 'system') || User.where(is_admin: true).first
  end

  def openai_configured?
    Rails.application.credentials.dig(:openai, :api_key).present?
  end

  def vision_configured?
    Rails.application.credentials.dig(:google_cloud, :project_id).present? ||
      ENV['GOOGLE_CLOUD_PROJECT'].present?
  end
end
