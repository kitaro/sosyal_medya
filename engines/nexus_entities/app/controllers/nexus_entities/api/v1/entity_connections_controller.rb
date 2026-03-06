module NexusEntities
  module Api
    module V1
      class EntityConnectionsController < ApplicationController
        before_action :set_entity

        def index
          connections = entity.outgoing_connections
                              .includes(:target_entity)
                              .order(created_at: :desc)
                              .page(params[:page])
                              .per(params[:per_page] || 20)

          render json: {
            connections: connections.map { |c| serialize_connection(c) },
            meta: pagination_meta(connections)
          }
        end

        def create
          authorize entity, :manage_connections?

          connection = entity.outgoing_connections.build(
            target_entity_id: params[:target_entity_id],
            connection_type: params[:connection_type]
          )

          if connection.save
            render json: { connection: serialize_connection(connection) }, status: :created
          else
            render json: { errors: connection.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def destroy
          authorize entity, :manage_connections?

          connection = entity.outgoing_connections.find(params[:id])
          connection.destroy!

          head :no_content
        end

        private

        attr_reader :entity

        def set_entity
          @entity = Entity.find_by!(slug: params[:entity_slug])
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
