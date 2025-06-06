FactoryBot.define do
  factory :ticket_transaction do
    association :user
    amount { 3 }
    description { "Test ticket transaction" }
    status { "pending" }
    transaction_type { "poster" }
    approved_by { nil }
    approved_at { nil }
    
    trait :pending do
      status { "pending" }
    end
    
    trait :approved do
      status { "approved" }
      approved_at { Time.current }
      association :approved_by, factory: [:user, :admin]
    end
    
    trait :rejected do
      status { "rejected" }
      approved_at { Time.current }
      association :approved_by, factory: [:user, :admin]
    end
    
    trait :sign_up do
      transaction_type { "sign_up" }
      amount { 5 }
      description { "Sign up bonus" }
    end
    
    trait :manual_adjustment do
      transaction_type { "manual_adjustment" }
      description { "Manual admin adjustment" }
    end
  end
end
