require 'rails_helper'

RSpec.describe CreateVisitJob, type: :job do
  let(:user) { create(:user) }
  let(:referral_code) { user.referral_code }
  let(:ip_address) { '192.168.1.1' }
  let(:user_agent) { 'Mozilla/5.0' }

  describe '#perform' do
    context 'with poster_id parameter' do
      let(:poster) { create(:poster, user: user, poster_id: 'abc123') }

      it 'links visit to poster when poster exists' do
        # Ensure poster is created before the job runs
        poster
        
        CreateVisitJob.new.perform(referral_code, ip_address, user_agent, 'qr_code', nil, 'abc123')

        visit = Visit.last
        expect(visit.poster).to eq(poster)
        expect(visit.source).to eq('qr_code')
      end

      it 'creates visit without poster link when poster not found' do
        CreateVisitJob.new.perform(referral_code, ip_address, user_agent, 'qr_code', nil, 'nonexistent')

        visit = Visit.last
        expect(visit.poster).to be_nil
        expect(visit.source).to eq('qr_code')
      end
    end

    context 'without poster_id parameter' do
      it 'creates visit without poster link' do
        CreateVisitJob.new.perform(referral_code, ip_address, user_agent, 'link')

        visit = Visit.last
        expect(visit.poster).to be_nil
        expect(visit.source).to eq('link')
      end
    end
  end
end
