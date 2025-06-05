# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2025_06_05_191758) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "scans", id: { type: :string, limit: 12 }, force: :cascade do |t|
    t.string "referral_code", null: false
    t.inet "ip_address", null: false
    t.text "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.string "city"
    t.string "region"
    t.string "country_name"
    t.string "country_code", limit: 2
    t.string "postal_code"
    t.string "timezone"
    t.string "org"
    t.datetime "geocoded_at"
    t.index ["country_code"], name: "index_scans_on_country_code"
    t.index ["created_at"], name: "index_scans_on_created_at"
    t.index ["geocoded_at"], name: "index_scans_on_geocoded_at"
    t.index ["id"], name: "index_scans_on_id", unique: true
    t.index ["ip_address", "user_agent"], name: "index_scans_on_ip_address_and_user_agent"
    t.index ["referral_code"], name: "index_scans_on_referral_code"
  end

  create_table "users", force: :cascade do |t|
    t.integer "github_id", null: false
    t.string "username", null: false
    t.string "name"
    t.string "email"
    t.string "github_access_token"
    t.json "github_profile"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "birthday"
    t.string "referral_code", null: false
    t.boolean "admin", default: false, null: false
    t.index ["github_id"], name: "index_users_on_github_id", unique: true
    t.index ["referral_code"], name: "index_users_on_referral_code", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end
end
