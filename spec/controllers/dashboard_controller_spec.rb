require 'rails_helper'

RSpec.describe DashboardController, type: :controller do
  let(:user) { create(:user) }
  let!(:campaign) { create(:campaign) }
  
  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:logged_in?).and_return(true)
    # Ensure campaign exists for poster generation
    campaign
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
        # Mock HexaPDF to avoid file I/O issues in tests
        page_mock = double('page')
        
        canvas_mock = double('canvas')
        allow(canvas_mock).to receive(:fill_color)
        allow(canvas_mock).to receive(:rectangle).and_return(double('rectangle', fill: nil))
        allow(canvas_mock).to receive(:xobject)
        
        pages_mock = double('pages')
        allow(pages_mock).to receive(:add).and_return(page_mock)
        allow(pages_mock).to receive(:[]).with(0).and_return(page_mock)
        
        allow(page_mock).to receive(:canvas).with(type: :overlay).and_return(canvas_mock)
        allow(page_mock).to receive(:canvas).with(no_args).and_return(canvas_mock)
        allow(page_mock).to receive(:to_form_xobject).and_return(page_mock)
        allow(page_mock).to receive(:box).with(:media).and_return(double('box', width: 612, height: 792))
        
        doc_mock = double('document')
        allow(doc_mock).to receive(:pages).and_return(pages_mock)
        allow(doc_mock).to receive(:import).and_return(page_mock)
        allow(doc_mock).to receive(:write_to_string).and_return('%PDF-1.4 mock content')
        allow(doc_mock).to receive(:add).and_return(page_mock)
        
        allow(HexaPDF::Document).to receive(:open).and_return(doc_mock)
        allow(HexaPDF::Document).to receive(:new).and_return(doc_mock)
        
        # Use the same logic as the controller to determine which campaign will be used
        expected_campaign = Campaign.active.current.first || campaign
        
        expect(controller).to receive(:send_data).with(
          anything,
          hash_including(
            filename: "#{expected_campaign.slug}-posters-#{user.username}-custom-2.pdf",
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
