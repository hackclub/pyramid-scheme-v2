FactoryBot.define do
  factory :referred_sign_up do
    association :campaign
    association :referrer, factory: :user
    email { Faker::Internet.email }
    loops_data { {} }
    
    trait :with_signup_detected do
      signup_detected_at { Time.current }
    end
    
    trait :with_qualification do
      signup_detected_at { Time.current }
      qualified_detected_at { Time.current }
    end
    
    trait :with_tickets_issued do
      signup_detected_at { Time.current }
      qualified_detected_at { Time.current }
      tickets_issued_at { Time.current }
    end
  end
end
