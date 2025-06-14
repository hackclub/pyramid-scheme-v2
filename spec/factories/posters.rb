FactoryBot.define do
  factory :poster do
    user
    latitude { 40.7128 }
    longitude { -74.0060 }
    city { "New York" }
    state { "NY" }
    address { "123 Test St" }
    status { "pending" }
    qr_code_url { "https://example.com/qr-code" }
    sequence(:qr_id) { |n| "poster#{n}" }
    
    after(:build) do |poster|
      # Attach a fake image
      poster.image.attach(
        io: StringIO.new("fake image data"),
        filename: "test.jpg",
        content_type: "image/jpeg"
      )
    end
    
    trait :approved do
      status { "approved" }
    end
    
    trait :rejected do
      status { "rejected" }
    end
  end
end
