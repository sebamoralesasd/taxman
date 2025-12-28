# Tax Tracker Implementation Plan

## Project Overview

A family tax management website to track pending taxes with different periods and categories, including Google Calendar integration for payment reminders.

## Finalized Data Model Plan

### 1. Tax Model

**Purpose**: Represents the tax definition/type

**Attributes:**
- `name` (string, required, indexed)
- `description` (text, optional)
- `category` (string/enum, required) - Values: `public_service`, `car`, `other`
- `period` (string/enum, required) - Values: `monthly`, `bimonthly`, `annual`, `unique`
- `default_amount` (decimal, required, precision: 10, scale: 2)
- `location` (string, optional)
- `reminder_days_before` (integer, default: 7)
- `active` (boolean, default: true, indexed)
- `created_at`, `updated_at`

**Associations:**
- `has_many :payments, dependent: :destroy`

**Validations:**
- `name` presence, uniqueness (case-insensitive)
- `category` inclusion in allowed values
- `period` inclusion in allowed values
- `default_amount` numericality (greater than 0)
- `reminder_days_before` numericality (greater than or equal to 0)

**Methods:**
- `next_due_date` - Calculate next payment due date based on period
- `overdue_payments` - Get payments that are pending and past due
- `upcoming_payments` - Get pending payments ordered by due date

---

### 2. Payment Model

**Purpose**: Represents an individual payment instance

**Attributes:**
- `tax_id` (foreign key, required, indexed)
- `due_date` (date, required, indexed)
- `amount` (decimal, required, precision: 10, scale: 2)
- `status` (string/enum, required, default: `pending`) - Values: `pending`, `paid`
- `paid_at` (datetime, optional)
- `notes` (text, optional)
- `confirmation_number` (string, optional)
- `created_at`, `updated_at`

**Associations:**
- `belongs_to :tax`

**Validations:**
- `tax_id` presence
- `due_date` presence, uniqueness scoped to `tax_id`
- `amount` numericality (greater than 0)
- `status` inclusion in allowed values
- `paid_at` presence if status is `paid` (custom validation)

**Scopes:**
- `pending` - where status is pending
- `paid` - where status is paid
- `overdue` - where status is pending and due_date < today
- `upcoming` - where status is pending, ordered by due_date
- `by_due_date` - ordered by due_date

**Methods:**
- `mark_as_paid!` - Set status to paid, set paid_at to current time
- `overdue?` - Check if payment is overdue
- `google_calendar_url` - Generate Google Calendar URL for this payment

---

## Design Decisions (Finalized)

### Payment Amount
- New payments auto-populate with `default_amount` from Tax
- Amount can be overridden per payment instance
- No automatic validation warnings for amount differences (trust manual review)

### Payment Generation
- "Generate Next Payment" button available for recurring taxes
- **First payment auto-created** when creating a new tax via nested form (Option A - single-step)
- Tax form includes nested payment fields (due_date, amount pre-filled with default_amount)

### Unique Period Taxes
- Only one payment per unique period tax
- One payment per due date per tax (strict uniqueness constraint)

### Status Tracking
- Current status only (`pending` or `paid`)
- No status history tracking
- Implemented as **string columns with validation** (not integer enums)

### Tax Deletion
- Allow hard delete with confirmation warning if paid payments exist (Option C)
- JavaScript confirmation dialog checks `tax.payments.paid.any?`
- Preserves user control while warning about data loss

### Google Calendar Integration
- Based on existing `cal.rb` implementation
- Generates Google Calendar URL on-demand (not stored)
- **Timed events at 9:00 AM GMT-3** (Buenos Aires timezone)
- Event duration: 1 hour (9:00 AM - 10:00 AM)
- Event details pulled from Tax and Payment attributes

### Date Handling
- Use Rails `.advance()` method for calculating next due dates
- Handles month-end edge cases properly (e.g., Jan 31 → Feb 28/29)
- Accepts default behavior for month boundaries

### Timezone Configuration
- Application timezone: `Buenos Aires` (GMT-3)
- All calendar events use local timezone
- No authentication required (local network deployment only)

---

## Implementation Plan

### Phase 0: Configuration
1. Set timezone in `config/application.rb`:
   ```ruby
   config.time_zone = 'Buenos Aires'  # GMT-3
   config.active_record.default_timezone = :local
   ```

### Phase 1: Database Setup
1. Generate Tax model with migration
2. Generate Payment model with migration
3. Add indexes for performance:
   - `tax.name` (unique)
   - `tax.active`
   - `payment.tax_id`
   - `payment.due_date`
   - `payment.status`
   - Composite index on `payment(tax_id, due_date)` for uniqueness
4. Run migrations

