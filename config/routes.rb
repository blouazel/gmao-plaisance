Rails.application.routes.draw do
  resource :session
  resource :registration, only: %i[ new create ]
  resources :passwords, param: :token

  resources :boats, except: :index do
    scope module: :boats do
      resources :equipment, except: :index do
        resources :hour_meter_readings, only: %i[ new create destroy ]
        resources :maintenance_plans, except: :index do
          resources :plan_parts, only: %i[ create destroy ]
        end
      end
      resources :maintenance_tasks, only: %i[ index show ] do
        scope module: :maintenance_tasks do
          resource :completion, only: %i[ new create ]
        end
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
end
