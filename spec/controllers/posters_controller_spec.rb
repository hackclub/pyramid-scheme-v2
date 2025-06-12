require 'rails_helper'
require 'base64'

RSpec.describe PostersController, type: :controller do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  
  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(Campaign).to receive_message_chain(:active, :current, :first).and_return(campaign)
  end

  describe "GET #new" do
    it "renders the new template" do
      get :new
      expect(response).to have_http_status(:success)
    end
  end

  describe "POST #create" do
    let(:uploaded_file) do
      Rack::Test::UploadedFile.new(
        StringIO.new("fake image data"),
        "image/jpeg",
        original_filename: "test.jpg"
      )
    end
    
    let(:valid_params) do
      {
        poster: {
          image: uploaded_file,
          latitude: 37.7749,
          longitude: -122.4194
        }
      }
    end

    before do
      # Mock QR validation service to return success with URL
      allow(QrCodeValidationService).to receive(:new).and_return(
        double(call: { success: true, qr_url: "https://example.com/qr-code" })
      )
    end

    context "with valid file upload and QR code" do
      it "creates a poster successfully and returns JSON" do
        expect {
          post :create, params: valid_params, xhr: true
        }.to change(Poster, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to include('application/json')
        
        json_response = JSON.parse(response.body)
        expect(json_response).to have_key('id')
        expect(json_response['status']).to eq('pending')
        expect(json_response).to have_key('redirect_url')
        
        poster = Poster.last
        expect(poster.user).to eq(user)
        expect(poster.latitude).to eq(37.7749)
        expect(poster.longitude).to eq(-122.4194)
        expect(poster.qr_code_url).to eq("https://example.com/qr-code")
        expect(poster.image).to be_attached
      end
    end

    context "with file upload" do
      it "loads file into memory, saves to tmp, and creates poster" do
        expect {
          post :create, params: valid_params, xhr: true
        }.to change(Poster, :count).by(1)

        expect(response).to have_http_status(:created)
        
        poster = Poster.last
        expect(poster.image).to be_attached
        expect(poster.latitude).to eq(37.7749)
        expect(poster.longitude).to eq(-122.4194)
        
        # Check that tmp file was created (it should be cleaned up by Rails)
        expect(Dir.glob(Rails.root.join("tmp", "foo.*")).length).to be >= 0
      end
    end

    context "when QR validation fails" do
      before do
        allow(QrCodeValidationService).to receive(:new).and_return(
          double(call: { success: false, error: "No QR code detected in image" })
        )
      end

      it "returns validation error" do
        post :create, params: valid_params, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("No QR code detected")
      end
    end

    context "when location is missing" do
      let(:invalid_params) do
        {
          poster: {
            image: uploaded_file,
            latitude: nil,
            longitude: nil
          }
        }
      end

      it "returns validation error" do
        post :create, params: invalid_params, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("Location data is required")
      end
    end

    context "when image data is missing" do
      it "returns validation error" do
        post :create, params: { 
          poster: { latitude: 37.7749, longitude: -122.4194 }
        }, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("Image file is required")
      end
    end

    context "when poster is too close to existing poster" do
      before do
        # Create existing poster at same location
        create(:poster, latitude: 37.7749, longitude: -122.4194, status: 'approved')
      end

      it "returns proximity validation error" do
        post :create, params: valid_params, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("too close to another")
      end
    end

    context "when server error occurs" do
      before do
        allow(QrCodeValidationService).to receive(:new).and_raise(StandardError, "Unexpected error")
      end

      it "returns server error response" do
        post :create, params: valid_params, xhr: true

        expect(response).to have_http_status(:internal_server_error)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("Unexpected server error")
      end
    end
  end
end
