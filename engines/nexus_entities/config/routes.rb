NexusEntities::Engine.routes.draw do
  namespace :api do
    namespace :v1 do
      resources :entities, param: :slug do
        member do
          get :timeline
        end
        resources :members, controller: "entity_members", only: [:index, :create, :update, :destroy] do
          collection do
            get :roles
          end
        end
        resources :connections, controller: "entity_connections", only: [:index, :create, :destroy]
      end
    end
  end
end
