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

ActiveRecord::Schema[8.1].define(version: 2027_01_01_120000) do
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

  create_table "addresses", force: :cascade do |t|
    t.string "building_number", limit: 250
    t.string "city", limit: 250
    t.string "country_code", limit: 5
    t.datetime "created_at", null: false
    t.float "latitude"
    t.float "longitude"
    t.string "name", limit: 250, null: false
    t.string "postal_code", limit: 100
    t.string "state_code", limit: 50
    t.string "street_name", limit: 250
    t.datetime "updated_at", null: false
  end

  create_table "events", force: :cascade do |t|
    t.integer "address_id"
    t.integer "category"
    t.datetime "created_at", null: false
    t.bigint "creator_id", null: false
    t.text "description", limit: 100000
    t.datetime "ends_at", null: false
    t.integer "group_id", null: false
    t.bigint "manager_id"
    t.string "name", limit: 250, null: false
    t.datetime "starts_at", null: false
    t.integer "status", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_events_on_group_id"
  end

  create_table "feedbacks", force: :cascade do |t|
    t.integer "user_id", null: false
    t.text "description", limit: 20000, null: false
    t.json "context", default: {}, null: false
    t.integer "issue_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_feedbacks_on_user_id"
  end

  create_table "groups", force: :cascade do |t|
    t.integer "address_id"
    t.datetime "created_at", null: false
    t.text "description", limit: 100000
    t.integer "group_type", null: false
    t.string "name", limit: 250, null: false
    t.datetime "updated_at", null: false
  end

  create_table "join_links", force: :cascade do |t|
    t.integer "group_id", null: false
    t.string "token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_join_links_on_group_id", unique: true
    t.index ["token"], name: "index_join_links_on_token", unique: true
  end

  create_table "member_status_changes", force: :cascade do |t|
    t.integer "member_id", null: false
    t.integer "status", null: false
    t.date "starts_on", null: false
    t.integer "updater_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id", "starts_on"], name: "index_member_status_changes_on_member_id_and_starts_on", unique: true
    t.index ["updater_id"], name: "index_member_status_changes_on_updater_id"
  end

  create_table "members", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "group_id", null: false
    t.integer "status", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.binary "sort_key"
    t.string "sort_key_icu_version"
    t.index ["group_id"], name: "index_members_on_group_id"
    t.index ["sort_key", "id"], name: "index_members_on_sort_key_and_id"
    t.index ["user_id", "group_id"], name: "index_members_on_user_id_and_group_id", unique: true
    t.index ["user_id"], name: "index_members_on_user_id"
  end

  create_table "registrations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "event_id", null: false
    t.integer "member_id", null: false
    t.integer "answer", null: false
    t.datetime "updated_at", null: false
    t.datetime "answer_requested_at"
    t.index ["event_id"], name: "index_registrations_on_event_id"
    t.index ["member_id", "event_id"], name: "index_registrations_on_member_id_and_event_id", unique: true
    t.index ["member_id"], name: "index_registrations_on_member_id"
  end

  create_table "roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "member_id", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id", "name"], name: "index_roles_on_member_id_and_name", unique: true
    t.index ["member_id"], name: "index_roles_on_member_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.integer "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "sign_in_tokens", force: :cascade do |t|
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "token_digest", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["token_digest"], name: "index_sign_in_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_sign_in_tokens_on_user_id"
  end

  create_table "sign_ups", force: :cascade do |t|
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.string "email", limit: 250, null: false
    t.datetime "expires_at", null: false
    t.string "group_name", limit: 250, null: false
    t.string "token_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_sign_ups_on_token_digest", unique: true
  end

  create_table "user_profiles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "first_name", limit: 250
    t.string "last_name", limit: 250
    t.string "mobile_phone", limit: 50
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["mobile_phone"], name: "index_user_profiles_on_mobile_phone", unique: true
    t.index ["user_id"], name: "index_user_profiles_on_user_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", limit: 250, null: false
    t.datetime "updated_at", null: false
    t.datetime "first_signed_in_at"
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "events", "addresses", on_update: :cascade, on_delete: :restrict
  add_foreign_key "events", "groups", on_update: :cascade, on_delete: :cascade
  add_foreign_key "feedbacks", "users", on_update: :cascade, on_delete: :cascade
  add_foreign_key "groups", "addresses", on_update: :cascade, on_delete: :restrict
  add_foreign_key "join_links", "groups", on_update: :cascade, on_delete: :cascade
  add_foreign_key "member_status_changes", "members", column: "updater_id", on_update: :cascade, on_delete: :nullify
  add_foreign_key "member_status_changes", "members", on_update: :cascade, on_delete: :cascade
  add_foreign_key "members", "groups", on_update: :cascade, on_delete: :cascade
  add_foreign_key "members", "users", on_update: :cascade, on_delete: :cascade
  add_foreign_key "registrations", "events", on_update: :cascade, on_delete: :cascade
  add_foreign_key "registrations", "members", on_update: :cascade, on_delete: :cascade
  add_foreign_key "roles", "members", on_update: :cascade, on_delete: :cascade
  add_foreign_key "sessions", "users"
  add_foreign_key "sign_in_tokens", "users", on_update: :cascade, on_delete: :cascade
  add_foreign_key "user_profiles", "users", on_update: :cascade, on_delete: :cascade
end
