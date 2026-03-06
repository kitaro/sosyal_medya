# db/seeds.rb
# Gerçekçi demo verisi — kuluçka/yatırımcı sunumu için

puts "🗑️  Cleaning database..."
# TRUNCATE CASCADE ile FK sorunlarından kaçın
tables_to_clean = %w[
  nexus_entities_entity_connections nexus_entities_entity_memberships nexus_entities_entities
  content_moderations reports post_hashtags post_media
  message_reactions message_images messages conversation_participants conversations
  notifications bookmarks reposts likes comments post_images post_categories posts
  followships username_histories user_tokens user_login_logs
  user_stats user_preferences user_profiles users
]
ActiveRecord::Base.connection.execute("TRUNCATE TABLE #{tables_to_clean.join(', ')} CASCADE")
# Kullanıcı kategorilerini sil, sistem kategorilerini koru
Category.where.not(user_id: nil).delete_all
puts "✅ Database cleaned (system categories preserved)"

# ─────────────────────────────────────────────
# 1. SYSTEM CATEGORIES
# ─────────────────────────────────────────────
puts "\n🏷️  Creating system categories..."
system_categories = [
  { name: 'General', slug: 'genel', description: 'General posts', color: '#6B7280', icon: '📌',
    name_translations: { 'tr' => 'Genel', 'en' => 'General' },
    description_translations: { 'tr' => 'Genel paylaşımlar', 'en' => 'General posts' } },
  { name: 'Technology', slug: 'technology', description: 'All about tech', color: '#2196F3', icon: '💻',
    name_translations: { 'tr' => 'Teknoloji', 'en' => 'Technology' },
    description_translations: { 'tr' => 'Teknoloji hakkında her şey', 'en' => 'All about tech' } },
  { name: 'Sports', slug: 'sports', description: 'Sports and fitness', color: '#4CAF50', icon: '⚽',
    name_translations: { 'tr' => 'Spor', 'en' => 'Sports' },
    description_translations: { 'tr' => 'Spor ve fitness', 'en' => 'Sports and fitness' } },
  { name: 'Art', slug: 'art', description: 'Creative arts', color: '#9C27B0', icon: '🎨',
    name_translations: { 'tr' => 'Sanat', 'en' => 'Art' },
    description_translations: { 'tr' => 'Yaratıcı sanatlar', 'en' => 'Creative arts' } },
  { name: 'Music', slug: 'music', description: 'Music and sound', color: '#FF9800', icon: '🎵',
    name_translations: { 'tr' => 'Müzik', 'en' => 'Music' },
    description_translations: { 'tr' => 'Müzik ve ses', 'en' => 'Music and sound' } },
  { name: 'Food', slug: 'food', description: 'Food and recipes', color: '#F44336', icon: '🍕',
    name_translations: { 'tr' => 'Yemek', 'en' => 'Food' },
    description_translations: { 'tr' => 'Yemek ve tarifler', 'en' => 'Food and recipes' } },
  { name: 'Travel', slug: 'travel', description: 'Travel and adventure', color: '#00BCD4', icon: '✈️',
    name_translations: { 'tr' => 'Seyahat', 'en' => 'Travel' },
    description_translations: { 'tr' => 'Seyahat ve macera', 'en' => 'Travel and adventure' } },
  { name: 'Photography', slug: 'photography', description: 'Photos and cameras', color: '#607D8B', icon: '📷',
    name_translations: { 'tr' => 'Fotoğrafçılık', 'en' => 'Photography' },
    description_translations: { 'tr' => 'Fotoğraf ve kameralar', 'en' => 'Photos and cameras' } },
  { name: 'Gaming', slug: 'gaming', description: 'Video games', color: '#E91E63', icon: '🎮',
    name_translations: { 'tr' => 'Oyun', 'en' => 'Gaming' },
    description_translations: { 'tr' => 'Video oyunları', 'en' => 'Video games' } },
  { name: 'Books', slug: 'books', description: 'Books and reading', color: '#795548', icon: '📚',
    name_translations: { 'tr' => 'Kitaplar', 'en' => 'Books' },
    description_translations: { 'tr' => 'Kitaplar ve okuma', 'en' => 'Books and reading' } },
  { name: 'Movies', slug: 'movies', description: 'Films and cinema', color: '#FF5722', icon: '🎬',
    name_translations: { 'tr' => 'Filmler', 'en' => 'Movies' },
    description_translations: { 'tr' => 'Film ve sinema', 'en' => 'Films and cinema' } }
]

cats = {}
system_categories.each do |cat_data|
  cat = Category.find_or_create_by!(slug: cat_data[:slug]) do |c|
    c.assign_attributes(cat_data.merge(user_id: nil))
  end
  cat.update!(name_translations: cat_data[:name_translations], description_translations: cat_data[:description_translations])
  cats[cat_data[:slug]] = cat
end
puts "✅ System categories: #{Category.system.count}"

# ─────────────────────────────────────────────
# 2. USERS
# ─────────────────────────────────────────────
puts "\n👥 Creating users..."

