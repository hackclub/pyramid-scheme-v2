require 'rails_helper'

RSpec.describe 'Admin Referred Signups', type: :request do
  let(:admin_user) { create(:user, admin: true) }
  let(:regular_user) { create(:user, admin: false) }
  let(:campaign) { create(:campaign, qualification_progress_field: 'progress', default_qualification_text: 'Waiting for qualification') }
  let(:referrer) { create(:user) }

  describe 'GET /admin/referred_signups' do
    context 'with admin user' do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(admin_user)
        
        # Create test data
        @signup1 = create(:referred_sign_up, 
          campaign: campaign, 
          referrer: referrer,
          signup_detected_at: 2.days.ago,
          qualified_detected_at: 1.day.ago,
          loops_data: { 'progress' => 'Step 2: Account verification complete' }
        )
        
        @signup2 = create(:referred_sign_up, 
          campaign: campaign, 
          referrer: referrer,
          signup_detected_at: 1.day.ago,
          qualified_detected_at: nil,
          loops_data: { 'progress' => 'Step 1: Email verification pending' }
        )
        
        @signup3 = create(:referred_sign_up, 
          campaign: campaign, 
          referrer: referrer,
          signup_detected_at: nil,
          qualified_detected_at: nil,
          loops_data: { 'progress' => 'Initial signup detected' }
        )
      end

      it 'loads successfully' do
        get '/admin/referred_signups'
        expect(response).to have_http_status(:success)
      end

      it 'includes signup progress in view' do
        get '/admin/referred_signups'
        expect(response.body).to include('Step 2: Account verification complete')
        expect(response.body).to include('Step 1: Email verification pending') 
        expect(response.body).to include('Initial signup detected')
      end

      it 'shows progress column header' do
        get '/admin/referred_signups'
        expect(response.body).to include('Progress')
      end

      it 'shows signup status badges' do
        get '/admin/referred_signups'
        expect(response.body).to include('Qualified')
        expect(response.body).to include('New Sign-up')
      end

      it 'shows tickets issued indicator for qualified signups' do
        @signup1.mark_tickets_issued!
        get '/admin/referred_signups'
        expect(response.body).to include('🎫 Tickets issued')
      end
    end

    context 'with non-admin user' do
      before do
        allow_any_instance_of(AdminController).to receive(:current_user).and_return(regular_user)
      end

      it 'redirects to root path' do
        get '/admin/referred_signups'
        expect(response).to redirect_to(root_path)
      end
    end
  end
end
