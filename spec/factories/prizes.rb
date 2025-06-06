FactoryBot.define do
  factory :prize do
    sequence(:name) { |n| "Prize #{n}" }
    cost { 100 }
    emoji { "🎁" }
    description { "An awesome prize" }
    active { true }
    position { 1 }
    
    trait :inactive do
      active { false }
    end
    
    trait :expensive do
      cost { 500 }
    end
    
    trait :cheap do
      cost { 10 }
    end
  end
end
