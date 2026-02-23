module Api
  module V1
    class UploadsController < ApplicationController
      ALLOWED_CONTENT_TYPES = %w[image/jpeg image/png image/gif image/webp].freeze
      MAX_IMAGE_SIZE = 5.megabytes
      MAX_IMAGES = 4

      # Magic number signatures for image file validation
      MAGIC_SIGNATURES = {
        "\xFF\xD8\xFF".b       => 'image/jpeg',
        "\x89PNG\r\n\x1A\n".b => 'image/png',
        "GIF87a".b             => 'image/gif',
        "GIF89a".b             => 'image/gif',
        "RIFF".b               => 'image/webp',
      }.freeze

      # POST /api/v1/uploads/images
      def images
        uploaded_files = params[:files]
        uploaded_files = [ uploaded_files ].compact unless uploaded_files.is_a?(Array) || uploaded_files.is_a?(ActionController::Parameters)

        if uploaded_files.blank?
          return render json: { error: "No files provided" }, status: :unprocessable_entity
        end

        if uploaded_files.size > MAX_IMAGES
          return render json: { error: "Maximum #{MAX_IMAGES} images allowed" }, status: :unprocessable_entity
        end

        urls = []
        uploaded_files.each do |file|
          unless file.content_type.in?(ALLOWED_CONTENT_TYPES)
            return render json: { error: "Invalid file type: #{file.content_type}" }, status: :unprocessable_entity
          end

          unless valid_image_magic?(file)
            return render json: { error: "File content does not match a valid image format" }, status: :unprocessable_entity
          end

          if file.size > MAX_IMAGE_SIZE
            return render json: { error: "File too large (max 5MB)" }, status: :unprocessable_entity
          end

          ext = File.extname(file.original_filename)
          key = "uploads/users/#{current_user.id}/posts/#{Time.current.strftime('%Y/%m')}/#{SecureRandom.uuid}#{ext}"

          blob = ActiveStorage::Blob.create_and_upload!(
            io: file,
            filename: file.original_filename,
            content_type: file.content_type,
            key: key
          )

          urls << Rails.application.routes.url_helpers.rails_blob_url(blob, host: request.base_url)
        end

        render json: { urls: urls }, status: :created
      end

      private

      def valid_image_magic?(file)
        header = file.read(8)
        file.rewind
        return false unless header

        MAGIC_SIGNATURES.any? { |magic, _type| header.start_with?(magic) }
      end
    end
  end
end
