require 'rails_helper'

RSpec.describe DashboardController, type: :controller do
  let(:user) { create(:user) }
  
  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:logged_in?).and_return(true)
  end

  describe 'GET #custom_posters' do
    context 'with valid quantity' do
      it 'generates unique QR codes for each poster' do
        # Mock PDF generation to avoid file I/O issues in tests
        allow(controller).to receive(:send_data) do |data, options|
          response.status = 200
          response.content_type = options[:type]
          response.body = data
        end
        
        expect {
          get :custom_posters, params: { quantity: 3 }, format: :pdf
        }.to change { user.reload.last_generated_qr_id }.to('c')
      end

      it 'calls send_data with correct filename' do
        expect(controller).to receive(:send_data).with(
          anything,
          hash_including(
            filename: "hackclub-summer-2025-#{user.username}-custom-2.pdf",
            type: "application/pdf"
          )
        ) do |data, options|
          response.status = 200
          response.content_type = options[:type]
          response.body = data
        end
        
        get :custom_posters, params: { quantity: 2 }, format: :pdf
      end
    end

    context 'with invalid quantity' do
      it 'redirects with error for zero quantity' do
        get :custom_posters, params: { quantity: 0 }
        
        expect(response).to redirect_to(user_dashboard_path)
        expect(flash[:alert]).to eq(PosterPdfGenerator.validation_message)
      end

      it 'redirects with error for too many posters' do
        get :custom_posters, params: { quantity: PosterPdfGenerator::MAX_QUANTITY + 1 }
        
        expect(response).to redirect_to(user_dashboard_path)
        expect(flash[:alert]).to eq(PosterPdfGenerator.validation_message)
      end
    end
  end
end
