require 'rails_helper'

RSpec.describe AdminController, type: :controller do
  let(:admin_user) { create(:user, admin: true) }
  let(:regular_user) { create(:user, admin: false) }
  let(:test_user) { create(:user) }

  before do
    allow(controller).to receive(:current_user).and_return(regular_user)
  end

  describe 'access control' do
    it 'redirects non-admin users from posters page' do
      get :posters
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq('Access denied. Admin privileges required.')
    end

    it 'redirects non-admin users from user_posters page' do
      get :user_posters, params: { user_id: test_user.id }
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq('Access denied. Admin privileges required.')
    end
  end

  describe 'as admin user' do
    before do
      allow(controller).to receive(:current_user).and_return(admin_user)
    end

    describe 'GET #posters' do
      it 'loads successfully' do
        get :posters
        expect(response).to have_http_status(:success)
      end

      it 'loads pending posters' do
        poster = create(:poster, status: 'pending', user: test_user)
        get :posters
        expect(response).to have_http_status(:success)
        expect(controller.instance_variable_get(:@pending_posters)).to include(poster)
      end
    end

    describe 'GET #user_posters' do
      let!(:campaign) { create(:campaign) }
      let!(:poster1) { create(:poster, user: test_user, campaign: campaign, created_at: 2.days.ago, latitude: 40.7128, longitude: -74.0060) }
      let!(:poster2) { create(:poster, user: test_user, campaign: campaign, created_at: 1.day.ago, latitude: 40.7589, longitude: -73.9851) }
      let!(:poster3) { create(:poster, user: test_user, campaign: campaign, created_at: 3.days.ago, latitude: 40.6782, longitude: -73.9442) }

      it 'loads successfully' do
        get :user_posters, params: { user_id: test_user.id }
        expect(response).to have_http_status(:success)
      end

      it 'assigns the correct user' do
        get :user_posters, params: { user_id: test_user.id }
        expect(controller.instance_variable_get(:@user)).to eq(test_user)
      end

      it 'assigns user posters in chronological order (most recent first)' do
        get :user_posters, params: { user_id: test_user.id }
        user_posters = controller.instance_variable_get(:@user_posters)
        
        expect(user_posters.first).to eq(poster2)  # Most recent
        expect(user_posters.second).to eq(poster1) # Middle
        expect(user_posters.third).to eq(poster3)  # Oldest
      end

      it 'includes poster scan data' do
        # Create some visits (scans) for the poster
        create(:visit, qr_id: poster1.qr_id, country_name: 'United States')
        create(:visit, qr_id: poster1.qr_id, country_name: 'Canada')
        create(:visit, qr_id: poster1.qr_id, country_name: 'United States') # Duplicate country

        get :user_posters, params: { user_id: test_user.id }
        poster_data = controller.instance_variable_get(:@poster_data)
        
        poster1_data = poster_data.find { |data| data[:poster] == poster1 }
        expect(poster1_data[:unique_scans]).to eq(3)
        expect(poster1_data[:countries]).to match_array(['United States', 'Canada'])
      end

      it 'handles posters with no scans' do
        get :user_posters, params: { user_id: test_user.id }
        poster_data = controller.instance_variable_get(:@poster_data)
        
        poster2_data = poster_data.find { |data| data[:poster] == poster2 }
        expect(poster2_data[:unique_scans]).to eq(0)
        expect(poster2_data[:countries]).to be_empty
      end

      it 'returns 404 for non-existent user' do
        expect {
          get :user_posters, params: { user_id: 'nonexistent' }
        }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
