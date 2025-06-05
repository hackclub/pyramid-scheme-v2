FactoryBot.define do
  factory :poster do
    user { nil }
    latitude { "9.99" }
    longitude { "9.99" }
    location_description { "MyText" }
    status { "MyString" }
    description { "MyText" }
  end
end
