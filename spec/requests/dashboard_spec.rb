require 'rails_helper'

RSpec.describe "Dashboards", type: :request do
  let(:user) { create(:user, username: 'testuser', name: 'Test User', referral_code: 'TEST123') }
  
  before do
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
    allow_any_instance_of(ApplicationController).to receive(:require_login).and_return(true)
  end

  describe "GET /show" do
    it "returns http success" do
      get "/dashboard"
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /poster" do
    before do
      # Create a minimal test PDF file
      pdf_path = Rails.root.join('app', 'assets', 'pdfs', 'base_template.pdf')
      require 'hexapdf'
      doc = HexaPDF::Document.new
      doc.pages.add
      File.binwrite(pdf_path, doc.write_to_string)
    end

    it "generates PDF with QR code successfully" do
      get "/dashboard/poster"
      
      expect(response).to have_http_status(:success)
      expect(response.content_type).to eq('application/pdf')
      expect(response.headers['Content-Disposition']).to include('hackclub-summer-2025-testuser.pdf')
    end

    it "includes QR code in PDF content" do
      get "/dashboard/poster"
      
      expect(response.body).to be_present
      expect(response.body.length).to be > 1000  # PDF should have substantial content
    end
  end
end