USER_DATA = [
  { username: 'engindemir', email: 'engin@example.com', is_admin: true,
    profile: { full_name: 'Engin Demir', bio: 'Full-stack developer. Ruby on Rails & React. Açık kaynak tutkunu.', motto: 'Kod yazarak dünyayı değiştir.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1995-03-15', website: 'https://engindemir.dev' } },
  { username: 'aysekaya', email: 'ayse@example.com',
    profile: { full_name: 'Ayşe Kaya', bio: 'UX/UI tasarımcı. Minimalizm ve kullanıcı odaklı tasarım.', motto: 'Tasarım, problemleri görünmez kılmaktır.', city: 'Ankara', country: 'TR', gender: 'female', birth_date: '1993-07-22' } },
  { username: 'mehmetyilmaz', email: 'mehmet@example.com',
    profile: { full_name: 'Mehmet Yılmaz', bio: 'Backend developer @startup. Microservices, Kubernetes, Go.', motto: 'Basitlik, karmaşıklığın en üst noktasıdır.', city: 'Izmir', country: 'TR', gender: 'male', birth_date: '1990-11-08' } },
  { username: 'zeynepozturk', email: 'zeynep@example.com',
    profile: { full_name: 'Zeynep Öztürk', bio: 'Data scientist. Python, ML, yapay zeka araştırmacısı.', motto: 'Veri konuşur, gerisini biz dinleriz.', city: 'Istanbul', country: 'TR', gender: 'female', birth_date: '1997-01-30' } },
  { username: 'ali_celik', email: 'ali@example.com',
    profile: { full_name: 'Ali Çelik', bio: 'Mobil uygulama geliştirici. Flutter & Swift. App Store\'da 3 uygulama.', motto: 'Her büyük iş küçük bir adımla başlar.', city: 'Bursa', country: 'TR', gender: 'male', birth_date: '1994-05-12' } },
  { username: 'elifcan', email: 'elif@example.com',
    profile: { full_name: 'Elif Can', bio: 'Fotoğrafçı ve dijital sanatçı. Doğa ve sokak fotoğrafçılığı.', motto: 'Her kare bir hikaye anlatır.', city: 'Antalya', country: 'TR', gender: 'female', birth_date: '1996-09-18' } },
  { username: 'burakhan', email: 'burak@example.com',
    profile: { full_name: 'Burak Han', bio: 'DevOps engineer. AWS, Terraform, Docker. Altyapı otomasyonu.', motto: 'Otomasyon, geliştiricinin en iyi arkadaşıdır.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1991-12-03' } },
  { username: 'serapgunes', email: 'serap@example.com',
    profile: { full_name: 'Serap Güneş', bio: 'Frontend developer. React, TypeScript, CSS sanatı. Erişilebilirlik savunucusu.', motto: 'Herkes için web.', city: 'Ankara', country: 'TR', gender: 'female', birth_date: '1998-04-25' } },
  { username: 'canpolat', email: 'can@example.com',
    profile: { full_name: 'Can Polat', bio: 'Oyun geliştiricisi. Unity, C#. İndie oyun stüdyosu kurucusu.', motto: 'Oyun oynamak güzel, yapmak daha güzel.', city: 'Eskisehir', country: 'TR', gender: 'male', birth_date: '1999-02-14' } },
  { username: 'deryaaktas', email: 'derya@example.com',
    profile: { full_name: 'Derya Aktaş', bio: 'Siber güvenlik uzmanı. Penetrasyon testi, güvenlik denetimi.', motto: 'Güvenlik bir ürün değil, bir süreçtir.', city: 'Istanbul', country: 'TR', gender: 'female', birth_date: '1992-08-07' } },
  { username: 'omerfaruk', email: 'omer@example.com',
    profile: { full_name: 'Ömer Faruk Demir', bio: 'Startup kurucusu. Edtech alanında çalışıyor. Y Combinator hayali.', motto: 'Hayal et, yap, gönder.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1993-06-20' } },
  { username: 'nurayildiz', email: 'nura@example.com',
    profile: { full_name: 'Nura Yıldız', bio: 'Teknik yazar ve eğitimci. Yazılım eğitimi içerikleri üretiyorum.', motto: 'Öğrenmek paylaşmakla güzeldir.', city: 'Konya', country: 'TR', gender: 'female', birth_date: '1995-10-11' } },
  { username: 'kerembal', email: 'kerem@example.com',
    profile: { full_name: 'Kerem Bal', bio: 'Blockchain developer. Solidity, Rust. Web3 meraklısı.', motto: 'Merkezi olmayan gelecek.', city: 'Izmir', country: 'TR', gender: 'male', birth_date: '1997-03-28' } },
  { username: 'gulcinkara', email: 'gulcin@example.com',
    profile: { full_name: 'Gülçin Kara', bio: 'Product manager. Agile, kullanıcı araştırması, büyüme stratejisi.', motto: 'Kullanıcıyı dinle, veriyi takip et.', city: 'Ankara', country: 'TR', gender: 'female', birth_date: '1994-12-05' } },
  { username: 'yusufarslan', email: 'yusuf@example.com',
    profile: { full_name: 'Yusuf Arslan', bio: 'Embedded systems engineer. IoT, Arduino, Raspberry Pi.', motto: 'Donanım yazılımla buluşunca sihir olur.', city: 'Kayseri', country: 'TR', gender: 'male', birth_date: '1991-01-17' } },
  { username: 'iremdeniz', email: 'irem@example.com',
    profile: { full_name: 'İrem Deniz', bio: 'QA engineer. Test otomasyonu, Selenium, Cypress. Kalite tutkunu.', motto: 'Hata bulmak, hata yapmaktan zordur.', city: 'Istanbul', country: 'TR', gender: 'female', birth_date: '1996-07-09' } },
  { username: 'emrecan', email: 'emre@example.com',
    profile: { full_name: 'Emre Can Yıldırım', bio: 'Müzisyen ve yazılımcı. Gündüz kod, gece gitar.', motto: 'Hayat bir compile hatasıdır, debug etmeye devam.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1998-11-22' } },
  { username: 'halenur', email: 'hale@example.com',
    profile: { full_name: 'Hale Nur Şahin', bio: 'Cloud architect. GCP, multi-cloud stratejileri. Women in Tech topluluğu.', motto: 'Bulutların üstüne çık.', city: 'Ankara', country: 'TR', gender: 'female', birth_date: '1993-04-16' } },
  { username: 'batuhan_dev', email: 'batuhan@example.com',
    profile: { full_name: 'Batuhan Aydın', bio: 'Open source contributor. Linux, Neovim, Rust. Terminal hayatı.', motto: 'btw I use Arch.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1999-08-30' } },
  { username: 'melisakoc', email: 'melisa@example.com',
    profile: { full_name: 'Melisa Koç', bio: 'Seyahat ve yemek bloggerı. 30 ülke gezdim. Lezzet avcısı.', motto: 'Dünya bir mutfak, her ülke bir tarif.', city: 'Antalya', country: 'TR', gender: 'female', birth_date: '1995-02-08' } },
  { username: 'tarikozkan', email: 'tarik@example.com',
    profile: { full_name: 'Tarık Özkan', bio: 'Spor ve fitness tutkunu. CrossFit antrenörü. Sağlıklı yaşam.', motto: 'Bugün bir adım daha ileri.', city: 'Izmir', country: 'TR', gender: 'male', birth_date: '1992-06-14' } },
  { username: 'sudenaz', email: 'sude@example.com',
    profile: { full_name: 'Sude Naz Eren', bio: 'Film eleştirmeni ve senaryo yazarı. Sinema benim nefesim.', motto: 'Her film bir yaşanmamış hayattır.', city: 'Istanbul', country: 'TR', gender: 'female', birth_date: '1997-09-03' } },
  { username: 'hakancetin', email: 'hakan@example.com',
    profile: { full_name: 'Hakan Çetin', bio: 'Kitap kurdu. Yılda 50+ kitap. Bilim kurgu ve felsefe.', motto: 'Bir kitap, bin hayat.', city: 'Bursa', country: 'TR', gender: 'male', birth_date: '1990-03-21' } },
  { username: 'pinaraydin', email: 'pinar@example.com',
    profile: { full_name: 'Pınar Aydın', bio: 'AI researcher. NLP, LLM fine-tuning, transformer mimarileri.', motto: 'Yapay zeka insanlık için çalışmalı.', city: 'Istanbul', country: 'TR', gender: 'female', birth_date: '1996-12-19' } },
  { username: 'oguzhan_k', email: 'oguzhan@example.com',
    profile: { full_name: 'Oğuzhan Koç', bio: 'E-ticaret girişimcisi. Shopify, dijital pazarlama, SEO.', motto: 'Her gün bir şey sat, her gün bir şey öğren.', city: 'Istanbul', country: 'TR', gender: 'male', birth_date: '1994-07-27' } },
]