### Phase 2: Models & Business Logic
1. Set up associations (`has_many`, `belongs_to`)
2. Add validations using **string columns with inclusion validation**:
   ```ruby
   # Tax model
   validates :category, inclusion: { in: %w[public_service car other] }
   validates :period, inclusion: { in: %w[monthly bimonthly annual unique] }
   
   # Payment model
   validates :status, inclusion: { in: %w[pending paid] }
   ```
3. Add scopes to Payment model
4. Add helper methods:
   - Tax: `next_due_date` (using `.advance()`), `overdue_payments`, `upcoming_payments`
   - Payment: `mark_as_paid!`, `overdue?`, `google_calendar_url`
5. Add nested attributes to Tax model for first payment creation:
   ```ruby
   accepts_nested_attributes_for :payments
   ```

### Phase 3: Controllers
1. **TaxesController**: Full CRUD
   - `index` - List all taxes
   - `show` - Display tax with payments
   - `new`, `create` - Create new tax with nested first payment
   - `edit`, `update` - Modify tax
   - `destroy` - Delete tax with confirmation warning if paid payments exist
     ```ruby
     def destroy
       if @tax.payments.paid.any?
         # Render confirmation or use Turbo/Stimulus for JS confirmation
       end
       @tax.destroy
       redirect_to taxes_path
     end
     ```

2. **PaymentsController**: Nested under taxes
   - `new`, `create` - Create new payment for a tax
   - `edit`, `update` - Modify payment details
   - `destroy` - Delete payment
   - Custom actions:
     - `mark_paid` (PATCH) - Quick action to mark as paid
     - `generate_next` (POST) - Generate next payment based on tax period
     - `calendar_event` (GET) - Redirect to Google Calendar URL

### Phase 4: Views
1. **Taxes Index** (`taxes#index`)
   - List all taxes grouped/filterable by category
   - Show active/inactive status
   - Quick stats (total payments, upcoming, overdue)
   - Links: "New Tax", edit, delete

2. **Tax Show** (`taxes#show`)
   - Tax details card
   - Table of all payments with status badges
   - "Generate Next Payment" button (disabled for unique period)
   - Links: "Edit Tax", "New Payment", back to index

3. **Tax Form** (`taxes#new`, `taxes#edit`)
   - All tax attributes
   - Category select (public_service, car, other)
   - Period select (monthly, bimonthly, annual, unique)
   - Default amount input
   - Optional: location, reminder days, active checkbox
   - **Nested First Payment Section** (only on new, using `fields_for`):
     - Checkbox: "Create first payment" (checked by default)
     - Due date field
     - Amount field (auto-populated with default_amount via JavaScript)
     - Single form submission creates both tax and payment

4. **Payment Form** (`payments#new`, `payments#edit`)
   - Due date picker
   - Amount (pre-filled with `tax.default_amount`)
   - Status select (pending/paid)
   - Conditional paid_at datetime field (shown when status is paid)
   - Notes textarea
   - Optional: confirmation number

5. **Payment Row/Card Actions**
   - Status badge (pending/paid)
   - "Mark as Paid" button (if pending)
   - "Add to Google Calendar" link
   - Edit/Delete links

### Phase 5: Google Calendar Integration
1. Create helper method in Payment model for URL generation
2. Adapt logic from `cal.rb` with GMT-3 timezone:
   ```ruby
   def google_calendar_url
     # Convert date to datetime at 9:00 AM local time (GMT-3)
     start_time = due_date.to_time.change(hour: 9, min: 0)
     end_time = start_time + 1.hour
     
     format_datetime = ->(time) {
       time.strftime('%Y%m%dT%H%M%S')
     }
     
     dates = "#{format_datetime.call(start_time)}/#{format_datetime.call(end_time)}"
     
     "https://www.google.com/calendar/render?action=TEMPLATE" +
       "&text=#{CGI.escape("#{tax.name} Payment Due")}" +
       "&dates=#{dates}" +
       "&details=#{CGI.escape("Amount: $#{amount}\nCategory: #{tax.category}\n#{notes}")}" +
       "&location=#{CGI.escape(tax.location || '')}"
   end
   ```
3. Add "Add to Google Calendar" buttons/links in views
4. Calendar action redirects to generated Google Calendar URL

### Phase 6: Routing
```ruby
Rails.application.routes.draw do
  resources :taxes do
    resources :payments do
      member do
        patch :mark_paid
        get :calendar_event
      end
      collection do
        post :generate_next
      end
    end
  end
  
  # Set root route
  root "taxes#index"
end
```

### Phase 7: Seeds & Testing
1. Create seed data for development/testing:
   - Sample taxes (one of each category and period)
   - Sample payments (pending, paid, overdue)
2. Write model tests:
   - Validations
   - Associations
   - Scopes
   - Instance methods
