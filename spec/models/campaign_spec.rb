require 'rails_helper'

RSpec.describe Campaign, type: :model do
  let(:campaign) { build(:campaign) }
  subject { build(:campaign) }

  describe 'associations' do
    it { should have_many(:poster_templates) }
    it { should have_many(:posters) }
    it { should have_many(:ticket_transactions) }
    it { should have_many(:prizes) }
    it { should have_many(:visits) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:slug) }
    it { should validate_presence_of(:redirect_url) }
    
    it 'validates presence of slug when name is blank' do
      campaign = build(:campaign, name: nil, slug: nil)
      expect(campaign).not_to be_valid
      expect(campaign.errors[:slug]).to include("can't be blank")
    end

    it 'validates slug format' do
      campaign.slug = 'invalid_slug'
      expect(campaign).not_to be_valid
      expect(campaign.errors[:slug]).to include('is invalid')
    end

    it 'validates redirect_url format' do
      campaign.redirect_url = 'invalid-url'
      expect(campaign).not_to be_valid
      expect(campaign.errors[:redirect_url]).to include('is invalid')
    end

    describe 'referring_domain validation' do
      it 'allows valid domain names' do
        valid_domains = [
          'signup.athena.hackclub.com',
          'example.com',
          'sub.domain.example.org',
          'localhost',
          '127.0.0.1'
        ]
        
        valid_domains.each do |domain|
          campaign = build(:campaign, referring_domain: domain)
          expect(campaign).to be_valid, "#{domain} should be valid"
        end
      end

      it 'allows nil referring_domain' do
        campaign = build(:campaign, referring_domain: nil)
        expect(campaign).to be_valid
      end

      it 'allows empty referring_domain' do
        campaign = build(:campaign, referring_domain: '')
        expect(campaign).to be_valid
      end

      it 'rejects invalid domain formats' do
        invalid_domains = [
          'http://example.com',
          'https://example.com',
          'example.com/path',
          'example.com:8080',
          'space in domain.com',
          'domain..com',
          '.example.com',
          'example.com.'
        ]
        
        invalid_domains.each do |domain|
          campaign = build(:campaign, referring_domain: domain)
          expect(campaign).not_to be_valid, "#{domain} should be invalid"
          expect(campaign.errors[:referring_domain]).to include('is not a valid domain name')
        end
      end

      it 'ensures referring_domain uniqueness' do
        create(:campaign, referring_domain: 'example.com')
        duplicate_campaign = build(:campaign, referring_domain: 'example.com')
        expect(duplicate_campaign).not_to be_valid
        expect(duplicate_campaign.errors[:referring_domain]).to include('has already been taken')
      end
    end
  end

  describe 'scopes' do
    let!(:active_campaign) { create(:campaign, active: true) }
    let!(:inactive_campaign) { create(:campaign, active: false) }

    it 'returns active campaigns' do
      expect(Campaign.active).to include(active_campaign)
      expect(Campaign.active).not_to include(inactive_campaign)
    end
  end

  describe '#generate_slug' do
    it 'generates slug from name when slug is blank' do
      campaign = build(:campaign, name: 'Test Campaign', slug: '')
      campaign.valid?
      expect(campaign.slug).to eq('test-campaign')
    end

    it 'handles special characters in name' do
      campaign = build(:campaign, name: 'Test & Campaign!', slug: '')
      campaign.valid?
      expect(campaign.slug).to eq('test-campaign')
    end
  end

  describe '#active_and_current?' do
    it 'returns true for active campaign with no date restrictions' do
      campaign = create(:campaign, active: true, start_date: nil, end_date: nil)
      expect(campaign.active_and_current?).to be true
    end

    it 'returns false for inactive campaign' do
      campaign = create(:campaign, active: false)
      expect(campaign.active_and_current?).to be false
    end

    it 'returns false for campaign that has not started' do
      campaign = create(:campaign, active: true, start_date: 1.day.from_now)
      expect(campaign.active_and_current?).to be false
    end

    it 'returns false for campaign that has ended' do
      campaign = create(:campaign, active: true, end_date: 1.day.ago)
      expect(campaign.active_and_current?).to be false
    end
  end

  describe '#to_param' do
    it 'returns the slug' do
      campaign = build(:campaign, slug: 'test-campaign')
      expect(campaign.to_param).to eq('test-campaign')
    end
  end

  describe 'referring domain methods' do
    describe '.find_by_referring_domain' do
      it 'finds campaign by referring domain' do
        campaign = create(:campaign, referring_domain: 'signup.athena.hackclub.com')
        result = Campaign.find_by_referring_domain('signup.athena.hackclub.com')
        expect(result).to eq(campaign)
      end

      it 'returns nil when no campaign matches domain' do
        result = Campaign.find_by_referring_domain('nonexistent.domain.com')
        expect(result).to be_nil
      end

      it 'returns nil for empty domain' do
        result = Campaign.find_by_referring_domain('')
        expect(result).to be_nil
      end

      it 'returns nil for nil domain' do
        result = Campaign.find_by_referring_domain(nil)
        expect(result).to be_nil
      end
    end

    describe '#has_referring_domain?' do
      it 'returns true when campaign has referring domain' do
        campaign = create(:campaign, referring_domain: 'signup.athena.hackclub.com')
        expect(campaign.has_referring_domain?).to be true
      end

      it 'returns false when referring domain is nil' do
        campaign = create(:campaign, referring_domain: nil)
        expect(campaign.has_referring_domain?).to be false
      end

      it 'returns false when referring domain is empty' do
        campaign = create(:campaign, referring_domain: '')
        expect(campaign.has_referring_domain?).to be false
      end
    end
  end
end
