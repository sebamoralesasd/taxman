class Tax < ApplicationRecord
  # Associations
  has_many :payments, dependent: :destroy

  # Nested attributes for first payment creation
  accepts_nested_attributes_for :payments, reject_if: :all_blank

  # Validations
  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :category, presence: true, inclusion: { in: %w[public_service car other] }
  validates :period, presence: true, inclusion: { in: %w[monthly bimonthly annual unique] }
  validates :default_amount, presence: true, numericality: { greater_than: 0 }
  validates :reminder_days_before, numericality: { greater_than_or_equal_to: 0 }

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :by_category, ->(category) { where(category: category) }
  scope :by_period, ->(period) { where(period: period) }

  # Instance Methods

  # Calculate next payment due date based on period and latest payment
  def next_due_date
    latest_payment = payments.order(due_date: :desc).first
    return nil unless latest_payment

    case period
    when "monthly"
      latest_payment.due_date.advance(months: 1)
    when "bimonthly"
      latest_payment.due_date.advance(months: 2)
    when "annual"
      latest_payment.due_date.advance(years: 1)
    when "unique"
      nil # No next payment for unique taxes
    end
  end

  # Get overdue payments
  def overdue_payments
    payments.overdue
  end

  # Get upcoming payments
  def upcoming_payments
    payments.upcoming
  end

  # Check if this tax can generate next payment
  def can_generate_next_payment?
    period != "unique" && payments.any?
  end

  # Category display name
  def category_display
    I18n.t("enums.tax.category.#{category}")
  end

  # Period display name
  def period_display
    I18n.t("enums.tax.period.#{period}")
  end
end
