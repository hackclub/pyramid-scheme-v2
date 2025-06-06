require 'rails_helper'

RSpec.feature "Home page when logged in", type: :feature do
  let(:user) { create(:user) }
  
  before do
    # Mock session to simulate being logged in
    allow_any_instance_of(ApplicationController).to receive(:logged_in?).and_return(true)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end

  scenario "shows referral link with copy button instead of 'Get My Referral Link' button" do
    visit root_path
    
    # Should show the referral link in an input field
    expect(page).to have_field(with: user.referral_url)
    
    # Should have a copy button
    expect(page).to have_button("Copy Link")
    
    # Should NOT have the old "Get My Referral Link" button
    expect(page).not_to have_link("Get My Referral Link →")
  end

  scenario "shows 'Go to Dashboard' button" do
    visit root_path
    
    # Should have a prominent "Go to Dashboard" button
    expect(page).to have_link("Go to Dashboard", href: user_dashboard_path)
  end

  scenario "both buttons are prominently displayed in hero section" do
    visit root_path
    
    # Both should be in the hero section (the gradient section at top)
    within('.bg-gradient-to-r.from-red-500.to-orange-500') do
      expect(page).to have_field(with: user.referral_url)
      expect(page).to have_button("Copy Link")
      expect(page).to have_link("Go to Dashboard")
    end
  end
end
