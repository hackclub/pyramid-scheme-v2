require 'rails_helper'

RSpec.describe "Home", type: :request do
  describe "GET /" do
    context "when not logged in" do
      before do
        get root_path
      end

      it "returns http success" do
        expect(response).to have_http_status(:success)
      end

      it "renders the home page content" do
        expect(response.body).to include("How It Works")
      end

      it "displays the main hero title" do
        expect(response.body).to include("Earn iPads, 3D Printers, and More by Inviting High Schoolers to Hack Club")
      end

      it "displays the subtitle" do
        expect(response.body).to include("Get tickets for every teenager <= 18 who joins Hack Club in 2025")
      end

      it "shows the login button for non-authenticated users" do
        expect(response.body).to include("Sign up")
        expect(response.body).to include("Sign in with your GitHub account to get started")
        expect(response.body).to include("/login")
      end

      it "does not show referral link section for non-authenticated users" do
        expect(response.body).not_to include("Your Referral Link")
      end

      it "does not show poster upload section for non-authenticated users" do
        expect(response.body).not_to include("Print Your Custom Poster")
      end

      it "does not show dashboard link for non-authenticated users" do
        expect(response.body).not_to include("View Your Referral Progress")
      end

      it "displays how it works section" do
        expect(response.body).to include("How It Works")
        expect(response.body).to include("Share your link")
        expect(response.body).to include("Print posters")
        expect(response.body).to include("Spend tickets")
      end

      it "displays FAQ section" do
        expect(response.body).to include("Frequently Asked Questions")
        expect(response.body).to include("Who can I refer?")
        expect(response.body).to include("When do I get tickets?")
      end

      it "displays social proof section" do
        expect(response.body).to include("People are referring friends right now!")
        expect(response.body).to include("unique visitors from referral links")
        expect(response.body).to include("total referral link visits")
        expect(response.body).to include("people signed up to refer")
      end

      it "includes the map component" do
        expect(response.body).to include('data-controller="map"')
        expect(response.body).to include("Referral Activity Around the World")
      end
    end

    context "with recently posted posters" do
    let!(:user1) { create(:user, username: "poster1") }
      let!(:user2) { create(:user, username: "poster2") }
    let!(:recent_poster1) do
    create(:poster, 
    user: user1, 
    status: :approved,
    city: "San Francisco",
    state: "CA",
      created_at: 2.hours.ago
      )
    end
    let!(:recent_poster2) do
    create(:poster, 
    user: user2, 
    status: :approved,
    city: "New York",
      state: "NY",
        created_at: 1.hour.ago
      )
    end
    let!(:old_poster) do
    create(:poster, 
    user: user1, 
    status: :approved,
      city: "Chicago",
        state: "IL",
        created_at: 1.week.ago
      )
    end
    let!(:visit1) { create(:visit, poster: recent_poster1) }
    let!(:visit2) { create(:visit, poster: recent_poster1) }
    let!(:visit3) { create(:visit, poster: recent_poster2) }

    before do
      get root_path
    end

    it "displays recently posted posters section" do
      expect(response.body).to include("Recently Posted Posters")
    end

    it "shows poster thumbnails" do
      expect(response.body).to include("poster-item")
      expect(response.body).to include("object-cover") # CSS class for images
    end

    it "shows poster locations without user names" do
      expect(response.body).to include("San Francisco, CA")
      expect(response.body).to include("New York, NY")
      expect(response.body).not_to include("poster1")
      expect(response.body).not_to include("poster2")
    end

    it "shows scan counts for posters" do
      expect(response.body).to include("2 scans")
      expect(response.body).to include("1 scan")
    end

    it "orders posters by most recent first" do
      # Check that the most recent poster (New York, 1 hour ago) appears before the older ones
      ny_position = response.body.index("New York, NY")
      sf_position = response.body.index("San Francisco, CA")
      chicago_position = response.body.index("Chicago, IL")
      
      expect(ny_position).to be < sf_position
      expect(sf_position).to be < chicago_position
    end

    it "limits to 6 recent posters" do
      expect(response.body.scan(/poster-item/).count).to be <= 6
    end

    it "shows all approved posters when there are few" do
      expect(response.body).to include("Chicago, IL") # Week-old poster still shows when there are few posters
    end
  end

  context "without prizes" do
    before do
      get root_path
    end

    it "shows fallback message when no prizes exist" do
      expect(response.body).to include("Amazing Prizes Coming Soon!")
    end
  end
  end

  # TODO: Add visit_data endpoint tests once database is properly set up
end
