require 'rails_helper'

RSpec.feature 'Campaign Creation', type: :feature do
  let(:admin_user) { create(:user, admin: true) }
  
  before do
    # Mock authentication
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(admin_user)
    allow_any_instance_of(ApplicationController).to receive(:admin_user?).and_return(true)
  end

  scenario 'displays validation errors when form submission fails' do
    visit '/admin/campaigns/new'
    
    # Submit form with invalid data
    fill_in 'Name', with: ''
    fill_in 'Redirect url', with: 'invalid-url'
    click_button 'Create Campaign'
    
    # Check that errors are displayed
    expect(page).to have_content('error')
    expect(page).to have_content("Name can't be blank")
    expect(page).to have_content('Redirect url is invalid')
  end
  
  scenario 'creates campaign successfully with valid data' do
    visit '/admin/campaigns/new'
    
    # Submit form with valid data
    fill_in 'Name', with: 'Test Campaign'
    fill_in 'Redirect url', with: 'https://example.com'
    fill_in 'Share text', with: 'Join this awesome campaign!'
    click_button 'Create Campaign'
    
    # Check success redirect
    expect(page).to have_current_path('/admin/campaigns')
    expect(page).to have_content('Campaign created successfully!')
  end
end
