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

ActiveRecord::Schema[8.1].define(version: 2025_12_28_195438) do
  create_table "payments", force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "confirmation_number"
    t.datetime "created_at", null: false
    t.date "due_date", null: false
    t.text "notes"
    t.datetime "paid_at"
    t.string "status", default: "pending", null: false
    t.integer "tax_id", null: false
    t.datetime "updated_at", null: false
    t.index ["due_date"], name: "index_payments_on_due_date"
    t.index ["status", "due_date"], name: "index_payments_on_status_and_due_date"
    t.index ["status"], name: "index_payments_on_status"
    t.index ["tax_id", "due_date"], name: "index_payments_on_tax_id_and_due_date", unique: true
    t.index ["tax_id"], name: "index_payments_on_tax_id"
  end

  create_table "taxes", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.decimal "default_amount", precision: 10, scale: 2, null: false
    t.text "description"
    t.string "location"
    t.string "name", null: false
    t.string "period", null: false
    t.integer "reminder_days_before", default: 7, null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_taxes_on_active"
    t.index ["category", "active"], name: "index_taxes_on_category_and_active"
    t.index ["name"], name: "index_taxes_on_name", unique: true
  end

  add_foreign_key "payments", "taxes"
end