users = {}
USER_DATA.each do |data|
  user = User.create!(
    username: data[:username],
    email: data[:email],
    password: 'Password1',
    password_confirmation: 'Password1',
    email_verified: true,
    is_admin: data[:is_admin] || false,
    last_seen_at: rand(0..120).minutes.ago
  )

  profile = data[:profile]
  user.user_profile.update!(
    full_name: profile[:full_name],
    bio: profile[:bio],
    motto: profile[:motto],
    city: profile[:city],
    country: profile[:country],
    gender: profile[:gender],
    birth_date: profile[:birth_date]
  )

  users[data[:username]] = user
  print '.'
end
puts "\n✅ Users: #{User.count}"

# ─────────────────────────────────────────────
# 3. FOLLOWSHIPS
# ─────────────────────────────────────────────
puts "\n🤝 Creating followships..."

user_list = users.values
user_list.each do |user|
  others = (user_list - [user]).sample(rand(5..15))
  others.each do |other|
    Followship.find_or_create_by!(follower: user, followed: other) do |f|
      f.status = 'accepted'
    end
  end
end
puts "✅ Followships: #{Followship.count}"

# ─────────────────────────────────────────────
# 4. POSTS
# ─────────────────────────────────────────────
puts "\n📝 Creating posts..."

POSTS = [
  # Teknoloji
  { user: 'engindemir', cat: 'technology', content: "Rails 8.1 ile Solid Queue gerçekten oyun değiştirici. Redis'e ihtiyaç duymadan arka plan işleri çalıştırabilmek, küçük ekipler için büyük avantaj. Altyapı karmaşıklığını azaltmak her zaman doğru yoldur." },
  { user: 'engindemir', cat: 'technology', content: "TypeScript'te generic type'lar ilk başta karmaşık görünüyor ama bir kez kavradığınızda kod kalitesi inanılmaz artıyor. Tip güvenliği sadece hata yakalamak değil, kodu belgelemektir." },
  { user: 'mehmetyilmaz', cat: 'technology', content: "Kubernetes'te HPA (Horizontal Pod Autoscaler) ile trafik spike'larını %99.9 uptime ile karşılıyoruz. Ama unutmayın: K8s her proje için doğru değil. Bazen basit bir VPS yeterli." },
  { user: 'mehmetyilmaz', cat: 'technology', content: "Go ile yazdığım CLI tool, Python versiyonundan 40x daha hızlı çalışıyor. Performans kritik araçlarda derlenmiş diller hala çok önemli." },
  { user: 'burakhan', cat: 'technology', content: "Terraform ile altyapıyı kod olarak yönetmek, manuel konfigürasyon kaosundan kurtarıyor. Infrastructure as Code sadece bir yaklaşım değil, bir kültür değişikliği." },
  { user: 'burakhan', cat: 'technology', content: "Docker container boyutlarını optimize etmek için multi-stage build kullanın. Production image'ımız 1.2GB'dan 89MB'a düştü. Her MB önemli." },
  { user: 'serapgunes', cat: 'technology', content: "CSS Grid ve Flexbox birlikte kullanıldığında responsive tasarım çok kolay. Media query yazmadan önce bu ikisinin gücünü keşfedin." },
  { user: 'serapgunes', cat: 'technology', content: "Web erişilebilirliği (a11y) lüks değil, zorunluluk. ARIA label'ları, renk kontrastı, klavye navigasyonu — bunlar herkese ulaşmak için şart." },
  { user: 'batuhan_dev', cat: 'technology', content: "Neovim + Telescope + LSP = IDE'ye gerek yok. Terminal'den çıkmadan her şeyi yapabilirsiniz. Evet, vscode güzel ama terminal hayatı bambaşka." },
  { user: 'batuhan_dev', cat: 'technology', content: "Rust'ın ownership modeli ilk hafta zor geliyor ama sonra C'de memory leak ile uğraştığınız her anı hatırlayıp şükrediyorsunuz." },
  { user: 'zeynepozturk', cat: 'technology', content: "Veri biliminde en çok vakit alan şey model eğitmek değil, veriyi temizlemek. İyi bir pipeline, iyi bir modelden daha değerli." },
  { user: 'kerembal', cat: 'technology', content: "Smart contract güvenliği şaka kaldırmaz. Mainnet'e deploy etmeden önce en az 2 bağımsız audit yaptırın. Bir reentrancy bug'ı milyonlara mal olabilir." },
  { user: 'pinaraydin', cat: 'technology', content: "GPT-4'ten sonra fine-tuning yaklaşımı değişti. Artık prompt engineering + RAG, çoğu use case için yeterli. Her şey için model eğitmeye gerek yok." },
  { user: 'halenur', cat: 'technology', content: "Multi-cloud stratejisi kulağa harika geliyor ama operasyonel karmaşıklığı 3 katına çıkarıyor. Gerçekten ihtiyacınız var mı, tekrar düşünün." },
  { user: 'ali_celik', cat: 'technology', content: "Flutter ile hem iOS hem Android'e tek codebase'den uygulama geliştirmek harika. Ama native performans gerekiyorsa Swift/Kotlin hala kral." },
  { user: 'deryaaktas', cat: 'technology', content: "Bug bounty programlarına katılmak, siber güvenlik öğrenmenin en pratik yolu. Gerçek sistemler üzerinde çalışarak öğrenirsiniz." },
  { user: 'yusufarslan', cat: 'technology', content: "Raspberry Pi 5 ile ev otomasyonu projesi yapıyorum. Sıcaklık, nem, hava kalitesi sensörleri + Grafana dashboard. Toplam maliyet: 500 TL." },
  { user: 'iremdeniz', cat: 'technology', content: "Cypress ile E2E test yazmak, Selenium'a göre çok daha keyifli. Tarayıcı içinde debug edebilmek büyük avantaj." },
  { user: 'omerfaruk', cat: 'technology', content: "MVP geliştirirken en büyük hata: her şeyi mükemmel yapmaya çalışmak. İlk versiyonda utanmıyorsanız, çok geç gönderdiniz demektir." },
  { user: 'nurayildiz', cat: 'technology', content: "Yazılım eğitiminde en etkili yöntem: yaparak öğrenmek. 100 saat video izlemek yerine 10 saat kod yazmak çok daha verimli." },

  # Sanat & Fotoğrafçılık
  { user: 'elifcan', cat: 'art', content: "Kapadokya'da gün doğumu çekimi yaptım. Balonların altın ışıkla buluştuğu o an, fotoğrafçılığa neden başladığımı bir kez daha hatırlattı." },
  { user: 'elifcan', cat: 'photography', content: "Street photography'de en önemli şey sabır. Doğru anı beklemek, 100 kare çekmekten daha değerli. Bir kare yeterli." },
  { user: 'elifcan', cat: 'art', content: "Dijital sanat ve geleneksel sanat tartışması anlamsız. İkisi de ifade aracı. Önemli olan ne söylediğin, nasıl söylediğin değil." },

  # Müzik
  { user: 'emrecan', cat: 'music', content: "Akşam stüdyoda akustik gitar kaydı yaptık. Lo-fi ambient bir parça oluştu. Bazen en güzel müzik, en az notayla yapılır." },
  { user: 'emrecan', cat: 'music', content: "Ableton Live 12 ile production workflow'um çok hızlandı. MIDI editing iyileştirmeleri tek başına upgrade'e değer." },

  # Yemek & Seyahat
  { user: 'melisakoc', cat: 'food', content: "İstanbul'un en iyi balık ekmeği Eminönü'nde değil, Karaköy'de gizli bir tekne restaurantında. Sormayın, gidin bulun." },
  { user: 'melisakoc', cat: 'travel', content: "Kapadokya'dan Pamukkale'ye 10 günlük road trip rotası hazırladım. Güzergah: Nevşehir → Konya → Eğirdir → Burdur → Denizli. Her durak ayrı güzel." },
  { user: 'melisakoc', cat: 'food', content: "Evde sourdough ekmek yapmayı öğrendim. 3 ay starter beslemek sabır istiyor ama sonuç inanılmaz. Fırıncılara saygım arttı." },
  { user: 'melisakoc', cat: 'travel', content: "Gürcistan, Türkiye'den uçakla 1.5 saat. Tiflis'in sokak yemekleri, şarap kültürü ve misafirperverliği sizi şaşırtacak. Bütçe dostu bir tatil için ideal." },

  # Spor
  { user: 'tarikozkan', cat: 'sports', content: "Bugün 5K koşu rekorumu kırdım: 21:43. 3 ay önce 28 dakikada koşuyordum. Düzenli antrenmanın gücü tartışılmaz." },
  { user: 'tarikozkan', cat: 'sports', content: "CrossFit WOD: 21-15-9 Thrusters + Pull-ups. Süre: 8:47. Nefes kesici ama bitirmenin verdiği his paha biçilemez." },
  { user: 'tarikozkan', cat: 'sports', content: "Beslenme ipucu: Antrenman sonrası 30 dakika içinde protein almak toparlanmayı hızlandırır. Whey protein veya yoğurt + muz yeterli." },

  # Filmler
  { user: 'sudenaz', cat: 'movies', content: "Nuri Bilge Ceylan'ın 'Kuru Otlar Üstüne' filmi 3 saat 17 dakika ama her saniyesine değer. Taşranın yalnızlığını bu kadar iyi anlatan başka bir yönetmen yok." },
  { user: 'sudenaz', cat: 'movies', content: "Bu hafta 'Oppenheimer' ile 'Barbie' aynı gün izledim. İkisi de kendi türünde mükemmel. Sinema bu kadar geniş bir yelpaze sunabilir." },

  # Kitaplar
  { user: 'hakancetin', cat: 'books', content: "Asimov'un 'Foundation' serisini 5. kez bitirdim. Her okuyuşta farklı bir katman keşfediyorum. Bilim kurgunun Shakespeare'i." },
  { user: 'hakancetin', cat: 'books', content: "Bu ay okuduklarım: 'Sapiens' (Harari), 'Deep Work' (Cal Newport), 'Dune' (Herbert). Üçü de tavsiye. Özellikle Deep Work, uzaktan çalışanlar için şart." },
  { user: 'hakancetin', cat: 'books', content: "Okuma alışkanlığı edinmek için ipucu: her gün 20 sayfa. Günde 20 sayfa = yılda 30 kitap. Küçük adımlar, büyük sonuçlar." },

  # Oyun
  { user: 'canpolat', cat: 'gaming', content: "İndie oyun stüdyomuzun ilk oyunu Steam'de yayınlandı! 2 yıllık emek. Pixel art + roguelike mekanikler. Destek olan herkese teşekkürler." },
  { user: 'canpolat', cat: 'gaming', content: "Unity'den Godot'a geçiş yaptık. Açık kaynak, hafif ve GDScript gerçekten kolay öğreniliyor. İndie geliştiriciler için ideal motor." },

  # Genel
  { user: 'gulcinkara', cat: 'genel', content: "Product manager olarak öğrendiğim en önemli şey: çözümü değil, problemi sev. Problemi iyi anladığında çözüm kendiliğinden gelir." },
  { user: 'gulcinkara', cat: 'genel', content: "Sprint retrospective'de 'neyi iyi yaptık' kısmını atlamayın. Sadece sorunlara odaklanmak moral bozuyor. Başarıları kutlayın." },
  { user: 'omerfaruk', cat: 'genel', content: "Startup kurmak maraton, sprint değil. İlk 6 ay herkes heyecanlı. 18. ayda hala devam edenler, gerçek girişimciler." },
  { user: 'omerfaruk', cat: 'genel', content: "Bugün yatırımcı toplantısında 'hayır' cevabı aldık. Ama 5 dakikalık bir geri bildirim, 5 aylık çalışmamızın yönünü değiştirdi. Her hayır bir ders." },
  { user: 'oguzhan_k', cat: 'genel', content: "E-ticaret'te en büyük hata: ürünü satmadan mağazayı mükemmelleştirmeye çalışmak. Önce 1 satış yap, sonra optimize et." },
  { user: 'nurayildiz', cat: 'genel', content: "Yazılım öğrenmeye başlayanlara tavsiyem: bir proje seçin ve bitirin. Tamamlanmış basit bir proje, yarım kalmış 10 karmaşık projeden daha değerli." },
  { user: 'ali_celik', cat: 'genel', content: "App Store'daki 3. uygulamamız 10.000 indirmeyi geçti! Organik büyüme, doğru ASO ve kullanıcı geri bildirimi — sihir formülü bu." },
  { user: 'engindemir', cat: 'genel', content: "Açık kaynak proje geliştirmek yalnız bir iş gibi görünüyor ama aslında dünyanın her yerinden insanlarla bağ kuruyorsunuz. İlk PR'ınızı bugün gönderin." },
  { user: 'zeynepozturk', cat: 'genel', content: "Kadınların teknolojide daha fazla görünür olması gerekiyor. Mentörlük yapmak, topluluk oluşturmak — küçük adımlar büyük fark yaratır." },
  { user: 'deryaaktas', cat: 'genel', content: "İş görüşmelerinde teknik bilgi kadar iletişim becerisi de önemli. Karmaşık bir konuyu basitçe anlatabilmek, en değerli yetenek." },
]

