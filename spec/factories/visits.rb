FactoryBot.define do
  factory :visit do
    sequence(:referral_code) { |n| "ref#{n}" }
    ip_address { "192.168.1.1" }
    user_agent { "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" }
    source { :link }
    latitude { 40.7128 }
    longitude { -74.0060 }
    city { "New York" }
    region { "NY" }
    country_name { "United States" }
    country_code { "US" }
    geocoded_at { Time.current }
    location { "New York, NY, United States" }
    
    trait :qr_code do
      source { :qr_code }
    end
    
    trait :not_geocoded do
      latitude { nil }
      longitude { nil }
      city { nil }
      region { nil }
      country_name { nil }
      country_code { nil }
      geocoded_at { nil }
      location { nil }
    end
  end
end
