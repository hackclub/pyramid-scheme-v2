require 'rails_helper'

RSpec.describe PosterTutorialController, type: :controller do
  let(:user) { create(:user, poster_tutorial_completed: false) }

  before do
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:logged_in?).and_return(true)
  end

  describe 'POST #complete' do
    it 'marks the tutorial as completed for the current user' do
      expect {
        post :complete
      }.to change { user.reload.poster_tutorial_completed? }.from(false).to(true)
      
      expect(response).to have_http_status(:ok)
    end
  end
end
