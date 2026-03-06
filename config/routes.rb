Rails.application.routes.draw do
  # Health check endpoint
  get 'up' => 'rails/health#show', as: :rails_health_check

  # ActionCable WebSocket
  mount ActionCable.server => '/cable'

  # API routes
  namespace :api do
    namespace :v1 do
      # Authentication
      post 'login', to: 'sessions#create'
      delete 'logout', to: 'sessions#destroy'
      get 'me', to: 'sessions#me'

      # User Registration
      post 'users', to: 'users#create', as: :register

      # Email Verification
      post 'verify_email', to: 'verifications#verify_email'
      post 'resend_verification', to: 'verifications#resend_verification'

      # Password Reset
      post 'forgot_password', to: 'passwords#forgot'
      post 'reset_password', to: 'passwords#reset'

      # Account
      post 'account/change_email', to: 'account#change_email'
      post 'account/confirm_email_change', to: 'account#confirm_email_change'
      post 'account/change_password', to: 'account#change_password'

      # Users
      resources :users, only: [:show, :update] do
        collection do
          get 'check_username'
          get 'check_email'
        end

        member do
          get 'followers'
          get 'following'
          get 'posts'
        end

        # Follow/Unfollow
        post 'follow', to: 'followships#create'
        delete 'follow', to: 'followships#destroy'

        # Block/Unblock
        post 'block', to: 'blocks#create'
        delete 'block', to: 'blocks#destroy'
      end

      # Blocked users list
      get 'blocks', to: 'blocks#index'

      # Follow Requests (for private accounts)
      get 'follow_requests', to: 'followships#pending_requests'
      post 'follow_requests/:id/accept', to: 'followships#accept'
      post 'follow_requests/:id/reject', to: 'followships#reject'

      # User Preferences
      resource :preferences, only: [:show, :update]

      # User Stats
      get 'stats', to: 'user_stats#show'

      # Posts
      resources :posts do
        member do
          # Like
          post 'like', to: 'likes#create'
          delete 'like', to: 'likes#destroy'

          # Repost
          post 'repost', to: 'reposts#create'

          # Bookmark
          post 'bookmark', to: 'bookmarks#create'
          delete 'bookmark', to: 'bookmarks#unbookmark'

          # Pin
          post 'pin', to: 'posts#pin'
          delete 'pin', to: 'posts#unpin'
        end

        # Comments
        resources :comments, only: [:index, :create]

        # Get users who liked
        get 'likes', to: 'likes#index', on: :member
      end

      # Comments
      resources :comments, only: [:show, :update, :destroy]

      # Reposts
      resources :reposts, only: [:index, :show, :update, :destroy]

      # Bookmarks
      resources :bookmarks, only: [:index, :destroy] do
        collection do
          get 'collections'
        end
      end

      # Categories
      resources :categories, only: [:index, :show, :create, :update, :destroy] do
        member do
          get 'posts'
        end

        collection do
          get 'system'
          get 'user_created'
          get 'my'
        end
      end

      # Notifications
      resources :notifications, only: [:index, :show] do
        member do
          post 'read', to: 'notifications#mark_as_read'
        end

        collection do
          post 'read_all', to: 'notifications#mark_all_as_read'
          get 'unread_count'
        end
      end

      # Hashtags
      resources :hashtags, only: [:show], param: :name

      # Search
      get 'search', to: 'search#index'
      get 'search/users', to: 'search#users'
      get 'search/posts', to: 'search#posts'
      get 'search/categories', to: 'search#categories'
      get 'search/hashtags', to: 'search#hashtags'

      # Trending
      get 'trending/posts', to: 'trending#posts'
      get 'trending/users', to: 'trending#users'
      get 'trending/categories', to: 'trending#categories'
      get 'trending/hashtags', to: 'trending#hashtags'

      # Feed
      get 'feed', to: 'posts#index'
      get 'feed/following', to: 'feed#following'
      get 'feed/discover', to: 'feed#discover'

      # Conversations / DM
      resources :conversations, only: [:index, :create, :show, :update, :destroy] do
        collection do
          get :unread_count
          get :request_count
        end
        member do
          post :read
          post :mute
          post :accept
          post :reject
          post :add_members
          post :remove_member
          get :new_messages
        end
        resources :messages, only: [:create], controller: 'conversation_messages'
      end

      resources :messages, only: [:destroy], controller: 'conversation_messages' do
        resources :reactions, only: [:create], controller: 'message_reactions'
        delete 'reactions', to: 'message_reactions#destroy'
      end

      # Image uploads
      post 'uploads/images', to: 'uploads#images'

      # Reports
      resources :reports, only: [:create]

      # 🔹 Post Events (analytics)
      resources :post_events, only: [:create]

      # 🔹 Link Click Tracking
      resources :link_clicks, only: [:create]

      # 🔹 Link Reports (user-facing)
      resources :link_reports, only: [:create] do
        collection do
          get 'check'
        end
      end

      # Admin Routes (with authentication middleware)
      namespace :admin do
        resources :users do
          collection do
            get 'stats'
          end
          member do
            get 'posts'
            get 'comments'
            get 'categories'
            get 'reports'
            get 'warnings'
            get 'blocks'
            post 'suspend'
            post 'activate'
            post 'restore'
            delete 'delete_account'
          end
        end

        resources :posts do
          collection do
            get 'stats'
            delete 'bulk_remove'
          end
          member do
            get 'comments'
            get 'reposts'
            get 'reports'
            delete 'remove'
            post 'restore'
          end
        end

        delete 'comments/:id', to: 'posts#remove_comment', as: :remove_comment

        resources :categories, only: [:index, :create, :update, :destroy] do
          collection do
            get 'stats'
          end
        end

        resources :hashtags, only: [:index, :destroy] do
          collection do
            get 'stats'
            delete 'bulk_delete'
          end
        end

        resources :link_previews, only: [] do
          collection do
            get 'stats'
            get 'domain_stats'
            get 'domain_links'
            get 'all_links'
            delete 'remove_link'
            delete 'bulk_remove_links'
            post 'restore_link'
            get 'blacklist'
            post 'blacklist', action: :add_blacklist
            delete 'remove_blacklist'
            get 'broken_links'
            get 'suspicious_links'
            get 'link_reports'
            post 'resolve_link_reports'
            post 'dismiss_link_reports'
            get 'export_csv'
            get '/', action: :index
          end
        end

        resources :action_logs, only: [:index]

        # Reports (grouped by reportable)
        get 'reports', to: 'reports#index'
        get 'reports/:reportable_type/:reportable_id', to: 'reports#show', as: :report_detail,
            constraints: { reportable_type: /Post|Comment|User|Repost|Conversation/ }
        post 'reports/:reportable_type/:reportable_id/resolve', to: 'reports#resolve',
             constraints: { reportable_type: /Post|Comment|User|Repost|Conversation/ }
        post 'reports/:reportable_type/:reportable_id/dismiss', to: 'reports#dismiss',
             constraints: { reportable_type: /Post|Comment|User|Repost|Conversation/ }

        get 'dashboard', to: 'dashboard#index'
        get 'stats', to: 'dashboard#stats'
      end
    end
  end
  
  # Engines
  mount NexusEntities::Engine => '/nexus'

  # Root path
  root 'api/v1/posts#index'
end
