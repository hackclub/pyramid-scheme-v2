require 'rails_helper'

RSpec.describe QrCodeValidationService do
  include QRCodeTestHelpers
  
  describe '#call' do
    context 'with a valid QR code image' do
      let(:qr_url) { 'https://example.com/qr-test' }
      let(:test_image) { create_test_qr_image(qr_url) }
      let(:service) { described_class.new(test_image) }
      
      after do
        test_image.close
        test_image.unlink
      end
      
      it 'detects QR code and returns success' do
        result = service.call
        
        expect(result[:success]).to be true
        expect(result[:qr_url]).to eq(qr_url)
        expect(result[:error]).to be_nil
      end
    end

    context 'with an ActiveStorage blob' do
      let(:qr_url) { 'https://example.com/activestore-test' }
      let(:test_image) { create_test_qr_image(qr_url) }
      let(:blob) do
        ActiveStorage::Blob.create_and_upload!(
          io: test_image,
          filename: 'test_qr.png',
          content_type: 'image/png'
        )
      end
      let(:service) { described_class.new(blob) }
      
      after do
        test_image.close
        test_image.unlink
      end
      
      it 'detects QR code from blob and returns success' do
        result = service.call
        
        expect(result[:success]).to be true
        expect(result[:qr_url]).to eq(qr_url)
        expect(result[:error]).to be_nil
      end
    end

    context 'with an ActiveStorage attachment' do
      let(:user) { create(:user) }
      let(:poster) { build(:poster, user: user) }
      let(:qr_url) { 'https://example.com/attachment-test' }
      let(:test_image) { create_test_qr_image(qr_url) }
      let(:service) { described_class.new(poster.image) }
      
      before do
        # Detach the factory image and attach our QR code image
        poster.image.detach
        poster.image.attach(
          io: test_image,
          filename: 'test_qr.png',
          content_type: 'image/png'
        )
        poster.save!
      end
      
      after do
        test_image.close
        test_image.unlink
      end
      
      it 'detects QR code from attachment and returns success' do
        result = service.call
        
        expect(result[:success]).to be true
        expect(result[:qr_url]).to eq(qr_url)
        expect(result[:error]).to be_nil
      end
    end

    context 'with binary image data' do
      let(:qr_url) { 'https://example.com/binary-test' }
      let(:test_image) { create_test_qr_image(qr_url) }
      let(:image_data) { test_image.read }
      let(:service) { described_class.new(image_data) }
      
      before do
        test_image.rewind
      end
      
      after do
        test_image.close
        test_image.unlink
      end
      
      it 'detects QR code from binary data and returns success' do
        result = service.call
        
        expect(result[:success]).to be true
        expect(result[:qr_url]).to eq(qr_url)
        expect(result[:error]).to be_nil
      end
    end
    
    context 'when no QR code is detected' do
      let(:service) { described_class.new(fixture_file_upload('test_image.jpg', 'image/jpeg')) }
      
      it 'returns failure with appropriate error message' do
        result = service.call
        
        expect(result[:success]).to be false
        expect(result[:qr_url]).to be_nil
        expect(result[:error]).to include('No QR code detected')
      end
    end
    
    context 'when QR code contains non-URL content' do
      let(:qr_text) { 'just some text' }
      let(:test_image) { create_test_qr_image(qr_text) }
      let(:service) { described_class.new(test_image) }
      
      after do
        test_image.close
        test_image.unlink
      end
      
      it 'returns failure when QR code is not a URL' do
        result = service.call
        
        expect(result[:success]).to be false
        expect(result[:qr_url]).to be_nil
        expect(result[:error]).to include('QR code does not contain a valid URL')
        expect(result[:error]).to include(qr_text)
      end
    end

    context 'when image processing fails' do
      let(:service) { described_class.new(nil) }
      
      it 'returns failure with error message' do
        result = service.call
        
        expect(result[:success]).to be false
        expect(result[:qr_url]).to be_nil
        expect(result[:error]).to include('Failed to process image')
      end
    end
  end
end
