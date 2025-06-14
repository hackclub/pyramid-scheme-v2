require 'rails_helper'
require 'mini_magick'
require 'tempfile'

RSpec.describe 'PDF QR Code Scanning Integration', type: :feature do
  include QRCodeTestHelpers

  let(:user) { FactoryBot.create(:user) }
  let(:campaign) { FactoryBot.create(:campaign) }
  let(:poster_template) { FactoryBot.create(:poster_template) }

  before do
    # Ensure we have a poster template with basic positioning
    poster_template.update!(
      qr_x: 100,
      qr_y: 100,
      qr_width: 100
    )
  end

  describe 'Single-page PDF generation and QR scanning' do
    it 'generates a one-page PDF, converts it to an image, and scans for the expected URL' do
      # Generate PDF with a single QR code
      pdf_generator = PosterPdfGenerator.new(user, poster_template: poster_template)
      result = pdf_generator.generate(1, campaign: campaign)
      pdf_data = result[:data]

      expect(pdf_data).not_to be_empty

      # Convert PDF to image and scan for QR code
      Tempfile.create(['pdf_test', '.pdf']) do |pdf_file|
        pdf_file.binmode
        pdf_file.write(pdf_data)
        pdf_file.rewind

        # Convert first page to image
        Tempfile.create(['page_image', '.png']) do |image_file|
          convert_result = `convert -density 300 "#{pdf_file.path}[0]" "#{image_file.path}" 2>&1`
          expect($?.success?).to be(true), "PDF to image conversion failed: #{convert_result}"

          # Scan for QR code in the image
          scan_result = `zbarimg --quiet --raw "#{image_file.path}" 2>/dev/null`
          scanned_url = scan_result.strip

          # Verify the scanned URL contains the expected pattern
          expected_base_url = user.referral_url(campaign)
          expect(scanned_url).to start_with(expected_base_url.split('?').first)
          expect(scanned_url).to include(user.referral_code)

          # Verify it's a valid URL format
          expect(scanned_url).to match(/^https?:\/\//)
        end
      end
    end
  end

  describe 'Multi-page PDF generation and QR scanning' do
    it 'generates a multi-page PDF and checks the first and last pages for QR codes by converting to images and scanning' do
      # Generate PDF with multiple QR codes
      quantity = 5
      pdf_generator = PosterPdfGenerator.new(user, poster_template: poster_template)
      result = pdf_generator.generate(quantity, campaign: campaign)
      pdf_data = result[:data]

      expect(pdf_data).not_to be_empty

      Tempfile.create(['multi_pdf_test', '.pdf']) do |pdf_file|
        pdf_file.binmode
        pdf_file.write(pdf_data)
        pdf_file.rewind

        # Store URLs for comparison
        first_page_url = nil
        last_page_url = nil

        # Check first page
        Tempfile.create(['first_page', '.png']) do |first_image|
          convert_result = `convert -density 300 "#{pdf_file.path}[0]" "#{first_image.path}" 2>&1`
          expect($?.success?).to be(true), "First page conversion failed: #{convert_result}"

          scan_result = `zbarimg --quiet --raw "#{first_image.path}" 2>/dev/null`
          first_page_url = scan_result.strip

          expect(first_page_url).not_to be_empty, "No QR code found on first page"
          expect(first_page_url).to match(/^https?:\/\//)
          expect(first_page_url).to include(user.referral_code)

          # Extract QR ID from first page URL (from qr parameter)
          first_qr_id = first_page_url.match(/[?&]qr=([^&]+)/)[1]
          expect(first_qr_id).to match(/^[a-z0-9]+$/)
        end

        # Check last page
        last_page_index = quantity - 1
        Tempfile.create(['last_page', '.png']) do |last_image|
          convert_result = `convert -density 300 "#{pdf_file.path}[#{last_page_index}]" "#{last_image.path}" 2>&1`
          expect($?.success?).to be(true), "Last page conversion failed: #{convert_result}"

          scan_result = `zbarimg --quiet --raw "#{last_image.path}" 2>/dev/null`
          last_page_url = scan_result.strip

          expect(last_page_url).not_to be_empty, "No QR code found on last page"
          expect(last_page_url).to match(/^https?:\/\//)
          expect(last_page_url).to include(user.referral_code)

          # Extract QR ID from last page URL (from qr parameter)
          last_qr_id = last_page_url.match(/[?&]qr=([^&]+)/)[1]
          expect(last_qr_id).to match(/^[a-z0-9]+$/)
        end

        # Verify different QR IDs for different pages
        first_qr_id = first_page_url.match(/[?&]qr=([^&]+)/)[1]
        last_qr_id = last_page_url.match(/[?&]qr=([^&]+)/)[1]
        expect(last_qr_id).not_to eq(first_qr_id), "First and last page should have different QR codes"
      end
    end

    it 'verifies URL patterns match expected format across pages' do
      # Generate PDF with 3 pages for easier testing
      quantity = 3
      pdf_generator = PosterPdfGenerator.new(user, poster_template: poster_template)
      result = pdf_generator.generate(quantity, campaign: campaign)
      pdf_data = result[:data]

      Tempfile.create(['pattern_test_pdf', '.pdf']) do |pdf_file|
        pdf_file.binmode
        pdf_file.write(pdf_data)
        pdf_file.rewind

        scanned_urls = []

        # Scan all pages
        (0...quantity).each do |page_index|
          Tempfile.create(["page_#{page_index}", '.png']) do |page_image|
            convert_result = `convert -density 300 "#{pdf_file.path}[#{page_index}]" "#{page_image.path}" 2>&1`
            expect($?.success?).to be(true), "Page #{page_index} conversion failed"

            scan_result = `zbarimg --quiet --raw "#{page_image.path}" 2>/dev/null`
            url = scan_result.strip

            expect(url).not_to be_empty, "No QR code found on page #{page_index}"
            scanned_urls << url
          end
        end

        # Verify all URLs follow the same pattern but have different QR IDs
        base_pattern = scanned_urls.first.split('/')[0..-2].join('/')
        qr_ids = scanned_urls.map { |url| url.match(/[?&]qr=([^&]+)/)[1] }

        scanned_urls.each_with_index do |url, index|
          expect(url).to start_with(base_pattern), "Page #{index} URL doesn't match base pattern"
        end

        # All QR IDs should be unique
        expect(qr_ids.uniq.length).to eq(qr_ids.length), "QR IDs should be unique across pages"

        # All QR IDs should follow expected format (alphanumeric)
        qr_ids.each_with_index do |qr_id, index|
          expect(qr_id).to match(/^[a-z0-9]+$/), "Page #{index} QR ID '#{qr_id}' doesn't match expected format"
        end
      end
    end
  end
end
