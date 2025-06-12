require 'rails_helper'

RSpec.describe QrCodeValidationService do
  let(:service) { described_class.new(image_file) }
  
  describe '#call' do
    context 'with a valid image file' do
      let(:image_file) do
        # Create a test image file attachment
        file = fixture_file_upload('files/test_image.jpg', 'image/jpeg')
        ActiveStorage::Blob.create_and_upload!(
          io: file,
          filename: 'test_image.jpg',
          content_type: 'image/jpeg'
        )
      end
      
      before do
        # Mock the quirc detection
        allow(Quirc).to receive(:decode).and_return(['https://example.com/qr-test'])
      end
      
      it 'detects QR code and returns success' do
        result = service.call
        
        expect(result[:success]).to be true
        expect(result[:qr_url]).to eq('https://example.com/qr-test')
        expect(result[:error]).to be_nil
      end
    end
    
    context 'when no QR code is detected' do
      let(:image_file) do
        file = fixture_file_upload('files/test_image.jpg', 'image/jpeg')
        ActiveStorage::Blob.create_and_upload!(
          io: file,
          filename: 'test_image.jpg', 
          content_type: 'image/jpeg'
        )
      end
      
      before do
        allow(Quirc).to receive(:decode).and_return([])
      end
      
      it 'returns failure with appropriate error message' do
        result = service.call
        
        expect(result[:success]).to be false
        expect(result[:qr_url]).to be_nil
        expect(result[:error]).to include('No QR code detected')
      end
    end
    
    context 'when QR code contains non-URL content' do
      let(:image_file) do
        file = fixture_file_upload('files/test_image.jpg', 'image/jpeg')
        ActiveStorage::Blob.create_and_upload!(
          io: file,
          filename: 'test_image.jpg',
          content_type: 'image/jpeg'
        )
      end
      
      before do
        allow(Quirc).to receive(:decode).and_return(['just some text'])
      end
      
      it 'returns failure when QR code is not a URL' do
        result = service.call
        
        expect(result[:success]).to be false
        expect(result[:qr_url]).to be_nil
        expect(result[:error]).to include('QR code does not contain a valid URL')
      end
    end
  end
end
