module Api
  module V1
    module Admin
      class CategoriesController < BaseController
        # GET /api/v1/admin/categories
        def index
          @categories = Category.includes(:user)
                               .order(created_at: :desc)

          # Filters
          if params[:type] == 'system'
            @categories = @categories.system
          elsif params[:type] == 'user'
            @categories = @categories.user_created
          end

          if params[:search].present?
            escaped = ActiveRecord::Base.sanitize_sql_like(params[:search])
            @categories = @categories.where('name ILIKE ?', "%#{escaped}%")
          end

          @categories = @categories.page(params[:page]).per(20)

          render json: {
            categories: @categories.map { |cat| category_json(cat).merge(creator: cat.user ? { id: cat.user.id, username: cat.user.username } : nil) },
            meta: pagination_meta(@categories)
          }
        end

        # GET /api/v1/admin/categories/stats
        def stats
          counts = ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
            SELECT
              COUNT(*) AS total,
              COUNT(*) FILTER (WHERE user_id IS NULL) AS system,
              COUNT(*) FILTER (WHERE user_id IS NOT NULL) AS user_created,
              COALESCE(SUM(posts_count), 0) AS total_posts
            FROM categories
          SQL

          top_category = Category.order(posts_count: :desc).first

          render json: {
            categories: counts,
            top_category: top_category ? { name: top_category.name, posts_count: top_category.posts_count } : nil
          }
        end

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
          reassigned_count = 0

          ActiveRecord::Base.transaction do
            # Reassign posts to "Genel" if this category is used as primary_category
            if @category.posts.exists?
              default_category = Category.find_by(slug: 'genel')
              if default_category && default_category.id != @category.id
                reassigned_count = @category.posts.count
                @category.posts.update_all(primary_category_id: default_category.id)
                Category.reset_counters(default_category.id, :posts)
              else
                render json: { error: 'Cannot delete: no default category to reassign posts' }, status: :unprocessable_entity
                return
              end
            end

            # Clean up post_categories junction records
            @category.post_categories.destroy_all

            log_admin_action('delete_category', @category)
            @category.destroy!
          end

          render json: {
            message: 'Category deleted successfully',
            reassigned_posts: reassigned_count
          }
        end

        private

        def category_params
          params.require(:category).permit(:name, :slug, :description, :icon, :color,
            name_translations: {}, description_translations: {})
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
            name_translations: category.name_translations,
            description_translations: category.description_translations,
            created_at: category.created_at
          }
        end

      end
    end
  end
end
