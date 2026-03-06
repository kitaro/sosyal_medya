module NexusEntities
  module Api
    module V1
      class EntitiesController < ApplicationController
        before_action :set_entity, only: [:show, :update, :destroy, :timeline]
        skip_before_action :authenticate_user!, only: [:index, :show]

        def index
          entities = Entity.includes(:owner)

          entities = entities.where(entity_type: params[:type]) if params[:type].present?
          entities = entities.search_by_name(params[:q]) if params[:q].present?

          unless current_user
            entities = entities.where(visibility: "public")
          end

          entities = entities.order(created_at: :desc)
                             .page(params[:page])
                             .per(params[:per_page] || 20)

          render json: {
            entities: entities.map { |e| serialize_entity(e) },
            meta: pagination_meta(entities)
          }
        end

        def show
          authorize entity
          render json: { entity: serialize_entity(entity, detailed: true) }
        end

        def create
          entity = Entity.new(entity_params)
          entity.owner = current_user

          if entity.save
            entity.memberships.create!(user: current_user, role: "owner", started_at: Time.current)
            render json: { entity: serialize_entity(entity, detailed: true) }, status: :created
          else
            render json: { errors: entity.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def update
          authorize entity
          if entity.update(entity_params)
            render json: { entity: serialize_entity(entity, detailed: true) }
          else
            render json: { errors: entity.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def destroy
          authorize entity
          entity.destroy!
          head :no_content
        end

        def timeline
          render json: { message: "Timeline endpoint - coming in Phase 2" }
        end

        private

        attr_reader :entity

        def set_entity
          @entity = Entity.includes(:owner).find_by!(slug: params[:slug])
        end

        def entity_params
          params.require(:entity).permit(
            :entity_type, :name, :description, :avatar_url, :cover_url,
            :visibility, :location, :website, :starts_at, :ends_at,
            metadata: {}
          )
        end

        def pagination_meta(collection)
          {
            current_page: collection.current_page,
            total_pages: collection.total_pages,
            total_count: collection.total_count
          }
        end
      end
    end
  end
end
