require 'rails_helper'

RSpec.describe "Custom Posters", type: :request do
  let(:user) { create(:user) }
  
  before do
    # Simulate logged in user
    session_data = { user_id: user.id }
    allow_any_instance_of(ApplicationController).to receive(:session).and_return(session_data)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end

  describe "GET /dashboard/custom_posters" do
    context "with quantity parameter" do
      it "returns a PDF successfully for quantity=1" do
        get "/dashboard/custom_posters?quantity=1"
        
        expect(response).to have_http_status(:success)
        expect(response.content_type).to include('application/pdf')
        expect(response.body).to start_with('%PDF')
      end

      it "returns a PDF successfully for quantity=2" do
        get "/dashboard/custom_posters?quantity=2"
        
        if response.status == 302
          puts "REDIRECT TO: #{response.location}"
          follow_redirect!
          puts "FLASH ALERT: #{flash[:alert]}"
          puts "RESPONSE BODY: #{response.body[0..500]}"
        end
        
        expect(response).to have_http_status(:success)
        expect(response.content_type).to include('application/pdf')
        expect(response.body).to start_with('%PDF')
      end

      it "returns a PDF successfully for quantity=5" do
        get "/dashboard/custom_posters?quantity=5"
        
        expect(response).to have_http_status(:success)
        expect(response.content_type).to include('application/pdf')
        expect(response.body).to start_with('%PDF')
      end

      it "updates user's last_generated_qr_id for multiple posters" do
        expect {
          get "/dashboard/custom_posters?quantity=3"
        }.to change { user.reload.last_generated_qr_id }.to('c')
      end
    end

    context "with invalid quantity" do
      it "redirects with error for quantity=0" do
        get "/dashboard/custom_posters?quantity=0"
        
        expect(response).to redirect_to('/dashboard')
        follow_redirect!
        expect(response.body).to include(PosterPdfGenerator.validation_message)
      end

      it "redirects with error for quantity over limit" do
        get "/dashboard/custom_posters?quantity=#{PosterPdfGenerator::MAX_QUANTITY + 1}"
        
        expect(response).to redirect_to('/dashboard')
        follow_redirect!
        expect(response.body).to include(PosterPdfGenerator.validation_message)
      end
    end
  end
end
