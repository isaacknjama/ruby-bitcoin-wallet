Rails.application.routes.draw do
  # Bitcoin Wallet API
  namespace :api do
    namespace :v1 do
      resources :wallets, only: [:create, :show, :index] do
        member do
          get :balance
          post :recover
        end

        resources :addresses, only: [:create, :index], controller: 'wallets/addresses'
        resources :transactions, only: [:create, :index, :show], controller: 'wallets/transactions'
      end
    end
  end

  # Health check endpoints
  get "up" => "rails/health#show", as: :rails_health_check
  get "health" => "health#show"

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
