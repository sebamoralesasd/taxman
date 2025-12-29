require "test_helper"

class PaymentTest < ActiveSupport::TestCase
  def setup
    @tax = Tax.create!(
      name: "Test Tax",
      category: "public_service",
      period: "monthly",
      default_amount: 100.00
    )
  end

  # Validation Tests

  test "should be valid with all required attributes" do
    payment = @tax.payments.build(
      due_date: Date.current,
      amount: 100.00,
      status: "pending"
    )
    assert payment.valid?
  end

  test "should require due_date" do
    payment = @tax.payments.build(amount: 100.00, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:due_date], "can't be blank"
  end

  test "should require unique due_date scoped to tax" do
    @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    payment = @tax.payments.build(due_date: Date.current, amount: 100.00, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:due_date], "has already been taken"
  end

  test "should allow same due_date for different taxes" do
    tax2 = Tax.create!(name: "Other Tax", category: "car", period: "monthly", default_amount: 50.00)
    @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    payment = tax2.payments.build(due_date: Date.current, amount: 50.00, status: "pending")
    assert payment.valid?
  end

  test "should require amount" do
    payment = @tax.payments.build(due_date: Date.current, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:amount], "can't be blank"
  end

  test "should require amount greater than zero" do
    payment = @tax.payments.build(due_date: Date.current, amount: 0, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:amount], "must be greater than 0"
  end

  test "should reject negative amount" do
    payment = @tax.payments.build(due_date: Date.current, amount: -10, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:amount], "must be greater than 0"
  end

  test "should require status" do
    payment = @tax.payments.build(due_date: Date.current, amount: 100.00, status: nil)
    assert_not payment.valid?
    assert_includes payment.errors[:status], "can't be blank"
  end

  test "should only allow valid statuses" do
    valid_statuses = %w[pending paid]
    valid_statuses.each_with_index do |status, index|
      attrs = { due_date: Date.current + index.days, amount: 100.00, status: status }
      attrs[:paid_at] = Time.current if status == "paid"
      payment = @tax.payments.build(attrs)
      assert payment.valid?, "#{status} should be a valid status"
    end
  end

  test "should reject invalid status" do
    payment = @tax.payments.build(due_date: Date.current, amount: 100.00, status: "cancelled")
    assert_not payment.valid?
    assert_includes payment.errors[:status], "is not included in the list"
  end

  test "should require paid_at when status is paid" do
    payment = @tax.payments.build(due_date: Date.current, amount: 100.00, status: "paid")
    assert_not payment.valid?
    assert_includes payment.errors[:paid_at], "must be present when status is paid"
  end

  test "should not require paid_at when status is pending" do
    payment = @tax.payments.build(due_date: Date.current, amount: 100.00, status: "pending")
    assert payment.valid?
  end

  test "should be valid with paid status and paid_at" do
    payment = @tax.payments.build(
      due_date: Date.current,
      amount: 100.00,
      status: "paid",
      paid_at: Time.current
    )
    assert payment.valid?
  end

  # Association Tests

  test "should belong to tax" do
    payment = @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    assert_equal @tax, payment.tax
  end

  test "should require tax association" do
    payment = Payment.new(due_date: Date.current, amount: 100.00, status: "pending")
    assert_not payment.valid?
    assert_includes payment.errors[:tax], "must exist"
  end

  # Business Logic Tests

  test "mark_as_paid! should update status to paid" do
    payment = @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    payment.mark_as_paid!
    assert_equal "paid", payment.status
  end

  test "mark_as_paid! should set paid_at timestamp" do
    payment = @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    assert_nil payment.paid_at

    payment.mark_as_paid!
    assert_not_nil payment.paid_at
    assert_instance_of ActiveSupport::TimeWithZone, payment.paid_at
  end

  test "overdue? should return true for pending payment with past due_date" do
    payment = @tax.payments.create!(due_date: 1.day.ago.to_date, amount: 100.00, status: "pending")
    assert payment.overdue?
  end

  test "overdue? should return false for pending payment with future due_date" do
    payment = @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "pending")
    assert_not payment.overdue?
  end

  test "overdue? should return false for pending payment with today's due_date" do
    payment = @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    assert_not payment.overdue?
  end

  test "overdue? should return false for paid payment even with past due_date" do
    payment = @tax.payments.create!(
      due_date: 1.day.ago.to_date,
      amount: 100.00,
      status: "paid",
      paid_at: Time.current
    )
    assert_not payment.overdue?
  end

  test "status_badge_class should return success for paid status" do
    payment = @tax.payments.build(
      due_date: Date.current,
      amount: 100.00,
      status: "paid",
      paid_at: Time.current
    )
    assert_equal "success", payment.status_badge_class
  end

  test "status_badge_class should return warning for pending with future due_date" do
    payment = @tax.payments.build(due_date: 1.day.from_now.to_date, amount: 100.00, status: "pending")
    assert_equal "warning", payment.status_badge_class
  end

  test "status_badge_class should return danger for overdue pending payment" do
    payment = @tax.payments.build(due_date: 1.day.ago.to_date, amount: 100.00, status: "pending")
    assert_equal "danger", payment.status_badge_class
  end

  # Scope Tests

  test "pending scope should return only pending payments" do
    pending = @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "paid", paid_at: Time.current)

    assert_includes Payment.pending, pending
    assert_equal 1, Payment.pending.count
  end

  test "paid scope should return only paid payments" do
    @tax.payments.create!(due_date: Date.current, amount: 100.00, status: "pending")
    paid = @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "paid", paid_at: Time.current)

    assert_includes Payment.paid, paid
    assert_equal 1, Payment.paid.count
  end

  test "overdue scope should return pending payments with past due_dates" do
    overdue = @tax.payments.create!(due_date: 1.day.ago.to_date, amount: 100.00, status: "pending")
    @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "pending")
    @tax.payments.create!(due_date: 2.days.ago.to_date, amount: 100.00, status: "paid", paid_at: Time.current)

    assert_includes Payment.overdue, overdue
    assert_equal 1, Payment.overdue.count
  end

  test "upcoming scope should return pending payments ordered by due_date" do
    payment3 = @tax.payments.create!(due_date: 3.days.from_now.to_date, amount: 100.00, status: "pending")
    payment1 = @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "pending")
    payment2 = @tax.payments.create!(due_date: 2.days.from_now.to_date, amount: 100.00, status: "pending")

    upcoming = Payment.upcoming
    assert_equal [ payment1, payment2, payment3 ], upcoming.to_a
  end

  test "by_due_date scope should order payments by due_date ascending" do
    payment3 = @tax.payments.create!(due_date: 3.days.from_now.to_date, amount: 100.00, status: "pending")
    payment1 = @tax.payments.create!(due_date: 1.day.from_now.to_date, amount: 100.00, status: "pending")
    payment2 = @tax.payments.create!(due_date: 2.days.from_now.to_date, amount: 100.00, status: "pending")

    by_due = Payment.by_due_date
    assert_equal [ payment1, payment2, payment3 ], by_due.to_a
  end
end
