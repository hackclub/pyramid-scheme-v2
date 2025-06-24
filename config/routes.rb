require_relative 'admin_constraint'

Rails.application.routes.draw do

  # Poster routes for the new uploader
  resources :posters, only: [:index, :new, :create, :show] do
    collection do
      get :mine
      get :map_data
    end
  end
  
  # Poster tutorial routes
  post '/poster_tutorial/complete', to: 'poster_tutorial#complete'
  get "home/index"
  get "home/visit_data", to: "home#visit_data"
  
  # Timezone setting
  post '/set_timezone', to: 'application#set_timezone'
  
  # User routes  
  get "users/birthday"
  patch "users/birthday", to: "users#update_birthday"
  
  # Authentication routes
  get '/login', to: 'sessions#github'
  get '/auth/github/callback', to: 'sessions#callback'
  delete '/logout', to: 'sessions#destroy'
  
  # Dashboard routes
  get '/dashboard', to: 'dashboard#show', as: :user_dashboard
  get '/dashboard/visit_data', to: 'dashboard#visit_data', as: :user_dashboard_visit_data
  get '/dashboard/custom_posters', to: 'dashboard#custom_posters', as: :user_dashboard_custom_posters
  get '/dashboard/poster', to: 'dashboard#custom_posters', as: :user_dashboard_poster  # Redirect old route to new one
  get '/dashboard/prizes', to: 'dashboard#prizes', as: :user_dashboard_prizes
  
  # Admin routes
  get '/admin', to: 'admin#index', as: :admin_dashboard
  get '/admin/test', to: 'admin#test', as: :admin_test
  get '/admin/posters', to: 'admin#posters', as: :admin_posters
  get '/admin/users/:user_id/posters', to: 'admin#user_posters', as: :admin_user_posters
  patch '/admin/users/:user_id/posters/:id/approve', to: 'admin#approve_user_poster', as: :admin_approve_user_poster
  patch '/admin/users/:user_id/posters/:id/reject', to: 'admin#reject_user_poster', as: :admin_reject_user_poster
  patch '/admin/posters/:id/approve', to: 'admin#approve_poster', as: :admin_approve_poster
  patch '/admin/posters/:id/reject', to: 'admin#reject_poster', as: :admin_reject_poster
  get '/admin/tickets', to: 'admin#tickets', as: :admin_tickets
  patch '/admin/tickets/:id/approve', to: 'admin#approve_ticket', as: :admin_approve_ticket
  patch '/admin/tickets/:id/reject', to: 'admin#reject_ticket', as: :admin_reject_ticket
  get '/admin/prizes', to: 'admin#prizes', as: :admin_prizes
  get '/admin/prizes/new', to: 'admin#new_prize', as: :admin_new_prize
  post '/admin/prizes', to: 'admin#create_prize', as: :admin_create_prize
  get '/admin/prizes/:id/edit', to: 'admin#edit_prize', as: :admin_edit_prize
  patch '/admin/prizes/:id', to: 'admin#update_prize', as: :admin_update_prize
  patch '/admin/prizes/:id/toggle', to: 'admin#toggle_prize', as: :admin_toggle_prize
  delete '/admin/prizes/:id', to: 'admin#destroy_prize', as: :admin_destroy_prize
  post '/admin/suggest_emoji', to: 'admin#suggest_emoji', as: :admin_suggest_emoji
  get '/admin/users', to: 'admin#users', as: :admin_users
  get '/admin/analytics', to: 'admin#analytics', as: :admin_analytics
  get '/admin/referred_signups', to: 'admin#referred_signups', as: :admin_referred_signups
  get '/admin/raffle_stats', to: 'admin#raffle_stats', as: :admin_raffle_stats
  
  # Campaign Management
  namespace :admin do
    resources :campaigns do
      member do
        patch :toggle
      end
      collection do
        patch :reorder
      end
      resources :poster_templates, path: 'templates' do
        member do
          patch :toggle
          get :thumbnail
          patch :update_filename
        end
        collection do
          post :preview
        end
      end
    end
  end
  
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
  
  # Mission Control Jobs dashboard (admin only)
  mount MissionControl::Jobs::Engine, at: "/jobs"

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Referring domain routes (accessed via domain detection in ApplicationController)
  get '/referring_domains', to: 'referring_domains#index', as: :referring_domains_index
  get '/referring_domains/:referral_code', to: 'referring_domains#show', as: :referring_domains_show
  
  # Defines the root path route ("/")
  root "home#index"
  
  # Single path segment catch-all for referring domains (e.g., athena.hack.club/abc123)
  get '/:path_segment', to: 'home#index', constraints: { 
    path_segment: /[a-z0-9]+/ 
  }
  
  # Dynamic referral route for all campaigns: /:campaign-slug/:referral-code
  get '/:campaign_slug/:referral_code', to: 'referrals#show', as: :campaign_referral, constraints: { 
    campaign_slug: /[a-z0-9-]+/, # Allow slugs with dashes
    referral_code: /[a-z0-9]+/ 
  }
end
