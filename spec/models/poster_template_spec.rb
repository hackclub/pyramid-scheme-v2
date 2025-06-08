require 'rails_helper'

RSpec.describe PosterTemplate, type: :model do
  let(:campaign) { create(:campaign) }
  let(:poster_template) { build(:poster_template, campaign: campaign) }

  describe 'associations' do
    it { should belong_to(:campaign) }
    it { should have_many(:posters) }
  end

  describe 'validations' do
    it { should validate_presence_of(:qr_x) }
    it { should validate_presence_of(:qr_y) }
    it { should validate_presence_of(:qr_width) }
    it { should validate_numericality_of(:qr_x).is_greater_than_or_equal_to(0) }
    it { should validate_numericality_of(:qr_y).is_greater_than_or_equal_to(0) }
    it { should validate_numericality_of(:qr_width).is_greater_than(0) }
  end

  describe 'scopes' do
    let!(:active_template) { create(:poster_template, active: true, campaign: campaign) }
    let!(:inactive_template) { create(:poster_template, active: false, campaign: campaign) }

    it 'returns active templates' do
      expect(PosterTemplate.active).to include(active_template)
      expect(PosterTemplate.active).not_to include(inactive_template)
    end

    it 'returns templates for specific campaign' do
      other_campaign = create(:campaign)
      other_template = create(:poster_template, campaign: other_campaign)
      
      expect(PosterTemplate.for_campaign(campaign)).to include(active_template)
      expect(PosterTemplate.for_campaign(campaign)).not_to include(other_template)
    end
  end

  describe '#qr_position' do
    it 'returns hash with QR code position data' do
      template = build(:poster_template, qr_x: 100, qr_y: 200, qr_width: 50)
      expect(template.qr_position).to eq({ x: 100, y: 200, width: 50 })
    end
  end

  describe 'PDF attachment validation' do
    it 'is valid with PDF attachment' do
      template = build(:poster_template, campaign: campaign)
      expect(template).to be_valid
    end

    it 'is invalid without PDF attachment' do
      template = build(:poster_template, campaign: campaign)
      template.pdf.detach
      expect(template).not_to be_valid
      expect(template.errors[:pdf]).to include("can't be blank")
    end

    it 'is invalid with non-PDF file' do
      template = build(:poster_template, campaign: campaign)
      template.pdf.detach
      template.pdf.attach(
        io: File.open(Rails.root.join('spec', 'fixtures', 'files', 'test_image.jpg')),
        filename: 'test_image.jpg',
        content_type: 'image/jpeg'
      )
      expect(template).not_to be_valid
      expect(template.errors[:pdf]).to include('must be a PDF file')
    end
  end
end
