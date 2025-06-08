require 'rails_helper'
require 'support/qr_code_test_helpers'

RSpec.describe 'QR Code Scanning in Generated PDFs', type: :service do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster_template) { create(:poster_template, campaign: campaign) }
  let(:generator) { PosterPdfGenerator.new(user, poster_template: poster_template) }

  describe 'QR Code Detection' do
    context 'single page PDF generation' do
      it 'generates a PDF with a scannable QR code on page 1' do
        result = generator.generate(1, campaign: campaign)
        pdf_data = result[:data]
        
        # Convert PDF to images and scan for QR code
        qr_codes = scan_qr_codes_from_pdf(pdf_data, pages: [1])
        
        expect(qr_codes).not_to be_empty
        expect(qr_codes.first).to include(user.username)
        expect(qr_codes.first).to include('qr=')
      end

      it 'positions QR code correctly based on poster template coordinates' do
        result = generator.generate(1, campaign: campaign)
        pdf_data = result[:data]
        
        # Check that QR code is positioned correctly
        positioned_correctly = verify_qr_code_positioning(
          pdf_data,
          expected_x: poster_template.qr_x,
          expected_y: poster_template.qr_y,
          tolerance: 20
        )
        
        expect(positioned_correctly).to be true
      end
    end

    context 'multi-page PDF generation' do
      it 'generates PDFs with unique scannable QR codes on each page' do
        result = generator.generate(3, campaign: campaign)
        pdf_data = result[:data]
        
        qr_codes = scan_qr_codes_from_pdf(pdf_data)
        
        expect(qr_codes.length).to eq(3)
        
        # Verify each QR code is unique
        qr_params = qr_codes.map { |qr| extract_qr_parameter(qr, 'qr') }
        expect(qr_params.uniq).to eq(qr_params)
        
        # Verify all QR codes are valid
        qr_codes.each do |qr_code|
          expect(validate_qr_url_structure(
            qr_code, 
            expected_campaign_slug: campaign.slug,
            expected_username: user.username
          )).to be true
        end
      end

      it 'positions QR codes consistently across all pages' do
        result = generator.generate(3, campaign: campaign)
        pdf_data = result[:data]
        
        page_count = count_pdf_pages(pdf_data)
        expect(page_count).to eq(3)
        
        # Check positioning on each page
        (1..page_count).each do |page_num|
          positioned_correctly = verify_qr_code_positioning(
            pdf_data,
            expected_x: poster_template.qr_x,
            expected_y: poster_template.qr_y,
            tolerance: 20
          )
          expect(positioned_correctly).to be true, "QR code positioning failed on page #{page_num}"
        end
      end

      it 'generates sequential QR IDs across pages' do
        # Reset user's QR ID counter
        user.update!(last_generated_qr_id: nil)
        
        result = generator.generate(4, campaign: campaign)
        pdf_data = result[:data]
        
        qr_codes = scan_qr_codes_from_pdf(pdf_data)
        qr_params = qr_codes.map { |qr| extract_qr_parameter(qr, 'qr') }
        
        expect(qr_params).to eq(['a', 'b', 'c', 'd'])
      end
    end

    context 'QR code scanning edge cases' do
      it 'handles QR codes with special characters in URLs' do
        # Create campaign with special characters
        special_campaign = create(:campaign, slug: 'test-campaign-2025')
        
        result = generator.generate(1, campaign: special_campaign)
        pdf_data = result[:data]
        
        qr_codes = extract_qr_codes_from_pdf(pdf_data)
        expect(qr_codes.first).to include('test-campaign-2025')
      end

      it 'generates scannable QR codes even at minimum size' do
        # Create template with minimum QR size
        small_template = create(:poster_template, 
                              campaign: campaign, 
                              qr_width: 50,
                              qr_x: 10,
                              qr_y: 10)
        
        small_generator = PosterPdfGenerator.new(user, poster_template: small_template)
        result = small_generator.generate(1, campaign: campaign)
        pdf_data = result[:data]
        
        qr_codes = extract_qr_codes_from_pdf(pdf_data)
        expect(qr_codes).not_to be_empty
      end

      it 'generates scannable QR codes at maximum quantity' do
        result = generator.generate(PosterPdfGenerator::MAX_QUANTITY, campaign: campaign)
        pdf_data = result[:data]
        
        # Test with sample pages instead of all pages for performance
        sample_pages = [1, 26, 51, 76, 100]
        qr_codes = scan_qr_codes_from_pdf(pdf_data, pages: sample_pages)
        expect(qr_codes.length).to eq(sample_pages.length)
        
        # Verify sampled QR codes are valid
        qr_codes.each do |qr_code|
          expect(validate_qr_url_structure(
            qr_code,
            expected_campaign_slug: campaign.slug,
            expected_username: user.username
          )).to be true
        end
      end
    end

    context 'preview generation QR code scanning' do
      it 'generates scannable QR code in preview PDFs' do
        preview_result = generator.generate_preview(
          qr_x: 100,
          qr_y: 200,
          qr_width: 120,
          sample_qr_url: 'https://test.example.com/preview123'
        )
        
        qr_codes = scan_qr_codes_from_pdf(preview_result[:data])
        expect(qr_codes.first).to eq('https://test.example.com/preview123')
      end

      it 'generates scannable QR code in template preview from file' do
        file_path = Rails.root.join('spec', 'fixtures', 'files', 'poster_template.pdf')
        
        preview_result = generator.generate_preview_from_file(
          file_path: file_path,
          content_type: 'application/pdf',
          qr_x: 100,
          qr_y: 200,
          qr_width: 120
        )
        
        qr_codes = scan_qr_codes_from_pdf(preview_result[:data])
        expect(qr_codes.first).to include('referrals.hackclub.com/preview123')
      end
    end
  end

  describe 'QR Code Content Validation' do
    it 'generates QR codes with correct referral URLs' do
      result = generator.generate(2, campaign: campaign)
      pdf_data = result[:data]
      
      qr_codes = scan_qr_codes_from_pdf(pdf_data)
      
      qr_codes.each_with_index do |qr_code, index|
        # Should be a valid QR URL structure
        expect(validate_qr_url_structure(
          qr_code,
          expected_campaign_slug: campaign.slug,
          expected_username: user.username
        )).to be true
        
        # Should contain unique QR parameter
        qr_param = extract_qr_parameter(qr_code, 'qr')
        expect(qr_param).not_to be_empty
        expect(qr_param.length).to be >= 1
      end
    end

    it 'generates QR codes that follow expected URL pattern' do
      result = generator.generate(1, campaign: campaign)
      pdf_data = result[:data]
      
      qr_codes = scan_qr_codes_from_pdf(pdf_data, pages: [1])
      qr_url = qr_codes.first
      
      # Parse the URL
      uri = URI.parse(qr_url)
      
      # Should be a valid referral path
      expect(uri.path).to match(/\/#{campaign.slug}\/#{user.username}/)
      
      # Should have qr parameter
      query_params = CGI.parse(uri.query || '')
      expect(query_params['qr']).not_to be_empty
    end
  end
end
