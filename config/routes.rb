Rails.application.routes.draw do
  resource :session
  resource :registration, only: %i[ new create ]
  resources :passwords, param: :token

  resources :boats, except: :index do
    scope module: :boats do
      resources :equipment, except: :index do
        resources :hour_meter_readings, only: %i[ new create destroy ]
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
end
