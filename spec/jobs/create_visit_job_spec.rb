require 'rails_helper'

RSpec.describe CreateVisitJob, type: :job do
  describe '#perform' do
    it 'creates a visit with referring URL' do
      expect {
        CreateVisitJob.perform_now(
          'ABC123',
          '192.168.1.1',
          'Mozilla/5.0 (iPhone)',
          'link',
          'https://twitter.com/post/123'
        )
      }.to change(Visit, :count).by(1)

      visit = Visit.last
      expect(visit.referral_code).to eq('ABC123')
      expect(visit.ip_address).to eq('192.168.1.1')
      expect(visit.user_agent).to eq('Mozilla/5.0 (iPhone)')
      expect(visit.source).to eq('link')
      expect(visit.referring_url).to eq('https://twitter.com/post/123')
    end

    it 'creates a visit without referring URL' do
      expect {
        CreateVisitJob.perform_now(
          'ABC123',
          '192.168.1.1',
          'Mozilla/5.0 (iPhone)',
          'link'
        )
      }.to change(Visit, :count).by(1)

      visit = Visit.last
      expect(visit.referring_url).to be_nil
    end

    it 'skips duplicate visits from same IP' do
      # Create a recent visit
      CreateVisitJob.perform_now('ABC123', '192.168.1.1', 'Mozilla/5.0', 'link')

      # Try to create another visit immediately - should be skipped
      expect {
        CreateVisitJob.perform_now('ABC123', '192.168.1.1', 'Mozilla/5.0', 'link')
      }.not_to change(Visit, :count)
    end
  end
end
