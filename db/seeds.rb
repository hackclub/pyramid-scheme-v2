# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Seed prizes from existing hardcoded data
prize_data = [
  {
    name: "Stickers & Swag",
    cost: 5,
    emoji: "🎁",
    position: 1,
    description: "A collection of Hack Club stickers and swag to show your coding pride!",
    country_restrictions: "Available globally - recipient responsible for customs charges"
  },
  {
    name: "Raspberry Pi",
    cost: 25,
    emoji: "🥧",
    position: 2,
    description: "Raspberry Pi 4 single-board computer perfect for hardware projects and learning programming.",
    country_restrictions: "Available globally - recipient responsible for customs charges"
  },
  {
    name: "iPad",
    cost: 100,
    emoji: "📱",
    position: 3,
    description: "iPad for creative projects, app development, and digital art.",
    country_restrictions: "Available globally - recipient responsible for customs charges"
  },
  {
    name: "Framework Laptop",
    cost: 150,
    emoji: "💻",
    position: 4,
    description: "Framework Laptop - the modular, repairable laptop perfect for developers.",
    country_restrictions: "**Framework Laptop countries only** - see [shipping details](https://frame.work/shipping)"
  }
]

prize_data.each do |prize_attrs|
  Prize.find_or_create_by!(name: prize_attrs[:name]) do |prize|
    prize.assign_attributes(prize_attrs)
  end
end

puts "Seeded #{Prize.count} prizes"

# Seed campaigns
campaign_data = [
  {
    name: "Annual Event",
    slug: "annual-event",
    redirect_url: "https://hackclub.com/events/annual",
    active: true,
    start_date: Date.current - 1.month,
    end_date: Date.current + 2.months
  },
  {
    name: "Athena Award", 
    slug: "athena",
    redirect_url: "https://athena.hackclub.com/signup",
    active: false,  # Coming soon
    start_date: Date.new(2025, 7, 1),
    end_date: Date.new(2025, 12, 31)
  }
]

campaign_data.each do |campaign_attrs|
  Campaign.find_or_create_by!(slug: campaign_attrs[:slug]) do |campaign|
    campaign.assign_attributes(campaign_attrs)
  end
end

puts "Seeded #{Campaign.count} campaigns"
