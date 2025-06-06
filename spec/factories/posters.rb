FactoryBot.define do
  factory :poster do
    association :user
    latitude { 37.7749 }
    longitude { -122.4194 }
    status { "pending" }
    
    trait :pending do
      status { "pending" }
    end
    
    trait :approved do
      status { "approved" }
    end
    
    trait :rejected do
      status { "rejected" }
    end
    
    after(:build) do |poster|
      # Attach a dummy image file
      poster.image.attach(
        io: StringIO.new("fake image content"),
        filename: "test.jpg",
        content_type: "image/jpeg"
      )
    end
  end
end
