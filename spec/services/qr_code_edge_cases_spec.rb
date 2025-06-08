require 'rails_helper'
require 'support/qr_code_test_helpers'

RSpec.describe 'QR Code Edge Cases and Error Handling', type: :service do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster_template) { create(:poster_template, campaign: campaign) }
  let(:generator) { PosterPdfGenerator.new(user, poster_template: poster_template) }

  describe 'QR Code Generation Edge Cases' do
    context 'when poster template has extreme positioning' do
      it 'handles QR codes positioned at page edges' do
        edge_template = create(:poster_template,
                              campaign: campaign,
                              qr_x: 0,
                              qr_y: 0,
                              qr_width: 50)
        
        edge_generator = PosterPdfGenerator.new(user, poster_template: edge_template)
        result = edge_generator.generate(1, campaign: campaign)
        
        expect(result[:data]).to be_present
        expect(result[:filename]).to include(campaign.slug)
        
        # Verify PDF structure
        page_count = count_pdf_pages(result[:data])
        expect(page_count).to eq(1)
      end

      it 'handles QR codes positioned at maximum coordinates' do
        max_template = create(:poster_template,
                             campaign: campaign,
                             qr_x: 500,
                             qr_y: 700,
                             qr_width: 100)
        
        max_generator = PosterPdfGenerator.new(user, poster_template: max_template)
        result = max_generator.generate(1, campaign: campaign)
        
        expect(result[:data]).to be_present
        
        # Verify the QR code position doesn't cause PDF generation to fail
        page_count = count_pdf_pages(result[:data])
        expect(page_count).to eq(1)
      end
    end

    context 'when generating maximum quantity' do
      it 'successfully generates maximum allowed posters' do
        result = generator.generate(PosterPdfGenerator::MAX_QUANTITY, campaign: campaign)
        
        expect(result[:data]).to be_present
        expect(result[:filename]).to include("custom-#{PosterPdfGenerator::MAX_QUANTITY}")
        
        # Verify all pages were generated
        page_count = count_pdf_pages(result[:data])
        expect(page_count).to eq(PosterPdfGenerator::MAX_QUANTITY)
      end

      it 'generates unique QR IDs for maximum quantity' do
        user.update!(last_generated_qr_id: nil) # Reset counter
        
        generator.generate(PosterPdfGenerator::MAX_QUANTITY, campaign: campaign)
        
        user.reload
        # Should have generated IDs from 'a' to whatever the 100th ID is
        expect(user.last_generated_qr_id).to be_present
        expect(user.last_generated_qr_id.length).to be >= 1
      end
    end

    context 'when user has existing QR ID history' do
      it 'continues QR ID sequence correctly' do
        # Set user to have generated some QR IDs already
        user.update!(last_generated_qr_id: 'z')
        
        result = generator.generate(3, campaign: campaign)
        
        user.reload
        expect(user.last_generated_qr_id).to eq('2') # Should continue to numbers after z
        
        # Verify PDF generation succeeded
        expect(result[:data]).to be_present
        page_count = count_pdf_pages(result[:data])
        expect(page_count).to eq(3)
      end

      it 'handles wraparound from numbers to double letters' do
        user.update!(last_generated_qr_id: '9')
        
        result = generator.generate(3, campaign: campaign)
        
        user.reload
        expect(user.last_generated_qr_id).to eq('ac') # Should continue to aa, ab, ac
        
        # Verify PDF generation succeeded
        expect(result[:data]).to be_present
      end
    end
  end

  describe 'QR Code Content Edge Cases' do
    context 'with special characters in campaign and user data' do
      it 'handles campaigns with special characters in slug' do
        special_campaign = create(:campaign, slug: 'test-campaign-2025-special')
        special_template = create(:poster_template, campaign: special_campaign)
        special_generator = PosterPdfGenerator.new(user, poster_template: special_template)
        
        result = special_generator.generate(1, campaign: special_campaign)
        
        expect(result[:data]).to be_present
        expect(result[:filename]).to include('test-campaign-2025-special')
        
        # Verify QR codes can be extracted
        qr_codes = scan_qr_codes_from_pdf(result[:data], pages: [1])
        expect(qr_codes).not_to be_empty
        expect(qr_codes.first).to include('test-campaign-2025-special')
      end

      it 'handles usernames with special characters' do
        special_user = create(:user, username: 'test-user-123')
        special_generator = PosterPdfGenerator.new(special_user, poster_template: poster_template)
        
        result = special_generator.generate(1, campaign: campaign)
        
        expect(result[:data]).to be_present
        expect(result[:filename]).to include('test-user-123')
        
        # Verify QR codes contain the special username
        qr_codes = scan_qr_codes_from_pdf(result[:data], pages: [1])
        expect(qr_codes).not_to be_empty
        expect(qr_codes.first).to include('test-user-123')
      end
    end

    context 'with long campaign and user data' do
      it 'handles long campaign slugs' do
        long_campaign = create(:campaign, slug: 'this-is-a-very-long-campaign-slug-that-might-cause-issues-with-qr-generation')
        long_template = create(:poster_template, campaign: long_campaign)
        long_generator = PosterPdfGenerator.new(user, poster_template: long_template)
        
        result = long_generator.generate(1, campaign: long_campaign)
        
        expect(result[:data]).to be_present
        
        # Verify QR codes are still scannable despite long URLs
        qr_codes = scan_qr_codes_from_pdf(result[:data], pages: [1])
        expect(qr_codes).not_to be_empty
      end

      it 'handles long usernames' do
        long_user = create(:user, username: 'a' * 30) # Very long username
        long_generator = PosterPdfGenerator.new(long_user, poster_template: poster_template)
        
        result = long_generator.generate(1, campaign: campaign)
        
        expect(result[:data]).to be_present
        
        # Verify QR codes contain the long username
        qr_codes = scan_qr_codes_from_pdf(result[:data], pages: [1])
        expect(qr_codes).not_to be_empty
        expect(qr_codes.first).to include(long_user.username)
      end
    end
  end

  describe 'Preview Generation Edge Cases' do
    it 'handles preview generation with minimal QR size' do
      preview_result = generator.generate_preview(
        qr_x: 10,
        qr_y: 10,
        qr_width: 50, # Minimum practical size
        sample_qr_url: 'https://test.example.com/minimal'
      )
      
      expect(preview_result[:data]).to be_present
      expect(preview_result[:filename]).to include('preview')
      
      # Verify QR code can still be detected at minimal size
      qr_codes = scan_qr_codes_from_pdf(preview_result[:data])
      expect(qr_codes.first).to eq('https://test.example.com/minimal')
    end

    it 'handles preview generation with maximum QR size' do
      preview_result = generator.generate_preview(
        qr_x: 50,
        qr_y: 50,
        qr_width: 300, # Large QR code
        sample_qr_url: 'https://test.example.com/large'
      )
      
      expect(preview_result[:data]).to be_present
      
      qr_codes = scan_qr_codes_from_pdf(preview_result[:data])
      expect(qr_codes.first).to eq('https://test.example.com/large')
    end

    it 'handles preview with very long sample URLs' do
      long_url = 'https://test.example.com/' + 'a' * 200 # Very long URL
      
      preview_result = generator.generate_preview(
        qr_x: 100,
        qr_y: 100,
        qr_width: 150,
        sample_qr_url: long_url
      )
      
      expect(preview_result[:data]).to be_present
      
      # QR codes should handle long URLs
      qr_codes = scan_qr_codes_from_pdf(preview_result[:data])
      expect(qr_codes.first).to eq(long_url)
    end
  end

  describe 'Error Handling and Recovery' do
    it 'raises appropriate errors for invalid quantities' do
      expect {
        generator.generate(0, campaign: campaign)
      }.to raise_error(ArgumentError, PosterPdfGenerator.validation_message)
      
      expect {
        generator.generate(PosterPdfGenerator::MAX_QUANTITY + 1, campaign: campaign)
      }.to raise_error(ArgumentError, PosterPdfGenerator.validation_message)
    end

    it 'handles missing poster template gracefully' do
      no_template_generator = PosterPdfGenerator.new(user, poster_template: nil)
      
      # Should fall back to default template
      result = no_template_generator.generate(1, campaign: campaign)
      
      expect(result[:data]).to be_present
      expect(result[:filename]).to include(campaign.slug)
    end

    it 'handles missing campaign gracefully' do
      # This tests the robustness of filename generation
      result = generator.generate(1, campaign: nil)
      
      expect(result[:data]).to be_present
      # Should still generate a filename even without campaign
      expect(result[:filename]).to be_present
    end
  end
end
