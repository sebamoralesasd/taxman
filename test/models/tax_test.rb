require "test_helper"

class TaxTest < ActiveSupport::TestCase
  # Validation Tests

  test "should be valid with all required attributes" do
    tax = Tax.new(
      name: "Test Tax",
      category: "public_service",
      period: "monthly",
      default_amount: 100.00
    )
    assert tax.valid?
  end

  test "should require name" do
    tax = Tax.new(category: "car", period: "monthly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:name], "can't be blank"
  end

  test "should require unique name" do
    Tax.create!(name: "Unique Tax", category: "car", period: "monthly", default_amount: 100.00)
    tax = Tax.new(name: "Unique Tax", category: "car", period: "monthly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:name], "has already been taken"
  end

  test "should validate name uniqueness case-insensitively" do
    Tax.create!(name: "Case Test", category: "car", period: "monthly", default_amount: 100.00)
    tax = Tax.new(name: "case test", category: "car", period: "monthly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:name], "has already been taken"
  end

  test "should require category" do
    tax = Tax.new(name: "Test", period: "monthly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:category], "can't be blank"
  end

  test "should only allow valid categories" do
    valid_categories = %w[public_service car other]
    valid_categories.each do |category|
      tax = Tax.new(name: "Test #{category}", category: category, period: "monthly", default_amount: 100.00)
      assert tax.valid?, "#{category} should be a valid category"
    end
  end

  test "should reject invalid category" do
    tax = Tax.new(name: "Test", category: "invalid_category", period: "monthly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:category], "is not included in the list"
  end

  test "should require period" do
    tax = Tax.new(name: "Test", category: "car", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:period], "can't be blank"
  end

  test "should only allow valid periods" do
    valid_periods = %w[monthly bimonthly annual unique]
    valid_periods.each do |period|
      tax = Tax.new(name: "Test #{period}", category: "car", period: period, default_amount: 100.00)
      assert tax.valid?, "#{period} should be a valid period"
    end
  end

  test "should reject invalid period" do
    tax = Tax.new(name: "Test", category: "car", period: "weekly", default_amount: 100.00)
    assert_not tax.valid?
    assert_includes tax.errors[:period], "is not included in the list"
  end

  test "should require default_amount" do
    tax = Tax.new(name: "Test", category: "car", period: "monthly")
    assert_not tax.valid?
    assert_includes tax.errors[:default_amount], "can't be blank"
  end

  test "should require default_amount greater than zero" do
    tax = Tax.new(name: "Test", category: "car", period: "monthly", default_amount: 0)
    assert_not tax.valid?
    assert_includes tax.errors[:default_amount], "must be greater than 0"
  end

  test "should reject negative default_amount" do
    tax = Tax.new(name: "Test", category: "car", period: "monthly", default_amount: -10)
    assert_not tax.valid?
    assert_includes tax.errors[:default_amount], "must be greater than 0"
  end

  # Association Tests

  test "should have many payments" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    payment1 = tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    payment2 = tax.payments.create!(due_date: 1.month.from_now.to_date, amount: 100.00, status: "pending")

    assert_equal 2, tax.payments.count
    assert_includes tax.payments, payment1
    assert_includes tax.payments, payment2
  end

  test "should destroy associated payments when tax is destroyed" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    tax.payments.create!(due_date: 1.month.from_now.to_date, amount: 100.00, status: "pending")

    assert_difference "Payment.count", -2 do
      tax.destroy
    end
  end

  # Business Logic Tests

  test "next_due_date should return nil when no payments exist" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    assert_nil tax.next_due_date
  end

  test "next_due_date should calculate correctly for monthly period" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    tax.payments.create!(due_date: Date.new(2025, 1, 15), amount: 100.00, status: "paid", paid_at: Time.current)

    assert_equal Date.new(2025, 2, 15), tax.next_due_date
  end

  test "next_due_date should calculate correctly for bimonthly period" do
    tax = Tax.create!(name: "Test", category: "car", period: "bimonthly", default_amount: 100.00)
    tax.payments.create!(due_date: Date.new(2025, 1, 15), amount: 100.00, status: "paid", paid_at: Time.current)

    assert_equal Date.new(2025, 3, 15), tax.next_due_date
  end

  test "next_due_date should calculate correctly for annual period" do
    tax = Tax.create!(name: "Test", category: "car", period: "annual", default_amount: 100.00)
    tax.payments.create!(due_date: Date.new(2025, 1, 15), amount: 100.00, status: "paid", paid_at: Time.current)

    assert_equal Date.new(2026, 1, 15), tax.next_due_date
  end

  test "next_due_date should return nil for unique period" do
    tax = Tax.create!(name: "Test", category: "car", period: "unique", default_amount: 100.00)
    tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")

    assert_nil tax.next_due_date
  end

  test "next_due_date should use the latest payment" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    tax.payments.create!(due_date: Date.new(2025, 1, 15), amount: 100.00, status: "paid", paid_at: Time.current)
    tax.payments.create!(due_date: Date.new(2025, 2, 15), amount: 100.00, status: "paid", paid_at: Time.current)

    assert_equal Date.new(2025, 3, 15), tax.next_due_date
  end

  test "can_generate_next_payment? should return false for unique period" do
    tax = Tax.create!(name: "Test", category: "car", period: "unique", default_amount: 100.00)
    tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")

    assert_not tax.can_generate_next_payment?
  end

  test "can_generate_next_payment? should return false when no payments exist" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    assert_not tax.can_generate_next_payment?
  end

  test "can_generate_next_payment? should return true for recurring period with payments" do
    tax = Tax.create!(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")

    assert tax.can_generate_next_payment?
  end

  # Helper Methods Tests

  test "category_display should convert category to readable format" do
    tax = Tax.new(name: "Test", category: "public_service", period: "monthly", default_amount: 100.00)
    assert_equal I18n.t("enums.tax.category.public_service"), tax.category_display
  end

  test "period_display should convert period to readable format" do
    tax = Tax.new(name: "Test", category: "car", period: "monthly", default_amount: 100.00)
    assert_equal I18n.t("enums.tax.period.monthly"), tax.period_display
  end

  # Scope Tests

  test "active scope should return only active taxes" do
    active_tax = Tax.create!(name: "Active", category: "car", period: "monthly", default_amount: 100.00, active: true)
    Tax.create!(name: "Inactive", category: "car", period: "monthly", default_amount: 100.00, active: false)

    assert_includes Tax.active, active_tax
    assert_equal 1, Tax.active.count
  end

  test "inactive scope should return only inactive taxes" do
    Tax.create!(name: "Active", category: "car", period: "monthly", default_amount: 100.00, active: true)
    inactive_tax = Tax.create!(name: "Inactive", category: "car", period: "monthly", default_amount: 100.00, active: false)

    assert_includes Tax.inactive, inactive_tax
    assert_equal 1, Tax.inactive.count
  end
end
