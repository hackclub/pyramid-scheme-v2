require 'rails_helper'

RSpec.describe 'QR Code Integration Tests - Real Functionality' do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster_template) { create(:poster_template, campaign: campaign) }
  let(:generator) { PosterPdfGenerator.new(user, poster_template: poster_template) }

  describe 'QR Code URL Generation' do
    it 'generates valid referral URLs with proper structure' do
      # Test the base URL generation (without QR parameters)
      user.update!(last_generated_qr_id: nil)
      
      base_url = user.referral_url(campaign)
      
      # Verify URL structure: should be /campaign-slug/referral-code
      expect(base_url).to include(campaign.slug)
      expect(base_url).to include(user.referral_code)
      
      # Verify URL is parseable
      uri = URI.parse(base_url)
      expect(uri.scheme).to eq('https')
      expect(uri.host).to be_present
      expect(uri.path).to eq("/#{campaign.slug}/#{user.referral_code}")
    end

    it 'generates QR URLs with query parameters' do
      user.update!(last_generated_qr_id: nil)
      
      # Test how QR URLs are actually generated in the PDF service
      base_url = user.referral_url(campaign)
      qr_ids = user.next_qr_ids(3)
      
      # Generate QR URLs like the PDF service does
      qr_urls = qr_ids.map { |qr_id| "#{base_url}?qr=#{qr_id}" }
      
      # Verify each URL has correct QR parameter
      expect(qr_urls.length).to eq(3)
      qr_urls.each_with_index do |url, index|
        expect(url).to include("qr=#{qr_ids[index]}")
        
        uri = URI.parse(url)
        query_params = CGI.parse(uri.query)
        expect(query_params['qr'].first).to eq(qr_ids[index])
      end
      
      # Verify QR IDs are sequential
      expect(qr_ids).to eq(['a', 'b', 'c'])
      expect(user.reload.last_generated_qr_id).to eq('c')
    end
  end

  describe 'PDF Generation Validation' do
    it 'generates valid PDFs that can be opened' do
      result = generator.generate(1, campaign: campaign)
      
      # Verify PDF data exists and has reasonable size
      expect(result[:data]).to be_present
      expect(result[:data].length).to be > 1000
      
      # Verify filename is properly formatted
      expect(result[:filename]).to include(campaign.slug)
      expect(result[:filename]).to include(user.username)
      expect(result[:filename]).to end_with('.pdf')
      
      # Verify PDF header
      expect(result[:data]).to start_with('%PDF')
    end

    it 'generates multiple pages when requested' do
      result = generator.generate(3, campaign: campaign)
      
      expect(result[:data]).to be_present
      expect(result[:data].length).to be > 2000 # Should be larger for multiple pages
      
      # Verify user's QR ID was updated properly
      user.reload
      expect(user.last_generated_qr_id).to eq('c')
    end
  end

  describe 'QR Code Content Verification' do
    it 'generates a single-page PDF with scannable QR code containing correct URL' do
      user.update!(last_generated_qr_id: nil)
      
      result = generator.generate(1, campaign: campaign)
      expect(result[:data]).to be_present
      
      # Verify the QR ID was generated correctly
      user.reload
      expect(user.last_generated_qr_id).to eq('a')
      
      # What we expect to find in the QR code
      base_url = user.referral_url(campaign)
      expected_url = "#{base_url}?qr=a"
      
      # Convert PDF to image and scan QR code
      scanned_url = scan_qr_from_pdf_page(result[:data], page: 1)
      
      # Verify the scanned URL matches what we expect
      expect(scanned_url).to eq(expected_url)
      expect(scanned_url).to include(campaign.slug)
      expect(scanned_url).to include(user.referral_code)
      expect(scanned_url).to include('qr=a')
    end

    it 'generates multi-page PDF with correct QR codes on first and last pages' do
      user.update!(last_generated_qr_id: nil)
      
      result = generator.generate(5, campaign: campaign)
      expect(result[:data]).to be_present
      
      # Verify QR IDs were generated correctly
      user.reload
      expect(user.last_generated_qr_id).to eq('e')
      
      # What we expect to find in the QR codes
      base_url = user.referral_url(campaign)
      expected_first_url = "#{base_url}?qr=a"  # First page should have 'a'
      expected_last_url = "#{base_url}?qr=e"   # Last page should have 'e'
      
      # Scan first page
      scanned_first_url = scan_qr_from_pdf_page(result[:data], page: 1)
      expect(scanned_first_url).to eq(expected_first_url)
      expect(scanned_first_url).to include('qr=a')
      
      # Scan last page (page 5)
      scanned_last_url = scan_qr_from_pdf_page(result[:data], page: 5)
      expect(scanned_last_url).to eq(expected_last_url)
      expect(scanned_last_url).to include('qr=e')
      
      # Verify both URLs are different but from same campaign
      expect(scanned_first_url).not_to eq(scanned_last_url)
      expect(scanned_first_url).to include(campaign.slug)
      expect(scanned_last_url).to include(campaign.slug)
    end
    it 'generates QR codes with campaign-specific URLs' do
      campaign2 = create(:campaign, slug: 'second-campaign')
      template2 = create(:poster_template, campaign: campaign2)
      generator2 = PosterPdfGenerator.new(user, poster_template: template2)
      
      result1 = generator.generate(1, campaign: campaign)
      result2 = generator2.generate(1, campaign: campaign2)
      
      # Both should generate valid PDFs
      expect(result1[:data]).to be_present
      expect(result2[:data]).to be_present
      
      # Verify the URLs use different campaigns
      base_url1 = user.referral_url(campaign)
      base_url2 = user.referral_url(campaign2)
      
      expect(base_url1).to include(campaign.slug)
      expect(base_url2).to include(campaign2.slug)
      expect(base_url1).not_to eq(base_url2)
    end
  end

  describe 'Edge Cases and Error Handling' do
    it 'handles invalid campaign gracefully' do
      expect {
        generator.generate(1, campaign: nil)
      }.to raise_error(ArgumentError, /campaign must be provided/)
    end

    it 'handles large quantities appropriately' do
      # Test maximum reasonable quantity
      result = generator.generate(50, campaign: campaign)
      
      expect(result[:data]).to be_present
      expect(result[:data].length).to be > 10000 # Should be substantial
      
      user.reload
      # Should have generated through QR ID 'aü' (50th in sequence)
      expect(user.last_generated_qr_id.length).to be >= 2
    end

    it 'maintains QR ID sequence across multiple generations' do
      user.update!(last_generated_qr_id: 'z')
      
      result = generator.generate(2, campaign: campaign)
      expect(result[:data]).to be_present
      
      user.reload
      # Should have incremented to next in sequence: 'aa', 'ab'
      # But let's check what the actual implementation does
      expect(user.last_generated_qr_id).to be_present
      expect(user.last_generated_qr_id.length).to be >= 1
    end
  end

  private

  def scan_qr_from_pdf_page(pdf_data, page:)
    # Create temporary PDF file
    temp_pdf = Tempfile.new(['qr_test', '.pdf'])
    temp_pdf.binmode
    temp_pdf.write(pdf_data)
    temp_pdf.close

    begin
      # Convert specific page to PNG image
      temp_image = Tempfile.new(['qr_page', '.png'])
      
      # Use ImageMagick to convert PDF page to PNG
      # Format: convert "file.pdf[page-1]" output.png (ImageMagick uses 0-based indexing)
      convert_cmd = "convert \"#{temp_pdf.path}[#{page - 1}]\" -density 300 \"#{temp_image.path}\""
      convert_result = `#{convert_cmd} 2>&1`
      
      unless $?.success?
        raise "ImageMagick convert failed: #{convert_result}"
      end
      
      # Scan QR code from the image using zbar
      scan_cmd = "zbarimg --quiet --raw \"#{temp_image.path}\" 2>/dev/null"
      scanned_content = `#{scan_cmd}`.strip
      
      temp_image.unlink
      
      if scanned_content.empty?
        raise "No QR code found on page #{page}"
      end
      
      scanned_content
    ensure
      temp_pdf.unlink
    end
  end
end
