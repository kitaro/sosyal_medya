module NexusEntities
  module Api
    module V1
      class EntityMembersController < ApplicationController
        before_action :set_entity

        def index
          memberships = entity.memberships.includes(user: :user_profile).active

          unless entity.managed_by?(current_user)
            memberships = memberships.visible_to_public
          end

          memberships = memberships.order(started_at: :desc)
                                   .page(params[:page])
                                   .per(params[:per_page] || 20)

          render json: {
            members: memberships.map { |m| serialize_membership(m) },
            meta: pagination_meta(memberships)
          }
        end

        def create
          authorize entity, :manage_members?

          user = ::User.find(params[:user_id])
          membership = entity.memberships.build(
            user: user,
            role: params[:role] || "member",
            started_at: Time.current,
            visibility: params[:visibility] || "public"
          )

          if membership.save
            render json: { member: serialize_membership(membership) }, status: :created
          else
            render json: { errors: membership.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def update
          authorize entity, :manage_members?

          membership = entity.memberships.find(params[:id])

          if membership.role == "owner"
            return render json: { errors: ["Cannot change the owner role"] }, status: :forbidden
          end

          if membership.update(role: params[:role])
            render json: { member: serialize_membership(membership) }
          else
            render json: { errors: membership.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def destroy
          authorize entity, :manage_members?

          membership = entity.memberships.find(params[:id])

          if membership.role == "owner"
            return render json: { errors: ["Cannot remove the owner"] }, status: :forbidden
          end

          membership.update!(ended_at: Time.current)

          head :no_content
        end

        def roles
          render json: { roles: entity.allowed_roles }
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
