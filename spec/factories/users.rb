FactoryBot.define do
  factory :user do
    github_id { 1 }
    username { "MyString" }
    name { "MyString" }
    email { "MyString" }
    github_access_token { "MyString" }
    github_profile { "" }
  end
end
