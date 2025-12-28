class Payment < ApplicationRecord
  # Associations
  belongs_to :tax

  # Validations
  validates :tax_id, presence: true
  validates :due_date, presence: true, uniqueness: { scope: :tax_id }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :status, presence: true, inclusion: { in: %w[pending paid] }
  validate :paid_at_required_when_paid

  # Scopes
  scope :pending, -> { where(status: "pending") }
  scope :paid, -> { where(status: "paid") }
  scope :overdue, -> { where(status: "pending").where("due_date < ?", Date.current) }
  scope :upcoming, -> { where(status: "pending").order(due_date: :asc) }
  scope :by_due_date, -> { order(due_date: :asc) }
  scope :recent, -> { order(created_at: :desc) }

  # Instance Methods

  # Mark payment as paid
  def mark_as_paid!
    update!(status: "paid", paid_at: Time.current)
  end

  # Check if payment is overdue
  def overdue?
    status == "pending" && due_date < Date.current
  end

  # Generate Google Calendar URL
  def google_calendar_url
    require "cgi"

    # Convert date to datetime at 9:00 AM local time (GMT-3)
    start_time = due_date.to_time.change(hour: 9, min: 0)
    end_time = start_time + 1.hour

    # Format datetime for Google Calendar
    format_datetime = ->(time) {
      time.strftime("%Y%m%dT%H%M%S")
    }

    dates = "#{format_datetime.call(start_time)}/#{format_datetime.call(end_time)}"

    # Build description
    description_parts = [ "Amount: $#{amount}" ]
    description_parts << "Category: #{tax.category_display}"
    description_parts << notes if notes.present?
    description = description_parts.join("\n")

    # Build URL
    "https://www.google.com/calendar/render?action=TEMPLATE" +
      "&text=#{CGI.escape("#{tax.name} Payment Due")}" +
      "&dates=#{dates}" +
      "&details=#{CGI.escape(description)}" +
      "&location=#{CGI.escape(tax.location || "")}"
  end

  # Status badge color (for views)
  def status_badge_class
    case status
    when "paid"
      "success"
    when "pending"
      overdue? ? "danger" : "warning"
    end
  end

  private

  # Custom validation: paid_at must be present when status is paid
  def paid_at_required_when_paid
    if status == "paid" && paid_at.blank?
      errors.add(:paid_at, "must be present when status is paid")
    end
  end
end
