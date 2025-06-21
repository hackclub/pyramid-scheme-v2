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
end
