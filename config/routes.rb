Rails.application.routes.draw do
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Tax management with nested payments
  resources :taxes do
    resources :payments, except: [ :index, :show ] do
      member do
        patch :mark_paid
        get :calendar_event
      end
      collection do
        post :generate_next
      end
    end
  end

  # Root route
  root "taxes#index"
end
