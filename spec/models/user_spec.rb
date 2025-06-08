require 'rails_helper'

RSpec.describe User, type: :model do
  describe '#next_qr_ids' do
    let(:user) { create(:user) }

    context 'when user has no previous QR IDs' do
      it 'starts with "a"' do
        expect(user.next_qr_ids(1)).to eq(['a'])
      end

      it 'generates multiple sequential IDs' do
        expect(user.next_qr_ids(3)).to eq(['a', 'b', 'c'])
      end
    end

    context 'when user has previous QR IDs' do
      before { user.update!(last_generated_qr_id: 'c') }

      it 'continues from last ID' do
        expect(user.next_qr_ids(2)).to eq(['d', 'e'])
      end
    end

    context 'when reaching end of alphabet' do
      before { user.update!(last_generated_qr_id: 'z') }

      it 'continues with numbers' do
        expect(user.next_qr_ids(3)).to eq(['0', '1', '2'])
      end
    end

    context 'when reaching end of single digits' do
      before { user.update!(last_generated_qr_id: '9') }

      it 'continues with double characters' do
        expect(user.next_qr_ids(3)).to eq(['aa', 'ab', 'ac'])
      end
    end

    it 'updates last_generated_qr_id after generation' do
      ids = user.next_qr_ids(3)
      expect(user.reload.last_generated_qr_id).to eq('c')
    end
  end
end
