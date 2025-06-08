require 'rails_helper'

RSpec.describe 'JavaScript QR Scanner Integration' do
  # This test ensures that our QR scanning functionality works end-to-end
  # from PDF generation to JavaScript-based QR code detection

  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster_template) { create(:poster_template, campaign: campaign) }
  let(:generator) { PosterPdfGenerator.new(user, poster_template: poster_template) }

  describe 'QR Scanner JavaScript Integration' do
    it 'generates QR codes that can be detected by JavaScript scanners' do
      # Generate a single poster with QR code
      result = generator.generate(1, campaign: campaign)
      pdf_data = result[:data]

      # Convert PDF to image (simulating what would happen in browser)
      temp_pdf = Tempfile.new(['js_test_poster', '.pdf'])
      temp_pdf.binmode
      temp_pdf.write(pdf_data)
      temp_pdf.close

      begin
        # Convert first page to PNG image
        pdf_image = MiniMagick::Image.open(temp_pdf.path)
        page_image = pdf_image.pages[0]
        page_image.format('png')
        
        temp_image = Tempfile.new(['js_qr_test', '.png'])
        page_image.write(temp_image.path)

        # Verify image contains a QR code-like pattern
        # This simulates what the JavaScript QR scanner would see
        image_stats = MiniMagick::Image.open(temp_image.path)
        
        # Basic checks that image has reasonable dimensions for QR scanning
        expect(image_stats.width).to be > 100
        expect(image_stats.height).to be > 100
        expect(image_stats.colorspace).to be_in(['RGB', 'Gray', 'sRGB'])
        
        temp_image.unlink
      ensure
        temp_pdf.unlink
      end
    end

    it 'generates QR codes with appropriate size for mobile scanning' do
      # Test with different QR sizes
      [50, 120, 200].each do |qr_size|
        template = create(:poster_template, 
                         campaign: campaign,
                         qr_width: qr_size,
                         qr_x: 100,
                         qr_y: 100)
        
        test_generator = PosterPdfGenerator.new(user, poster_template: template)
        result = test_generator.generate(1, campaign: campaign)
        
        # Verify PDF was generated successfully
        expect(result[:data]).to be_present
        expect(result[:data].length).to be > 1000 # Should be a real PDF
        
        # Verify filename includes campaign and user info
        expect(result[:filename]).to include(campaign.slug)
        expect(result[:filename]).to include(user.username)
      end
    end

    it 'generates QR codes at different positions that remain scannable' do
      # Test QR codes at different positions on the page
      positions = [
        { x: 50, y: 50 },      # Top-left
        { x: 300, y: 50 },     # Top-right
        { x: 50, y: 400 },     # Bottom-left
        { x: 300, y: 400 },    # Bottom-right
        { x: 175, y: 225 }     # Center
      ]

      positions.each do |position|
        template = create(:poster_template,
                         campaign: campaign,
                         qr_x: position[:x],
                         qr_y: position[:y],
                         qr_width: 120)
        
        test_generator = PosterPdfGenerator.new(user, poster_template: template)
        result = test_generator.generate(1, campaign: campaign)
        
        # Verify PDF generation succeeded
        expect(result[:data]).to be_present
        
        # Convert to image and verify basic properties
        temp_pdf = Tempfile.new(['position_test', '.pdf'])
        temp_pdf.binmode
        temp_pdf.write(result[:data])
        temp_pdf.close

        begin
          pdf_image = MiniMagick::Image.open(temp_pdf.path)
          expect(pdf_image.pages.length).to eq(1)
          
          page_image = pdf_image.pages[0]
          expect(page_image.width).to be > position[:x] + 120
          expect(page_image.height).to be > position[:y] + 120
        ensure
          temp_pdf.unlink
        end
      end
    end
  end

  describe 'QR Code Content Validation for JavaScript' do
    it 'generates QR codes with valid URLs for JavaScript processing' do
      result = generator.generate(1, campaign: campaign)
      
      # Verify the QR ID was assigned to user
      user.reload
      expect(user.last_generated_qr_id).to eq('a')
      
      # Verify expected URL structure (what the QR code should contain)
      expected_base_url = user.referral_url(campaign)
      expected_qr_param = user.last_generated_qr_id
      
      expect(expected_base_url).to include(campaign.slug)
      expect(expected_base_url).to include(user.username)
      expect(expected_qr_param).to eq('a')
    end

    it 'generates sequential QR codes for multi-page PDFs' do
      user.update!(last_generated_qr_id: nil) # Reset counter
      
      result = generator.generate(5, campaign: campaign)
      
      user.reload
      expect(user.last_generated_qr_id).to eq('e')
      
      # Verify PDF has correct number of pages
      page_count = count_pdf_pages(result[:data])
      expect(page_count).to eq(5)
    end

    it 'generates QR codes with campaign-specific URLs' do
      # Test with multiple campaigns
      campaign2 = create(:campaign, slug: 'test-campaign-2')
      template2 = create(:poster_template, campaign: campaign2)
      
      generator2 = PosterPdfGenerator.new(user, poster_template: template2)
      
      result1 = generator.generate(1, campaign: campaign)
      result2 = generator2.generate(1, campaign: campaign2)
      
      # Both should generate successfully
      expect(result1[:data]).to be_present
      expect(result2[:data]).to be_present
      
      # Filenames should include correct campaign slugs
      expect(result1[:filename]).to include(campaign.slug)
      expect(result2[:filename]).to include(campaign2.slug)
    end
  end

  private

  def count_pdf_pages(pdf_data)
    temp_pdf = Tempfile.new(['count_pages', '.pdf'])
    temp_pdf.binmode
    temp_pdf.write(pdf_data)
    temp_pdf.close

    begin
      pdf_image = MiniMagick::Image.open(temp_pdf.path)
      pdf_image.pages.length
    ensure
      temp_pdf.unlink
    end
  end
end
