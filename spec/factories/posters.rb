FactoryBot.define do
  factory :poster do
    user
    latitude { 40.7128 }
    longitude { -74.0060 }
    location_description { "Test location" }
    description { "Test poster description" }
    status { "pending" }
    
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
