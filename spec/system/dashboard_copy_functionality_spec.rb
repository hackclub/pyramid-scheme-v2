require 'rails_helper'

RSpec.describe "Dashboard Copy Functionality", type: :system, js: true do
  let(:user) { 
    User.create!(
      username: 'testuser',
      email: 'test@example.com',
      github_id: '12345',
      referral_code: 'abc123'
    )
  }

  before do
    # Simulate login by setting session
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
    allow_any_instance_of(ApplicationController).to receive(:logged_in?).and_return(true)
  end

  it "shows copy toast notification when copy button is clicked" do
    visit user_dashboard_path
    
    # Find the copy button and click it
    copy_button = find('button', text: '📋 Copy')
    copy_button.click
    
    # Check that the toast notification appears
    expect(page).to have_css('#copy-toast', visible: true)
    expect(page).to have_content('Referral link copied to clipboard!')
    
    # Verify button shows feedback
    expect(copy_button).to have_content('✅ Copied!')
  end
end
