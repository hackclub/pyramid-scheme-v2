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

    it "loads the base template and adds QR code overlay" do
      # This test specifically checks that we can handle a real PDF with content
      get "/dashboard/poster"
      
      # Should not raise HexaPDF::Error about canvas with contents
      expect(response).to have_http_status(:success)
      
      # Verify it's actually a PDF
      expect(response.body).to start_with('%PDF')
    end

    it "actually embeds a QR code image in the PDF" do
      get "/dashboard/poster"
      
      expect(response).to have_http_status(:success)
      
      # Parse the PDF content to check for image objects
      require 'hexapdf'
      pdf_content = response.body
      
      # Check that the PDF contains our QR code image reference
      expect(pdf_content).to include('/QRCode')
      
      # Parse the PDF to verify image is embedded
      doc = HexaPDF::Document.new(io: StringIO.new(pdf_content))
      page = doc.pages[0]
      
      # Check that page has XObject resources
      expect(page.resources[:XObject]).not_to be_nil
      
      # Find our QR code image in the resources (resolve references first)
      xobjects = page.resources[:XObject].value
      qr_image = xobjects.values.map { |ref| doc.object(ref) }.find { |obj| obj[:Subtype] == :Image }
      expect(qr_image).not_to be_nil, "No image XObject found in PDF"
      
      # Verify the image has reasonable dimensions
      expect(qr_image[:Width]).to be > 100
      expect(qr_image[:Height]).to be > 100
      
      # Check page content stream includes the image
      content_streams = page[:Contents]
      content_streams = [content_streams] unless content_streams.is_a?(Array)
      
      combined_content = content_streams.map do |stream|
        if stream.respond_to?(:stream)
          stream.stream
        else
          stream.to_s
        end
      end.join
      
      expect(combined_content).to include('Do'), "PDF content should include 'Do' operator to draw image"
      expect(combined_content).to include('/QRCode'), "PDF content should reference QR code image"
    end
  end
end