all_posts = []
base_time = 14.days.ago
POSTS.each_with_index do |data, i|
  post = Post.create!(
    user: users[data[:user]],
    content: data[:content],
    primary_category: cats[data[:cat]],
    visibility: 'public',
    created_at: base_time + (i * 6).hours + rand(0..180).minutes,
    updated_at: base_time + (i * 6).hours + rand(0..180).minutes
  )
  all_posts << post
  print '.'
end
puts "\n✅ Posts: #{Post.count}"

# ─────────────────────────────────────────────
# 5. COMMENTS
# ─────────────────────────────────────────────
puts "\n💬 Creating comments..."

COMMENT_TEMPLATES = [
  "Çok güzel bir paylaşım, teşekkürler!",
  "Bu konuda tamamen katılıyorum.",
  "Benim de benzer bir deneyimim oldu.",
  "Bu bilgi çok faydalı oldu, kaydettim.",
  "Detaylı anlatım için teşekkürler.",
  "Bu perspektifi hiç düşünmemiştim.",
  "@{mention} senin de fikrini almak isterim bu konuda.",
  "Harika bir bakış açısı!",
  "Bu yaklaşımı projemde deneyeceğim.",
  "Kesinlikle denenmeli!",
  "Çok doğru söylüyorsun.",
  "Bu konuda daha fazla içerik görmek isterim.",
  "Mükemmel özet, paylaşım için teşekkürler.",
  "İlham verici bir paylaşım!",
  "Bu ipucu işimi çok kolaylaştıracak.",
  "Aynı şeyi düşünüyordum!",
  "Gerçekten önemli bir konu, daha çok konuşulmalı.",
  "Bu deneyimi paylaştığın için teşekkürler.",
  "Bende de aynı soru vardı, çok iyi cevaplamışsın.",
  "Bookmarkladım, tekrar tekrar okuyacağım.",
]

