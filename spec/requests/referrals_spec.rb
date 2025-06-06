require 'rails_helper'

RSpec.describe "Referrals", type: :request do
  include ActiveJob::TestHelper
  let(:user) { User.create!(
    username: 'testuser', 
    referral_code: 'abc123',
    email: 'testuser@example.com',
    github_id: '12345'
  ) }

  describe "GET /:referral_code" do
    it "tracks the referring URL when provided" do
      get "/#{user.referral_code}", headers: { 'HTTP_REFERER' => 'https://twitter.com/post/123' }
      
      # Process the job synchronously
      perform_enqueued_jobs
      
      visit = Visit.last
      expect(visit.referring_url).to eq('https://twitter.com/post/123')
      expect(visit.referral_code).to eq(user.referral_code)
      expect(visit.source).to eq('link')
    end

    it "handles missing referring URL gracefully" do
      get "/#{user.referral_code}"
      
      # Process the job synchronously
      perform_enqueued_jobs
      
      visit = Visit.last
      expect(visit.referring_url).to be_nil
      expect(visit.referral_code).to eq(user.referral_code)
    end

    it "redirects to event URL with ref parameter" do
      get "/#{user.referral_code}"
      
      expect(response).to have_http_status(:found)
      expect(response.location).to include("ref=#{user.referral_code}")
    end

    it "returns 404 for invalid referral codes" do
      get "/invalid123"
      expect(response).to redirect_to(root_path)
    end
  end
end
