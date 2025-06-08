FactoryBot.define do
  factory :campaign do
    name { "MyString" }
    slug { "MyString" }
    description { "MyText" }
    redirect_url { "MyString" }
    active { false }
    start_date { "2025-06-08" }
    end_date { "2025-06-08" }
  end
end
