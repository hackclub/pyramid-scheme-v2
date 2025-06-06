FactoryBot.define do
  factory :prize do
    name { "MyString" }
    description { "MyText" }
    cost { 1 }
    emoji { "MyString" }
    country_restrictions { "MyText" }
    active { false }
    position { 1 }
  end
end
