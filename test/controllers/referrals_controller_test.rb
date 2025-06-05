require "test_helper"

class ReferralsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      name: 'Test User', 
      email: 'test@example.com', 
      referral_code: 'testcode',
      github_id: 123456,
      username: 'testuser'
    )
  end

  test "should debounce scan logs - only one scan per second per IP" do
    # Clear existing scans
    Scan.delete_all
    
    # First request should create a scan
    assert_difference('Scan.count', 1) do
      get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.1" }
      assert_response :redirect
    end
    
    # Immediate second request should not create another scan (debounced)
    assert_no_difference('Scan.count') do
      get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.1" }
      assert_response :redirect
    end
  end

  test "should allow scans from different IP addresses simultaneously" do
    # Clear existing scans
    Scan.delete_all
    
    # First IP
    assert_difference('Scan.count', 1) do
      get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.1" }
    end
    
    # Different IP should not be debounced
    assert_difference('Scan.count', 1) do
      get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.2" }
    end
  end
  
  test "should allow scan after one second has passed" do
    # Clear existing scans
    Scan.delete_all
    
    # First request
    assert_difference('Scan.count', 1) do
      get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.1" }
    end
    
    # Travel forward in time by 2 seconds
    travel 2.seconds do
      assert_difference('Scan.count', 1) do
        get "/#{@user.referral_code}", headers: { "REMOTE_ADDR" => "192.168.1.1" }
      end
    end
  end
end