comment_count = 0
all_posts.each do |post|
  commenters = (user_list - [post.user]).sample(rand(3..12))
  commenters.each do |commenter|
    template = COMMENT_TEMPLATES.sample
    content = template.gsub("{mention}", (user_list - [commenter, post.user]).sample.username)
    Comment.create!(
      user: commenter,
      post: post,
      content: content,
      created_at: post.created_at + rand(30..7200).minutes
    )
    comment_count += 1
  end
  print '.'
end
puts "\n✅ Comments: #{comment_count}"

# ─────────────────────────────────────────────
# 6. LIKES
# ─────────────────────────────────────────────
puts "\n❤️  Creating likes..."

like_count = 0
all_posts.each do |post|
  likers = (user_list - [post.user]).sample(rand(5..20))
  likers.each do |liker|
    Like.find_or_create_by!(user: liker, post: post)
    like_count += 1
  end
end
puts "✅ Likes: #{like_count}"

# ─────────────────────────────────────────────
# 7. REPOSTS
# ─────────────────────────────────────────────
puts "\n🔁 Creating reposts..."

REPOST_COMMENTS = [
  "Bunu herkesin görmesi lazım.",
  "Çok önemli bir paylaşım.",
  nil, nil, nil,
  "Katılıyorum, harika bir bakış açısı.",
  nil,
  "Bu konuyu takip edin.",
  nil,
  "Deneyimleyerek öğrenmek en iyisi.",
]

repost_count = 0
all_posts.sample(25).each do |post|
  reposters = (user_list - [post.user]).sample(rand(1..4))
  reposters.each do |reposter|
    next if Repost.exists?(user: reposter, original_post: post)
    Repost.create!(
      user: reposter,
      original_post: post,
      comment: REPOST_COMMENTS.sample,
      created_at: post.created_at + rand(60..4320).minutes
    )
    repost_count += 1
  end
end
puts "✅ Reposts: #{repost_count}"

# ─────────────────────────────────────────────
# 8. BOOKMARKS
# ─────────────────────────────────────────────
puts "\n🔖 Creating bookmarks..."

bookmark_count = 0
user_list.each do |user|
  posts_to_bookmark = (all_posts - user.posts).sample(rand(3..10))
  posts_to_bookmark.each do |post|
    Bookmark.find_or_create_by!(user: user, post: post)
    bookmark_count += 1
  end
end
puts "✅ Bookmarks: #{bookmark_count}"

