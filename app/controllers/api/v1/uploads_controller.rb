module Api
  module V1
    class UploadsController < ApplicationController
      # POST /api/v1/uploads/images
      def images
        uploaded_files = params[:files]
        uploaded_files = [ uploaded_files ].compact unless uploaded_files.is_a?(Array) || uploaded_files.is_a?(ActionController::Parameters)

        if uploaded_files.blank?
          return render json: { error: "No files provided" }, status: :unprocessable_entity
        end

        if uploaded_files.size > 4
          return render json: { error: "Maximum 4 images allowed" }, status: :unprocessable_entity
        end

        urls = []
        uploaded_files.each do |file|
          unless file.content_type.in?(%w[image/jpeg image/png image/gif image/webp])
            return render json: { error: "Invalid file type: #{file.content_type}" }, status: :unprocessable_entity
          end

          if file.size > 5.megabytes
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
    end
  end
end
