require 'rails_helper'

RSpec.describe "Admin Poster Approval", type: :request do
  let(:admin_user) { create(:user, admin: true) }
  let(:regular_user) { create(:user) }
  let(:poster_user) { create(:user) }
  let!(:pending_poster) { create(:poster, user: poster_user, status: 'pending') }
  let!(:approved_poster) { create(:poster, user: poster_user, status: 'approved') }

  describe "PATCH /admin/users/:user_id/posters/:id/approve" do
    context "when user is admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(admin_user)
      end
      
      it "approves a pending poster" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/approve"
        
        expect(response).to have_http_status(:redirect)
        expect(pending_poster.reload.status).to eq('approved')
        expect(flash[:notice]).to eq('Poster approved successfully!')
      end

      it "does not approve an already approved poster" do
        patch "/admin/users/#{poster_user.id}/posters/#{approved_poster.id}/approve"
        
        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to eq('Poster is not pending review')
      end

      it "redirects back to user posters page" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/approve"
        
        expect(response).to redirect_to("/admin/users/#{poster_user.id}/posters")
      end
    end

    context "when user is not admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(regular_user)
      end
      
      it "redirects to root path" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/approve"
        
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "PATCH /admin/users/:user_id/posters/:id/reject" do
    context "when user is admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(admin_user)
      end
      
      it "rejects a pending poster" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/reject"
        
        expect(response).to have_http_status(:redirect)
        expect(pending_poster.reload.status).to eq('rejected')
        expect(flash[:notice]).to eq('Poster rejected successfully!')
      end

      it "does not reject an already approved poster" do
        patch "/admin/users/#{poster_user.id}/posters/#{approved_poster.id}/reject"
        
        expect(response).to have_http_status(:redirect)
        expect(flash[:alert]).to eq('Poster is not pending review')
      end

      it "redirects back to user posters page" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/reject"
        
        expect(response).to redirect_to("/admin/users/#{poster_user.id}/posters")
      end
    end

    context "when user is not admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(regular_user)
      end
      
      it "redirects to root path" do
        patch "/admin/users/#{poster_user.id}/posters/#{pending_poster.id}/reject"
        
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "GET /admin/users/:user_id/posters" do
    context "when user is admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(admin_user)
      end
      
      it "shows pending review posters first" do
        # Create multiple posters with different statuses, timestamps, and locations
        old_approved = create(:poster, user: poster_user, status: 'approved', created_at: 3.days.ago, 
                              latitude: 40.7589, longitude: -73.9851)
        recent_approved = create(:poster, user: poster_user, status: 'approved', created_at: 1.day.ago,
                                 latitude: 40.7505, longitude: -73.9934)
        old_pending = create(:poster, user: poster_user, status: 'pending', created_at: 2.days.ago,
                             latitude: 40.7614, longitude: -73.9776)
        recent_pending = create(:poster, user: poster_user, status: 'pending', created_at: 6.hours.ago,
                                latitude: 40.7484, longitude: -73.9857)
        
        get "/admin/users/#{poster_user.id}/posters"
        
        expect(response).to have_http_status(:success)
        
        # Extract poster IDs from response in order they appear
        poster_ids = response.body.scan(/poster-row-(\w+)/).flatten
        
        # Filter to only the test posters we created
        test_poster_ids = [recent_pending.id, old_pending.id, recent_approved.id, old_approved.id]
        filtered_poster_ids = poster_ids.select { |id| test_poster_ids.include?(id) }
        
        # Pending posters should appear first, then approved posters
        expected_order = [recent_pending.id, old_pending.id, recent_approved.id, old_approved.id]
        expect(filtered_poster_ids).to eq(expected_order)
      end
    end
  end

  describe "GET /admin/users/:user_id/posters with nearby posters data" do
    context "when user is admin" do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(admin_user)
      end
      
      it "includes nearby posters data in poster_data" do
        target_poster = create(:poster, user: poster_user, latitude: 40.7589, longitude: -73.9851, status: 'pending')
        nearby_approved = create(:poster, user: create(:user), latitude: 40.7505, longitude: -73.9934, status: 'approved')
        nearby_pending = create(:poster, user: create(:user), latitude: 40.7614, longitude: -73.9776, status: 'pending')
        nearby_rejected = create(:poster, user: create(:user), latitude: 40.7484, longitude: -73.9857, status: 'rejected')
        far_poster = create(:poster, user: create(:user), latitude: 34.0522, longitude: -118.2437, status: 'approved')
        
        get "/admin/users/#{poster_user.id}/posters"
        
        expect(response).to have_http_status(:success)
        expect(response.body).to include("data-admin-poster-map-nearby-posters-value")
        
        # Should include nearby poster data in the response
        expect(response.body).to include(nearby_approved.id)
        expect(response.body).to include(nearby_pending.id) 
        expect(response.body).to include(nearby_rejected.id)
        expect(response.body).not_to include(far_poster.id)
      end
    end
  end
end
