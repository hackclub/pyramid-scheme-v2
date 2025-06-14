require 'rails_helper'

RSpec.describe Poster, type: :model do
  let(:user) { create(:user) }
  
  describe 'validations' do
    
    it 'requires an image to be attached' do
      poster = build(:poster, user: user)
      poster.image.purge
      
      expect(poster).to be_invalid
      expect(poster.errors[:image]).to include('must be attached')
    end
  end
  

end
