FactoryBot.define do
  factory :ticket_transaction do
    user { nil }
    amount { "9.99" }
    description { "MyText" }
    status { "MyString" }
    transaction_type { "MyString" }
    approved_by { nil }
    approved_at { "2025-06-05 20:33:05" }
  end
end
