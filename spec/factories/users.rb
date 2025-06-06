FactoryBot.define do
  factory :user do
    sequence(:github_id) { |n| n }
    sequence(:username) { |n| "user#{n}" }
    sequence(:name) { |n| "User #{n}" }
    sequence(:email) { |n| "user#{n}@example.com" }
    github_access_token { "token123" }
    github_profile { {} }
    sequence(:referral_code) { |n| "ref#{n}" }
    birthday { 20.years.ago }
    admin { false }
    
    trait :admin do
      admin { true }
    end
    
    trait :under_18 do
      birthday { 16.years.ago }
    end
    
    trait :without_birthday do
      birthday { nil }
    end
  end
end
