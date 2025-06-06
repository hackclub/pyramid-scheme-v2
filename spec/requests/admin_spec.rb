require 'rails_helper'

RSpec.describe "Admin", type: :request do
  let(:admin_user) { create(:user, :admin) }
  let(:regular_user) { create(:user) }
  
  before do
    # Set up some test data
    @poster = create(:poster, :pending)
    @ticket_transaction = create(:ticket_transaction, :pending)
    @visit = create(:visit)
  end

  describe "authentication and authorization" do
    context "when user is not logged in" do
      it "redirects to root path for all admin pages" do
        get "/admin"
        expect(response).to redirect_to(root_path)
        
        get "/admin/posters" 
        expect(response).to redirect_to(root_path)
        
        get "/admin/tickets"
        expect(response).to redirect_to(root_path)
        
        get "/admin/users"
        expect(response).to redirect_to(root_path)
        
        get "/admin/analytics"
        expect(response).to redirect_to(root_path)
      end
    end

    context "when user is logged in but not admin" do
      before do
        allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(regular_user)
        allow_any_instance_of(ApplicationController).to receive(:require_login).and_return(true)
      end

      it "redirects to root path for all admin pages" do
        get "/admin"
        expect(response).to redirect_to(root_path)
        
        get "/admin/posters"
        expect(response).to redirect_to(root_path)
        
        get "/admin/tickets"
        expect(response).to redirect_to(root_path)
        
        get "/admin/users"
        expect(response).to redirect_to(root_path)
        
        get "/admin/analytics"
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "admin pages" do
    before do
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(admin_user)
      allow_any_instance_of(ApplicationController).to receive(:require_login).and_return(true)
    end

    describe "GET /admin" do
      it "loads successfully" do
        get "/admin"
        expect(response).to have_http_status(:success)
      end

      it "shows pending actions when they exist" do
        get "/admin"
        expect(response.body).to include("items need your attention")
      end
    end

    describe "GET /admin/posters" do
      it "loads successfully" do
        get "/admin/posters"
        expect(response).to have_http_status(:success)
      end

      it "displays pending posters" do
        get "/admin/posters"
        expect(response.body).to include("Pending Reviews")
      end
    end

    describe "GET /admin/tickets" do
      it "loads successfully" do
        get "/admin/tickets"
        expect(response).to have_http_status(:success)
      end

      it "displays ticket management interface" do
        get "/admin/tickets"
        expect(response.body).to include("Ticket Management")
        expect(response.body).to include("Pending Approvals")
      end
    end

    describe "GET /admin/users" do
      it "loads successfully" do
        get "/admin/users"
        expect(response).to have_http_status(:success)
      end

      it "displays user management interface" do
        get "/admin/users"
        expect(response.body).to include("User Management")
        expect(response.body).to include("All Users")
      end
    end

    describe "GET /admin/analytics" do
      it "loads successfully" do
        get "/admin/analytics"
        expect(response).to have_http_status(:success)
      end

      it "displays analytics interface" do
        get "/admin/analytics"
        expect(response.body).to include("Program Analytics")
      end
    end
  end

  describe "poster actions" do
    before do
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(admin_user)
      allow_any_instance_of(ApplicationController).to receive(:require_login).and_return(true)
    end

    describe "PATCH /admin/posters/:id/approve" do
      it "approves the poster and creates ticket transaction" do
        expect {
          patch "/admin/posters/#{@poster.id}/approve"
        }.to change { @poster.reload.status }.from('pending').to('approved')
         .and change { TicketTransaction.count }.by(1)
        
        expect(response).to redirect_to("/admin/posters")
        follow_redirect!
        expect(response.body).to include("Poster approved and 3 tickets awarded!")
        
        # Check ticket transaction was created
        ticket = TicketTransaction.last
        expect(ticket.user).to eq(@poster.user)
        expect(ticket.amount).to eq(3)
        expect(ticket.transaction_type).to eq('poster')
        expect(ticket.status).to eq('approved')
      end
    end

    describe "PATCH /admin/posters/:id/reject" do
      it "rejects the poster" do
        expect {
          patch "/admin/posters/#{@poster.id}/reject"
        }.to change { @poster.reload.status }.from('pending').to('rejected')
        
        expect(response).to redirect_to("/admin/posters")
        follow_redirect!
        expect(response.body).to include("Poster rejected.")
      end
    end
  end

  describe "ticket actions" do
    before do
      allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(admin_user)
      allow_any_instance_of(ApplicationController).to receive(:require_login).and_return(true)
    end

    describe "PATCH /admin/tickets/:id/approve" do
      it "approves the ticket transaction" do
        expect {
          patch "/admin/tickets/#{@ticket_transaction.id}/approve"
        }.to change { @ticket_transaction.reload.status }.from('pending').to('approved')
        
        expect(@ticket_transaction.reload.approved_by).to eq(admin_user)
        expect(response).to redirect_to("/admin/tickets")
      end
    end

    describe "PATCH /admin/tickets/:id/reject" do
      it "rejects the ticket transaction" do
        expect {
          patch "/admin/tickets/#{@ticket_transaction.id}/reject"
        }.to change { @ticket_transaction.reload.status }.from('pending').to('rejected')
        
        expect(@ticket_transaction.reload.approved_by).to eq(admin_user)
        expect(response).to redirect_to("/admin/tickets")
      end
    end
  end
end
