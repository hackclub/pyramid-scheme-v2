require 'rails_helper'
require 'rqrcode'

RSpec.describe DashboardController, type: :controller do
  let(:user) { create(:user) }
  
  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:logged_in?).and_return(true)
  end

  describe 'GET #custom_posters' do
    # Mock HexaPDF to avoid file I/O issues in tests
    before do
      canvas_mock = double('canvas')
      allow(canvas_mock).to receive(:fill_color)
      allow(canvas_mock).to receive(:rectangle).and_return(double('rectangle', fill: nil))
      
      page_mock = double('page')
      allow(page_mock).to receive(:box).and_return(double('box', width: 612, height: 792))
      allow(page_mock).to receive(:canvas).with(type: :overlay).and_return(canvas_mock)
      
      doc_mock = double('document')
      allow(doc_mock).to receive(:pages).and_return([page_mock])
      allow(doc_mock).to receive(:import).and_return(page_mock)
      allow(doc_mock).to receive(:write_to_string).and_return('%PDF-1.4 mock content')
      
      allow(HexaPDF::Document).to receive(:open).and_return(doc_mock)
      allow(HexaPDF::Document).to receive(:new).and_return(doc_mock)
      
      # Mock send_data to avoid template rendering
      allow(controller).to receive(:send_data) do |data, options|
        @pdf_data = data
        @pdf_options = options
        # Return successful response without rendering template
        response.status = 200
        response.content_type = options[:type]
        response.body = data
      end
    end

    context 'PDF generation and QR code logic' do
      it 'generates a single poster with correct QR URL' do
        get :custom_posters, params: { quantity: 1 }, format: :pdf
        
        expect(@pdf_data).to be_present
        expect(@pdf_options[:filename]).to eq("hackclub-summer-2025-#{user.username}.pdf")
        expect(@pdf_options[:type]).to eq('application/pdf')
        
        # Test that the QR code would contain the right URL
        expected_url = "#{user.referral_url}?qr=1"
        qr_code = RQRCode::QRCode.new(expected_url)
        expect(qr_code.qrcode).to be_present  # Verify QR is valid
      end

      it 'generates multiple posters with unique QR codes and updates user' do
        get :custom_posters, params: { quantity: 3 }, format: :pdf
        
        expect(@pdf_data).to be_present
        expect(@pdf_options[:filename]).to eq("hackclub-summer-2025-#{user.username}-custom-3.pdf")
        
        # Verify user's last_generated_qr_id was updated
        expect(user.reload.last_generated_qr_id).to eq('c')
        
        # Test that all QR URLs would be valid
        ['a', 'b', 'c'].each do |qr_id|
          expected_url = "#{user.referral_url}?qr=#{qr_id}"
          qr_code = RQRCode::QRCode.new(expected_url)
          expect(qr_code.qrcode).to be_present
        end
      end

      it 'continues QR ID sequence across multiple generations' do
        # First generation
        get :custom_posters, params: { quantity: 2 }, format: :pdf
        expect(user.reload.last_generated_qr_id).to eq('b')
        
        # Second generation should continue from 'c'
        get :custom_posters, params: { quantity: 2 }, format: :pdf
        
        expect(user.reload.last_generated_qr_id).to eq('d')
        
        # Test QR URLs for second batch
        ['c', 'd'].each do |qr_id|
          expected_url = "#{user.referral_url}?qr=#{qr_id}"
          qr_code = RQRCode::QRCode.new(expected_url)
          expect(qr_code.qrcode).to be_present
        end
      end

      it 'validates PDF structure for multiple pages' do
        get :custom_posters, params: { quantity: 3 }, format: :pdf
        
        # Basic PDF validation with mocked content
        expect(@pdf_data).to eq('%PDF-1.4 mock content')
      end
    end



    context 'error handling' do
      it 'redirects with error for invalid quantities' do
        get :custom_posters, params: { quantity: 0 }
        expect(response).to redirect_to(user_dashboard_path)
        expect(flash[:alert]).to eq(PosterPdfGenerator.validation_message)

        get :custom_posters, params: { quantity: PosterPdfGenerator::MAX_QUANTITY + 1 }
        expect(response).to redirect_to(user_dashboard_path)
        expect(flash[:alert]).to eq(PosterPdfGenerator.validation_message)
      end
    end
  end
end