# ─────────────────────────────────────────────
# 9. CONVERSATIONS & MESSAGES
# ─────────────────────────────────────────────
puts "\n💬 Creating conversations & messages..."

DM_CONVERSATIONS = [
  {
    participants: ['engindemir', 'mehmetyilmaz'],
    messages: [
      { from: 'mehmetyilmaz', text: 'Selam Engin, projen nasıl gidiyor?' },
      { from: 'engindemir', text: 'Merhaba Mehmet! Gayet iyi, Rails 8.1 ile yeni bir sosyal medya platformu geliştiriyorum.' },
      { from: 'mehmetyilmaz', text: 'Harika! Backend tarafında yardım lazım olursa söyle. Go microservice entegrasyonu yapabiliriz.' },
      { from: 'engindemir', text: 'Çok iyi olur! Özellikle mesajlaşma servisini ayrı bir microservice olarak düşünüyorum.' },
      { from: 'mehmetyilmaz', text: 'Mantıklı. gRPC ile haberleşme yaparsak performans çok iyi olur.' },
      { from: 'engindemir', text: 'Bu hafta sonu oturup konuşalım mı? Kahve ısmarlıyorum.' },
      { from: 'mehmetyilmaz', text: 'Olur! Cumartesi öğleden sonra müsaitim.' },
    ]
  },
  {
    participants: ['aysekaya', 'serapgunes'],
    messages: [
      { from: 'aysekaya', text: 'Serap, o erişilebilirlik yazını çok beğendim.' },
      { from: 'serapgunes', text: 'Teşekkür ederim Ayşe! Sen de tasarım yazılarınla beni çok etkiliyorsun.' },
      { from: 'aysekaya', text: 'Beraber bir workshop düzenlesek nasıl olur? UX + Erişilebilirlik konusunda.' },
      { from: 'serapgunes', text: 'Harika fikir! Tarih belirleyelim, ben sunum hazırlarım.' },
      { from: 'aysekaya', text: 'Mart ayının 2. haftası uygun mu sana?' },
      { from: 'serapgunes', text: 'Uyar! Çarşamba günü yapalım, akşam saatleri herkes için daha uygun olur.' },
    ]
  },
  {
    participants: ['zeynepozturk', 'pinaraydin'],
    messages: [
      { from: 'zeynepozturk', text: 'Pınar, LLM fine-tuning konusunda bir sorum olacak.' },
      { from: 'pinaraydin', text: 'Tabii, sor!' },
      { from: 'zeynepozturk', text: 'LoRA ile full fine-tuning arasında ne zaman hangisini tercih ediyorsun?' },
      { from: 'pinaraydin', text: 'Çoğu durumda LoRA yeterli. Full fine-tuning sadece domain çok spesifikse ve veri bolsa mantıklı. GPU maliyetini de düşünmek lazım.' },
      { from: 'zeynepozturk', text: 'Anladım, teşekkürler! Bizim tıbbi veri seti için LoRA ile başlayacağım o zaman.' },
      { from: 'pinaraydin', text: 'İyi fikir. Rank 16-32 arası dene, genelde iyi sonuç veriyor.' },
    ]
  },
  {
    participants: ['canpolat', 'emrecan'],
    messages: [
      { from: 'emrecan', text: 'Oyununa müzik yapmak ister misin?' },
      { from: 'canpolat', text: 'Ciddi misin?! Çok isterim!' },
      { from: 'emrecan', text: 'Evet, pixel art tarzına ambient/chiptune müzik çok yakışır.' },
      { from: 'canpolat', text: 'Mükemmel olur! Sana bir demo build göndereyim, atmosferi hisset.' },
      { from: 'emrecan', text: 'Süper, bekliyorum. Referans müzikler de paylaş.' },
      { from: 'canpolat', text: 'Celeste ve Undertale soundtrack\'lerini çok seviyorum. O tarz olsa harika.' },
      { from: 'emrecan', text: 'Harika referanslar! Bu hafta sonu demo parçalar hazırlarım.' },
    ]
  },
  {
    participants: ['melisakoc', 'elifcan'],
    messages: [
      { from: 'melisakoc', text: 'Elif, Kapadokya fotoğrafların muhteşem! Ben de gelecek ay gideceğim.' },
      { from: 'elifcan', text: 'Teşekkürler! Mutlaka gün doğumunda balon turuna katıl.' },
      { from: 'melisakoc', text: 'Not aldım! Yemek için de önerilerin var mı?' },
      { from: 'elifcan', text: 'Ürgüp\'te Ziggy Cafe\'ye git, testi kebabı efsane.' },
      { from: 'melisakoc', text: 'Süpersin, hepsini deneyeceğim!' },
    ]
  },
  {
    is_group: true,
    group_name: 'Tech Talks Istanbul',
    participants: ['engindemir', 'burakhan', 'serapgunes', 'batuhan_dev', 'halenur'],
    messages: [
      { from: 'engindemir', text: 'Herkese merhaba! Bu grubu İstanbul tech buluşmaları için oluşturdum.' },
      { from: 'burakhan', text: 'Harika fikir! DevOps konularında sunum yapabilirim.' },
      { from: 'serapgunes', text: 'Ben de frontend erişilebilirlik üzerine konuşabilirim.' },
      { from: 'batuhan_dev', text: 'Linux ve open source tooling konusunda bir şeyler hazırlayabilirim.' },
      { from: 'halenur', text: 'Cloud architecture konusu da olsun listede!' },
      { from: 'engindemir', text: 'Süper! İlk buluşmayı mart ayında yapalım. Mekan önerileri?' },
      { from: 'burakhan', text: 'Kolektif House Levent olabilir, toplantı odaları var.' },
      { from: 'serapgunes', text: 'Kadıköy tarafında da bir seçenek olsa iyi olur.' },
      { from: 'engindemir', text: 'İki lokasyonda dönüşümlü yapalım. İlki Levent, ikincisi Kadıköy.' },
      { from: 'halenur', text: 'Anlaştık! Sponsorluk konusunu araştırayım.' },
    ]
  },
]

