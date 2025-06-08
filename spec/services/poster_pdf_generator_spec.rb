require 'rails_helper'

RSpec.describe PosterPdfGenerator do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:generator) { described_class.new(user) }

  describe '.valid_quantity?' do
    it 'returns true for valid quantities' do
      expect(described_class.valid_quantity?(1)).to be true
      expect(described_class.valid_quantity?(50)).to be true
      expect(described_class.valid_quantity?(100)).to be true
    end

    it 'returns false for invalid quantities' do
      expect(described_class.valid_quantity?(0)).to be false
      expect(described_class.valid_quantity?(101)).to be false
      expect(described_class.valid_quantity?(-1)).to be false
    end
  end

  describe '.validation_message' do
    it 'returns appropriate error message' do
      expect(described_class.validation_message).to eq("Please specify between 1 and 100 posters.")
    end
  end

  describe '#generate' do
    before do
      # Mock HexaPDF to avoid file I/O issues in tests
      canvas_mock = double('canvas')
      allow(canvas_mock).to receive(:fill_color)
      allow(canvas_mock).to receive(:rectangle).and_return(double('rectangle', fill: nil))
      
      page_mock = double('page')
      allow(page_mock).to receive(:canvas).with(type: :overlay).and_return(canvas_mock)
      
      doc_mock = double('document')
      allow(doc_mock).to receive(:pages).and_return([page_mock])
      allow(doc_mock).to receive(:import).and_return(page_mock)
      allow(doc_mock).to receive(:write_to_string).and_return('%PDF-1.4 mock content')
      
      allow(HexaPDF::Document).to receive(:open).and_return(doc_mock)
      allow(HexaPDF::Document).to receive(:new).and_return(doc_mock)
    end

    it 'generates PDF for valid quantity' do
      result = generator.generate(3, campaign: campaign)
      
      expect(result[:data]).to eq('%PDF-1.4 mock content')
      expect(result[:filename]).to eq("#{campaign.slug}-posters-#{user.username}-custom-3.pdf")
    end

    it 'generates single poster filename for quantity 1' do
      result = generator.generate(1, campaign: campaign)
      
      expect(result[:filename]).to eq("#{campaign.slug}-poster-#{user.username}.pdf")
    end

    it 'raises error for invalid quantity' do
      expect { generator.generate(0, campaign: campaign) }.to raise_error(ArgumentError, described_class.validation_message)
      expect { generator.generate(101, campaign: campaign) }.to raise_error(ArgumentError, described_class.validation_message)
    end
  end
end
