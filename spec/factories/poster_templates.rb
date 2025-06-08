FactoryBot.define do
  factory :poster_template do
    campaign { nil }
    name { "MyString" }
    description { "MyText" }
    active { false }
    qr_x { 1 }
    qr_y { 1 }
    qr_width { 1 }
  end
end