DM_CONVERSATIONS.each do |conv_data|
  is_group = conv_data[:is_group] || false
  creator = users[conv_data[:participants].first]

  conversation = Conversation.create!(
    is_group: is_group,
    group_name: conv_data[:group_name],
    created_by: creator
  )

  conv_data[:participants].each do |username|
    ConversationParticipant.create!(
      conversation: conversation,
      user: users[username],
      last_read_at: Time.current
    )
  end

  msg_time = 3.days.ago
  conv_data[:messages].each do |msg|
    msg_time += rand(5..45).minutes
    Message.create!(
      conversation: conversation,
      sender: users[msg[:from]],
      content: msg[:text],
      message_type: 'text',
      created_at: msg_time,
      updated_at: msg_time
    )
  end

  conversation.update!(last_message_at: msg_time)
end
puts "✅ Conversations: #{Conversation.count}, Messages: #{Message.count}"

# ─────────────────────────────────────────────
# 10. NOTIFICATIONS
# ─────────────────────────────────────────────
puts "\n🔔 Creating notifications..."

notif_count = 0
Like.order(created_at: :desc).limit(50).each do |like|
  next if like.user_id == like.post.user_id
  Notification.create!(
    recipient: like.post.user, actor: like.user, notifiable: like,
    notification_type: 'like', created_at: like.created_at,
    read_at: [nil, like.created_at + 1.hour].sample
  )
  notif_count += 1
end

Comment.order(created_at: :desc).limit(30).each do |comment|
  next if comment.user_id == comment.post.user_id
  Notification.create!(
    recipient: comment.post.user, actor: comment.user, notifiable: comment,
    notification_type: 'comment', created_at: comment.created_at,
    read_at: [nil, nil, comment.created_at + 30.minutes].sample
  )
  notif_count += 1
end

Followship.accepted.order(created_at: :desc).limit(40).each do |fs|
  Notification.create!(
    recipient: fs.followed, actor: fs.follower, notifiable: fs,
    notification_type: 'follow', created_at: fs.created_at,
    read_at: [nil, fs.created_at + 2.hours].sample
  )
  notif_count += 1
end
puts "✅ Notifications: #{notif_count}"

# ─────────────────────────────────────────────
# 11. RECALCULATE STATS
# ─────────────────────────────────────────────
puts "\n📊 Recalculating stats..."
UserStat.recalculate_all!
puts "✅ Stats recalculated"

# ─────────────────────────────────────────────
# 12. NEXUS ENTITIES
# ─────────────────────────────────────────────
puts "\n🏢 Creating NEXUS entities..."

ENTITIES_DATA = [
  # Şirketler
  {
    name: 'CodeCraft Studios', entity_type: 'company', owner: 'engindemir',
    description: 'Açık kaynak yazılım geliştirme stüdyosu. Ruby on Rails, React ve TypeScript odaklı projeler.',
    location: 'Istanbul, Turkey', website: 'https://codecraft.dev', visibility: 'public',
    members: [
      { user: 'mehmetyilmaz', role: 'manager' },
      { user: 'serapgunes', role: 'employee' },
      { user: 'batuhan_dev', role: 'employee' },
      { user: 'iremdeniz', role: 'employee' },
      { user: 'zeynepozturk', role: 'intern' },
    ]
  },
  {
    name: 'NovaTech AI', entity_type: 'company', owner: 'pinaraydin',
    description: 'Yapay zeka ve doğal dil işleme alanında araştırma ve geliştirme. LLM fine-tuning, RAG sistemleri.',
    location: 'Istanbul, Turkey', website: 'https://novatech-ai.com', visibility: 'public',
    members: [
      { user: 'zeynepozturk', role: 'manager' },
      { user: 'halenur', role: 'employee' },
      { user: 'kerembal', role: 'employee' },
    ]
  },
  {
    name: 'Pixel Indie Games', entity_type: 'company', owner: 'canpolat',
    description: 'İndie oyun stüdyosu. Pixel art, roguelike ve hikaye odaklı oyunlar geliştiriyoruz.',
    location: 'Eskisehir, Turkey', visibility: 'public',
    members: [
      { user: 'emrecan', role: 'employee' },
      { user: 'elifcan', role: 'employee' },
    ]
  },

  # Mekanlar
  {
    name: 'Kolektif House Levent', entity_type: 'place', owner: 'burakhan',
    description: 'Coworking alanı ve etkinlik merkezi. Tech topluluğunun buluşma noktası.',
    location: 'Levent, Istanbul', website: 'https://kolektifhouse.co', visibility: 'public',
    members: [
      { user: 'engindemir', role: 'member' },
      { user: 'serapgunes', role: 'staff' },
      { user: 'halenur', role: 'member' },
      { user: 'batuhan_dev', role: 'guide' },
    ]
  },
  {
    name: 'Ziggy Cafe Ürgüp', entity_type: 'place', owner: 'melisakoc',
    description: 'Kapadokya\'nın en iyi testi kebabı burada. Manzaralı teras, sıcak atmosfer.',
    location: 'Ürgüp, Nevşehir', visibility: 'public',
    members: [
      { user: 'elifcan', role: 'guide' },
    ]
  },

  # Etkinlikler
  {
    name: 'Istanbul Tech Summit 2026', entity_type: 'event', owner: 'engindemir',
    description: 'İstanbul\'un en büyük teknoloji zirvesi. Frontend, backend, DevOps, AI — hepsi bir arada. 500+ katılımcı.',
    location: 'Haliç Kongre Merkezi, Istanbul', website: 'https://istanbultechsummit.com',
    visibility: 'public', starts_at: 45.days.from_now, ends_at: 47.days.from_now,
    members: [
      { user: 'burakhan', role: 'moderator' },
      { user: 'serapgunes', role: 'speaker' },
      { user: 'pinaraydin', role: 'speaker' },
      { user: 'batuhan_dev', role: 'speaker' },
      { user: 'halenur', role: 'speaker' },
      { user: 'deryaaktas', role: 'speaker' },
      { user: 'mehmetyilmaz', role: 'volunteer' },
      { user: 'aysekaya', role: 'volunteer' },
      { user: 'ali_celik', role: 'attendee' },
      { user: 'gulcinkara', role: 'attendee' },
      { user: 'omerfaruk', role: 'attendee' },
      { user: 'nurayildiz', role: 'attendee' },
      { user: 'kerembal', role: 'attendee' },
    ]
  },
  {
    name: 'Women in Tech Meetup', entity_type: 'event', owner: 'zeynepozturk',
    description: 'Teknolojide kadınlar buluşması. Mentörlük, networking, ilham verici konuşmalar.',
    location: 'Ankara', visibility: 'public', starts_at: 20.days.from_now, ends_at: 20.days.from_now + 4.hours,
    members: [
      { user: 'pinaraydin', role: 'speaker' },
      { user: 'halenur', role: 'speaker' },
      { user: 'serapgunes', role: 'moderator' },
      { user: 'aysekaya', role: 'volunteer' },
      { user: 'iremdeniz', role: 'attendee' },
      { user: 'gulcinkara', role: 'attendee' },
      { user: 'elifcan', role: 'attendee' },
      { user: 'nurayildiz', role: 'attendee' },
      { user: 'melisakoc', role: 'attendee' },
      { user: 'deryaaktas', role: 'attendee' },
    ]
  },
  {
    name: 'Game Jam 48h', entity_type: 'event', owner: 'canpolat',
    description: '48 saatte oyun yap! Tema açıklanır, takımlar kurulur, oyunlar geliştirilir. Kazanan ödül alır.',
    location: 'Online', visibility: 'public', starts_at: 30.days.from_now, ends_at: 32.days.from_now,
    members: [
      { user: 'emrecan', role: 'moderator' },
      { user: 'batuhan_dev', role: 'volunteer' },
      { user: 'ali_celik', role: 'attendee' },
      { user: 'engindemir', role: 'attendee' },
    ]
  },

  # Projeler
  {
    name: 'SosyalMedya Platform', entity_type: 'project', owner: 'engindemir',
    description: 'Açık kaynak sosyal medya platformu. Rails 8 + React. Modüler mimari, NEXUS engine sistemi.',
    location: 'Remote', website: 'https://github.com/engindemir/sosyal-medya',
    visibility: 'public',
    members: [
      { user: 'mehmetyilmaz', role: 'maintainer' },
      { user: 'serapgunes', role: 'contributor' },
      { user: 'batuhan_dev', role: 'contributor' },
      { user: 'burakhan', role: 'contributor' },
      { user: 'iremdeniz', role: 'tester' },
      { user: 'aysekaya', role: 'contributor' },
    ]
  },
  {
    name: 'HomeAutomation Pi', entity_type: 'project', owner: 'yusufarslan',
    description: 'Raspberry Pi tabanlı ev otomasyon projesi. Sıcaklık, nem, hava kalitesi sensörleri + Grafana dashboard.',
    visibility: 'public',
    members: [
      { user: 'burakhan', role: 'contributor' },
      { user: 'batuhan_dev', role: 'contributor' },
      { user: 'kerembal', role: 'tester' },
    ]
  },
  {
    name: 'Edtech Startup MVP', entity_type: 'project', owner: 'omerfaruk',
    description: 'Eğitim teknolojisi startup MVP\'si. Gamification, adaptive learning, LMS entegrasyonu.',
    visibility: 'followers',
    members: [
      { user: 'nurayildiz', role: 'maintainer' },
      { user: 'gulcinkara', role: 'contributor' },
      { user: 'ali_celik', role: 'contributor' },
      { user: 'zeynepozturk', role: 'contributor' },
    ]
  },
]