3. Write controller tests:
   - CRUD operations
   - Custom actions
4. System tests for critical flows:
   - Creating a tax
   - Creating a payment
   - Marking payment as paid
   - Generating next payment
   - Calendar integration

---

## Period Logic for "Generate Next Payment"

When "Generate Next Payment" is clicked:
- **Monthly**: Add 1 month to the latest payment's `due_date` using `.advance(months: 1)`
- **Bimonthly**: Add 2 months to the latest payment's `due_date` using `.advance(months: 2)`
- **Annual**: Add 1 year to the latest payment's `due_date` using `.advance(years: 1)`
- **Unique**: Button disabled or hidden (only one payment allowed)

**Date Calculation with `.advance()`**:
```ruby
def next_due_date
  latest_payment = payments.order(due_date: :desc).first
  return nil unless latest_payment
  
  case period
  when 'monthly'
    latest_payment.due_date.advance(months: 1)
  when 'bimonthly'
    latest_payment.due_date.advance(months: 2)
  when 'annual'
    latest_payment.due_date.advance(years: 1)
  when 'unique'
    nil
  end
end
```

**Edge Case Handling**:
- Jan 31 + 1 month = Feb 28 (or 29 in leap year)
- Rails `.advance()` handles this automatically

The new payment will:
- Use `tax.default_amount` as the amount
- Status: `pending`
- All other fields blank (notes, confirmation_number, paid_at)

---

## Example Data Structure

```ruby
# Tax Definition: Monthly electricity
electricity = Tax.create!(
  name: "Electricity Bill",
  description: "Monthly household electricity",
  category: "public_service",
  period: "monthly",
  default_amount: 150.00,
  location: "Online - Electric Company Portal",
  active: true
)

# Payments for electricity
electricity.payments.create!(due_date: Date.new(2024, 12, 15), amount: 145.00, status: "paid", paid_at: Time.parse("2024-12-14 10:30"))
electricity.payments.create!(due_date: Date.new(2025, 1, 15), amount: 150.00, status: "pending")

# Tax Definition: Annual car registration
car_tax = Tax.create!(
  name: "Car Registration",
  description: "Annual vehicle registration renewal",
  category: "car",
  period: "annual",
  default_amount: 350.00,
  location: "DMV Office",
  active: true
)

car_tax.payments.create!(due_date: Date.new(2025, 6, 30), amount: 350.00, status: "pending")

# Tax Definition: One-time property tax
property_tax = Tax.create!(
  name: "Property Tax Q1 2025",
  description: "First quarter property tax payment",
  category: "other",
  period: "unique",
  default_amount: 1200.00,
  location: "City Tax Office",
  active: true
)

property_tax.payments.create!(due_date: Date.new(2025, 3, 31), amount: 1200.00, status: "pending")
```

---

## Finalized Decisions Summary

All design decisions have been confirmed and documented above. Key decisions:

1. ✅ **Payment Uniqueness**: One payment per due date per tax (strict constraint)
2. ✅ **Date Handling**: Month-end dates use Rails `.advance()` method
3. ✅ **Calendar Events**: Timed at 9:00 AM GMT-3 (Buenos Aires timezone)
4. ✅ **First Payment**: Auto-created via nested form (Option A - single-step)
5. ✅ **Tax Deletion**: Allow with confirmation warning if paid payments exist (Option C)
6. ✅ **Amount Validation**: No automatic warnings - trust manual review
7. ✅ **Enums**: String columns with inclusion validation (not integer enums)
8. ✅ **Authentication**: None - local network deployment only
9. ✅ **Bulk Operations**: Deferred to v2

## Open Questions (To Be Decided Later)

### 1. Root Route
- Taxes index? (simple)
- Dashboard with all upcoming/overdue payments? (feature-rich)

### 2. Navigation
- Basic: "All Taxes", "Add New Tax"
- Advanced: Quick filters by category, dashboard link

### 3. Styling
- Plain Rails default
- CSS framework (Tailwind, Bootstrap)
- Custom minimal CSS

### 4. Dashboard Features (v2)
- All upcoming payments across all taxes
- Overdue payments highlighted
- Summary by category
- Monthly total of pending payments
- Recent payment history

### 5. Filtering/Sorting (v2)
- By status (pending/paid)
- By date range
- By category (via tax)
- Overdue only

### 6. Additional Features (v2)
- Email/notification reminders for upcoming payments
- Reports/analytics (total paid per category, per year)
- Attachment support for receipts/invoices
- Export to CSV/PDF
- Bulk payment generation

---

## Next Steps

1. Finalize open questions
2. Begin Phase 1: Database setup
3. Implement models with validations and methods
4. Build controllers with CRUD operations
5. Create views with Hotwire/Turbo integration
6. Test thoroughly
7. Deploy
