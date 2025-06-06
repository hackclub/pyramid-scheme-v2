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
        expect(response.body).to include("Earn iPads, Framework Laptops, and More by Inviting High Schoolers to Code This Summer")
      end

      it "displays the subtitle" do
        expect(response.body).to include("Get tickets for every friend who joins Hack Club Summer of Making 2025")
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
        expect(response.body).to include("Friends ship projects")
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

    # TODO: Add tests for visit data and prizes once database is properly set up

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
