FactoryBot.define do
  factory :campaign do
    sequence(:name) { |n| "Test Campaign #{n}" }
    sequence(:slug) { |n| "test-campaign-#{n}" }
    redirect_url { "https://example.com" }
    active { true }
    start_date { 1.week.ago }
    end_date { 1.week.from_now }
    emoji { "🎯" }
    share_text { "Join me in this awesome campaign!" }
  end
end
