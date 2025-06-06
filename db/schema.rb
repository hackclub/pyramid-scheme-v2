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

ActiveRecord::Schema[8.0].define(version: 2025_06_06_043212) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "posters", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.text "location_description"
    t.string "status", default: "pending"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_posters_on_user_id"
  end

  create_table "prizes", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "cost", null: false
    t.string "emoji", null: false
    t.text "country_restrictions"
    t.boolean "active", default: true, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_prizes_on_active"
    t.index ["cost"], name: "index_prizes_on_cost"
    t.index ["position"], name: "index_prizes_on_position"
  end

  create_table "ticket_transactions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.decimal "amount"
    t.text "description"
    t.string "status"
    t.string "transaction_type"
    t.bigint "approved_by_id"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approved_by_id"], name: "index_ticket_transactions_on_approved_by_id"
    t.index ["user_id"], name: "index_ticket_transactions_on_user_id"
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

  create_table "visits", id: { type: :string, limit: 12 }, force: :cascade do |t|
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
    t.string "source", default: "link", null: false
    t.text "referring_url"
    t.index ["country_code"], name: "index_visits_on_country_code"
    t.index ["created_at"], name: "index_visits_on_created_at"
    t.index ["geocoded_at"], name: "index_visits_on_geocoded_at"
    t.index ["id"], name: "index_visits_on_id", unique: true
    t.index ["ip_address", "user_agent"], name: "index_visits_on_ip_address_and_user_agent"
    t.index ["referral_code"], name: "index_visits_on_referral_code"
    t.index ["source"], name: "index_visits_on_source"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "posters", "users"
  add_foreign_key "ticket_transactions", "users"
  add_foreign_key "ticket_transactions", "users", column: "approved_by_id"
end
