Rails.application.routes.draw do
  resource :session
  resource :registration, only: %i[ new create ]
  resources :passwords, param: :token

  # The account page: preferences, data export, sign out and account deletion.
  resource :account, only: %i[ show destroy ]
  namespace :account do
    resource :preferences, only: :update
    resources :exports, only: :show, constraints: { id: /interventions|tasks|equipment|parts/ }
  end

  # "+ Intervention" from the dashboard: picks the boat first when there are several.
  get "interventions/new", to: "interventions#new", as: :new_intervention

  resources :boats, except: :index do
    scope module: :boats do
      resources :equipment, except: :index do
        resources :hour_meter_readings, only: %i[ new create destroy ]
        resources :maintenance_plans, except: :index do
          resources :plan_parts, only: %i[ create destroy ]
        end
        scope module: :equipment do
          resources :documents, only: :destroy
          resource :catalog_fitting, only: :create
          resource :replacement, only: %i[ new create ]
          resources :parts, only: %i[ create destroy ]
        end
      end
      resources :maintenance_tasks, except: :destroy do
        scope module: :maintenance_tasks do
          resource :cancellation, only: :create
        end
      end
      resources :interventions do
        scope module: :interventions do
          resources :attachments, only: :destroy
        end
      end
    end
  end

  # Email reminders of the account: delays, hours threshold, weekly digest, boats.
  resource :reminder_settings, only: %i[ edit update ] do
    scope module: :reminder_settings do
      resource :test_email, only: :create
    end
  end

  # The spare parts stock, shared by the boats of the account.
  resources :parts do
    scope module: :parts do
      resources :stock_movements, only: %i[ new create destroy ]
      resources :equipment_parts, only: %i[ create destroy ]
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  # Progressive web app: the service worker shows a clear page when the boat has no network.
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  root "home#show"
end