entities = {}
ENTITIES_DATA.each do |data|
  entity = NexusEntities::Entity.create!(
    name: data[:name],
    entity_type: data[:entity_type],
    description: data[:description],
    location: data[:location],
    website: data[:website],
    visibility: data[:visibility] || 'public',
    owner: users[data[:owner]],
    starts_at: data[:starts_at],
    ends_at: data[:ends_at]
  )

  # Owner membership
  NexusEntities::EntityMembership.create!(
    entity: entity, user: users[data[:owner]], role: 'owner',
    started_at: entity.created_at, visibility: 'public'
  )

  # Other members
  (data[:members] || []).each do |member_data|
    NexusEntities::EntityMembership.create!(
      entity: entity, user: users[member_data[:user]], role: member_data[:role],
      started_at: entity.created_at + rand(1..72).hours, visibility: 'public'
    )
  end

  entities[data[:name]] = entity
  print '.'
end

# Entity Connections
connections_data = [
  { source: 'Istanbul Tech Summit 2026', target: 'Kolektif House Levent', type: 'located_at' },
  { source: 'Istanbul Tech Summit 2026', target: 'CodeCraft Studios', type: 'sponsored_by' },
  { source: 'Istanbul Tech Summit 2026', target: 'NovaTech AI', type: 'sponsored_by' },
  { source: 'Women in Tech Meetup', target: 'NovaTech AI', type: 'organized_by' },
  { source: 'SosyalMedya Platform', target: 'CodeCraft Studios', type: 'part_of' },
  { source: 'Pixel Indie Games', target: 'Game Jam 48h', type: 'partnered_with' },
  { source: 'HomeAutomation Pi', target: 'CodeCraft Studios', type: 'partnered_with' },
  { source: 'Edtech Startup MVP', target: 'NovaTech AI', type: 'partnered_with' },
]

connections_data.each do |conn|
  NexusEntities::EntityConnection.create!(
    source_entity: entities[conn[:source]],
    target_entity: entities[conn[:target]],
    connection_type: conn[:type]
  )
end

puts "\n✅ Entities: #{NexusEntities::Entity.count}, Members: #{NexusEntities::EntityMembership.count}, Connections: #{NexusEntities::EntityConnection.count}"

# ─────────────────────────────────────────────
# SUMMARY
# ─────────────────────────────────────────────
puts "\n" + "=" * 50
puts "🎉 SEED COMPLETE!"
puts "=" * 50
puts "  Users:          #{User.count}"
puts "  Posts:           #{Post.count}"
puts "  Comments:        #{Comment.count}"
puts "  Likes:           #{Like.count}"
puts "  Reposts:         #{Repost.count}"
puts "  Bookmarks:       #{Bookmark.count}"
puts "  Followships:     #{Followship.count}"
puts "  Categories:      #{Category.count}"
puts "  Conversations:   #{Conversation.count}"
puts "  Messages:        #{Message.count}"
puts "  Notifications:   #{Notification.count}"
puts "  Entities:        #{NexusEntities::Entity.count}"
puts "  Memberships:     #{NexusEntities::EntityMembership.count}"
puts "  Connections:     #{NexusEntities::EntityConnection.count}"
puts "=" * 50
puts "\n🔑 Demo login: engindemir / Password1"
puts "   All users share the same password: Password1"
