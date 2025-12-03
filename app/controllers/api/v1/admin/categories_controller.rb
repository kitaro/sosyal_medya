module Api
  module V1
    module Admin
      class CategoriesController < BaseController
        # POST /api/v1/admin/categories
        def create
          @category = Category.new(category_params.merge(user_id: nil))

          if @category.save
            log_admin_action('create_category', @category)

            render json: {
              message: 'System category created successfully',
              category: category_json(@category)
            }, status: :created
          else
            render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
          end
        end

        # PATCH /api/v1/admin/categories/:id
        def update
          @category = Category.find(params[:id])

          unless @category.system_category?
            render json: { error: 'Can only update system categories' }, status: :forbidden
            return
          end

          if @category.update(category_params)
            log_admin_action('update_category', @category)

            render json: {
              message: 'Category updated successfully',
              category: category_json(@category)
            }
          else
            render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
          end
        end

        # DELETE /api/v1/admin/categories/:id
        def destroy
          @category = Category.find(params[:id])

          unless @category.system_category?
            render json: { error: 'Can only delete system categories' }, status: :forbidden
            return
          end

          if @category.posts.exists?
            render json: { error: 'Cannot delete category with existing posts' }, status: :unprocessable_entity
            return
          end

          log_admin_action('delete_category', @category)
          @category.destroy

          render json: { message: 'Category deleted successfully' }
        end

        private

        def category_params
          params.require(:category).permit(:name, :slug, :description, :icon, :color)
        end

        def category_json(category)
          {
            id: category.id,
            name: category.name,
            slug: category.slug,
            description: category.description,
            icon: category.icon,
            color: category.color,
            posts_count: category.posts_count,
            system_category: category.system_category?,
            created_at: category.created_at
          }
        end

        def log_admin_action(action, target)
          Rails.logger.info "[ADMIN] #{current_user.username} performed #{action} on category #{target.name}"
        end
      end
    end
  end
end
