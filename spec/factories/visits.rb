FactoryBot.define do
  factory :visit do
    # Generate exactly 12-character ID like the model expects
    sequence(:id) { |n| "v#{n.to_s.rjust(11, '0')}" }
    association :user
    referral_code { user&.referral_code || "testcode" }
    ip_address { "192.168.1.1" }
    user_agent { "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)" }
    source { "qr_code" }
    
    trait :qr_code do
      source { "qr_code" }
    end
    
    trait :link do
      source { "link" }
    end
    
    trait :geocoded do
      geocoded_at { Time.current }
      city { "San Francisco" }
      region { "California" }
      country_name { "United States" }
      country_code { "US" }
    end
    
    trait :with_referrer do
      referring_url { "https://example.com/page" }
    end
  end
end
