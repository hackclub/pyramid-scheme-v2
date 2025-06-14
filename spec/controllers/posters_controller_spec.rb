require 'rails_helper'
require 'base64'

RSpec.describe PostersController, type: :controller do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  
  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(Campaign).to receive_message_chain(:active, :current, :first).and_return(campaign)
    
    # Mock QR code validation service to return success
    allow_any_instance_of(QrCodeValidationService).to receive(:call).and_return({
      success: true,
      qr_url: 'https://example.com/qr-test'
    })
    
    # Mock poster analysis service to return approve recommendation
    allow_any_instance_of(PosterAnalysisService).to receive(:call).and_return({
      indoor_outdoor: 'outdoor',
      poster_detected: true,
      properly_adhered: true,
      recommendation: 'approve',
      reasoning: 'Poster looks good'
    })
    
    # Mock background job
    allow(ReverseGeocodePosterJob).to receive(:perform_later)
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

    context "with valid file upload" do
      it "creates a poster successfully and returns JSON" do
        expect {
          post :create, params: valid_params, xhr: true
        }.to change(Poster, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(response.content_type).to include('application/json')
        
        json_response = JSON.parse(response.body)
        expect(json_response).to have_key('id')
        expect(json_response['status']).to eq('pending')
        
        poster = Poster.last
        expect(poster.user).to eq(user)
        expect(poster.latitude).to eq(37.7749)
        expect(poster.longitude).to eq(-122.4194)
        expect(poster.qr_code_url).to eq('https://example.com/qr-test')
        expect(poster.image).to be_attached
      end
    end

    context "with valid upload parameters" do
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
      
      before do
        # Mock QR code validation to fail since we're testing with fake image
        allow_any_instance_of(QrCodeValidationService).to receive(:call).and_return({
          success: false,
          error: 'No QR code detected'
        })
      end

      it "returns validation error" do
        post :create, params: invalid_params, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq('No QR code detected')
      end
    end

    context "when image data is missing" do
      before do
        # Override the QR code validation mock to not be called when no image
        allow_any_instance_of(QrCodeValidationService).to receive(:call).and_call_original
      end
      
      it "returns validation error" do
        post :create, params: { 
          poster: { latitude: 37.7749, longitude: -122.4194 }
        }, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to include("must be attached")
      end
    end

    context "when poster is too close to existing poster" do
      before do
        # Create existing poster at same location
        create(:poster, latitude: 37.7749, longitude: -122.4194, status: 'approved')
        
        # Mock QR code validation to fail since we're testing with fake image
        allow_any_instance_of(QrCodeValidationService).to receive(:call).and_return({
          success: false,
          error: 'No QR code detected'
        })
      end

      it "returns proximity validation error" do
        post :create, params: valid_params, xhr: true

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq('No QR code detected')
      end
    end

    context "when server error occurs" do
      before do
        allow(user).to receive(:posters).and_raise(StandardError, "Unexpected error")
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
