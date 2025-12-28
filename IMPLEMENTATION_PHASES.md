# Tax Tracker - Implementation Phases

This document breaks down the implementation into actionable phases with specific tasks and code examples.

---

## Phase 0: Configuration

### Tasks
1. Set application timezone to Buenos Aires (GMT-3)
2. Configure Active Record to use local timezone

### Implementation

**File**: `config/application.rb`

```ruby
module Orga
  class Application < Rails::Application
    # ... existing configuration ...
    
    # Set timezone to Buenos Aires (GMT-3)
    config.time_zone = 'Buenos Aires'
    config.active_record.default_timezone = :local
  end
end
```

### Verification
```bash
bin/rails console
Time.zone.name  # Should return "Buenos Aires"
Time.zone.now   # Should show current time in GMT-3
```

---

## Phase 1: Database Setup

### Tasks
1. Generate Tax model with migration
2. Generate Payment model with migration
3. Add appropriate indexes for performance
4. Run migrations

### Implementation

#### 1.1 Generate Tax Model
```bash
bin/rails generate model Tax \
  name:string \
  description:text \
  category:string \
  period:string \
  default_amount:decimal \
  location:string \
  reminder_days_before:integer \
  active:boolean
```

#### 1.2 Edit Tax Migration
**File**: `db/migrate/XXXXXX_create_taxes.rb`

```ruby
class CreateTaxes < ActiveRecord::Migration[8.1]
  def change
    create_table :taxes do |t|
      t.string :name, null: false
      t.text :description
      t.string :category, null: false
      t.string :period, null: false
      t.decimal :default_amount, precision: 10, scale: 2, null: false
      t.string :location
      t.integer :reminder_days_before, default: 7, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end

    add_index :taxes, :name, unique: true
    add_index :taxes, :active
    add_index :taxes, [:category, :active]
  end
end
```

#### 1.3 Generate Payment Model
```bash
bin/rails generate model Payment \
  tax:references \
  due_date:date \
  amount:decimal \
  status:string \
  paid_at:datetime \
  notes:text \
  confirmation_number:string
```

#### 1.4 Edit Payment Migration
**File**: `db/migrate/XXXXXX_create_payments.rb`

```ruby
class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :tax, null: false, foreign_key: true
      t.date :due_date, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :status, default: 'pending', null: false
      t.datetime :paid_at
      t.text :notes
      t.string :confirmation_number

      t.timestamps
    end

    add_index :payments, :due_date
    add_index :payments, :status
    add_index :payments, [:tax_id, :due_date], unique: true
    add_index :payments, [:status, :due_date]
  end
end
```

#### 1.5 Run Migrations
```bash
bin/rails db:migrate
```

### Verification
```bash
bin/rails dbconsole
.schema taxes
.schema payments
.exit
```

---

## Phase 2: Models & Business Logic

### Tasks
1. Set up associations
2. Add validations (string-based enums)
3. Add scopes to Payment model
4. Add helper methods
5. Configure nested attributes for first payment

### Implementation

#### 2.1 Tax Model
**File**: `app/models/tax.rb`

```ruby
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
    when 'monthly'
      latest_payment.due_date.advance(months: 1)
    when 'bimonthly'
      latest_payment.due_date.advance(months: 2)
    when 'annual'
      latest_payment.due_date.advance(years: 1)
    when 'unique'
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
    period != 'unique' && payments.any?
  end
  
  # Category display name
  def category_display
    category.titleize.gsub('_', ' ')
  end
  
  # Period display name
  def period_display
    period.titleize
  end
end
```

#### 2.2 Payment Model
**File**: `app/models/payment.rb`

```ruby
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
  scope :pending, -> { where(status: 'pending') }
  scope :paid, -> { where(status: 'paid') }
  scope :overdue, -> { where(status: 'pending').where('due_date < ?', Date.current) }
  scope :upcoming, -> { where(status: 'pending').order(due_date: :asc) }
  scope :by_due_date, -> { order(due_date: :asc) }
  scope :recent, -> { order(created_at: :desc) }
  
  # Instance Methods
  
  # Mark payment as paid
  def mark_as_paid!
    update!(status: 'paid', paid_at: Time.current)
  end
  
  # Check if payment is overdue
  def overdue?
    status == 'pending' && due_date < Date.current
  end
  
  # Generate Google Calendar URL
  def google_calendar_url
    require 'cgi'
    
    # Convert date to datetime at 9:00 AM local time (GMT-3)
    start_time = due_date.to_time.change(hour: 9, min: 0)
    end_time = start_time + 1.hour
    
    # Format datetime for Google Calendar
    format_datetime = ->(time) {
      time.strftime('%Y%m%dT%H%M%S')
    }
    
    dates = "#{format_datetime.call(start_time)}/#{format_datetime.call(end_time)}"
    
    # Build description
    description_parts = ["Amount: $#{amount}"]
    description_parts << "Category: #{tax.category_display}"
    description_parts << notes if notes.present?
    description = description_parts.join("\n")
    
    # Build URL
    "https://www.google.com/calendar/render?action=TEMPLATE" +
      "&text=#{CGI.escape("#{tax.name} Payment Due")}" +
      "&dates=#{dates}" +
      "&details=#{CGI.escape(description)}" +
      "&location=#{CGI.escape(tax.location || '')}"
  end
  
  # Status badge color (for views)
  def status_badge_class
    case status
    when 'paid'
      'success'
    when 'pending'
      overdue? ? 'danger' : 'warning'
    end
  end
  
  private
  
  # Custom validation: paid_at must be present when status is paid
  def paid_at_required_when_paid
    if status == 'paid' && paid_at.blank?
      errors.add(:paid_at, "must be present when status is paid")
    end
  end
end
```

### Verification
```bash
bin/rails console

# Test Tax model
tax = Tax.new(name: "Test", category: "car", period: "monthly", default_amount: 100)
tax.valid?  # Should be true

# Test Payment model
payment = Payment.new(due_date: Date.current, amount: 100, status: "pending")
payment.valid?  # Should be false (no tax_id)

# Test scopes
Tax.active
Payment.pending.overdue
```

---

## Phase 3: Controllers

### Tasks
1. Generate TaxesController with CRUD actions
2. Generate PaymentsController with nested routes
3. Add custom actions (mark_paid, generate_next, calendar_event)
4. Add strong parameters for nested attributes

### Implementation

#### 3.1 Generate Controllers
```bash
bin/rails generate controller Taxes index show new edit
bin/rails generate controller Payments new edit
```

#### 3.2 TaxesController
**File**: `app/controllers/taxes_controller.rb`

```ruby
class TaxesController < ApplicationController
  before_action :set_tax, only: [:show, :edit, :update, :destroy]
  
  # GET /taxes
  def index
    @taxes = Tax.includes(:payments).active.order(:name)
  end
  
  # GET /taxes/:id
  def show
    @payments = @tax.payments.by_due_date
  end
  
  # GET /taxes/new
  def new
    @tax = Tax.new
    @tax.payments.build # Build nested payment for first payment
  end
  
  # POST /taxes
  def create
    @tax = Tax.new(tax_params)
    
    if @tax.save
      redirect_to @tax, notice: 'Tax was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end
  
  # GET /taxes/:id/edit
  def edit
  end
  
  # PATCH/PUT /taxes/:id
  def update
    if @tax.update(tax_params)
      redirect_to @tax, notice: 'Tax was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end
  
  # DELETE /taxes/:id
  def destroy
    if @tax.payments.paid.any?
      if params[:confirm] == 'true'
        @tax.destroy
        redirect_to taxes_path, notice: 'Tax and all payments were deleted.'
      else
        redirect_to @tax, alert: "This tax has #{@tax.payments.paid.count} paid payment(s). Are you sure you want to delete it?", status: :see_other
      end
    else
      @tax.destroy
      redirect_to taxes_path, notice: 'Tax was successfully deleted.'
    end
  end
  
  private
  
  def set_tax
    @tax = Tax.find(params[:id])
  end
  
  def tax_params
    params.require(:tax).permit(
      :name, :description, :category, :period, :default_amount,
      :location, :reminder_days_before, :active,
      payments_attributes: [:id, :due_date, :amount, :status, :notes]
    )
  end
end
```

#### 3.3 PaymentsController
**File**: `app/controllers/payments_controller.rb`

```ruby
class PaymentsController < ApplicationController
  before_action :set_tax
  before_action :set_payment, only: [:edit, :update, :destroy, :mark_paid, :calendar_event]
  
  # GET /taxes/:tax_id/payments/new
  def new
    @payment = @tax.payments.build(
      due_date: @tax.next_due_date || Date.current,
      amount: @tax.default_amount
    )
  end
  
  # POST /taxes/:tax_id/payments
  def create
    @payment = @tax.payments.build(payment_params)
    
    if @payment.save
      redirect_to @tax, notice: 'Payment was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end
  
  # GET /taxes/:tax_id/payments/:id/edit
  def edit
  end
  
  # PATCH/PUT /taxes/:tax_id/payments/:id
  def update
    if @payment.update(payment_params)
      redirect_to @tax, notice: 'Payment was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end
  
  # DELETE /taxes/:tax_id/payments/:id
  def destroy
    @payment.destroy
    redirect_to @tax, notice: 'Payment was successfully deleted.'
  end
  
  # PATCH /taxes/:tax_id/payments/:id/mark_paid
  def mark_paid
    if @payment.mark_as_paid!
      redirect_to @tax, notice: 'Payment marked as paid.'
    else
      redirect_to @tax, alert: 'Failed to mark payment as paid.'
    end
  end
  
  # POST /taxes/:tax_id/payments/generate_next
  def generate_next
    next_due_date = @tax.next_due_date
    
    if next_due_date.nil?
      redirect_to @tax, alert: 'Cannot generate next payment for this tax.'
      return
    end
    
    @payment = @tax.payments.build(
      due_date: next_due_date,
      amount: @tax.default_amount,
      status: 'pending'
    )
    
    if @payment.save
      redirect_to @tax, notice: 'Next payment was successfully generated.'
    else
      redirect_to @tax, alert: "Failed to generate payment: #{@payment.errors.full_messages.join(', ')}"
    end
  end
  
  # GET /taxes/:tax_id/payments/:id/calendar_event
  def calendar_event
    redirect_to @payment.google_calendar_url, allow_other_host: true
  end
  
  private
  
  def set_tax
    @tax = Tax.find(params[:tax_id])
  end
  
  def set_payment
    @payment = @tax.payments.find(params[:id])
  end
  
  def payment_params
    params.require(:payment).permit(:due_date, :amount, :status, :paid_at, :notes, :confirmation_number)
  end
end
```

### Verification
```bash
bin/rails routes | grep taxes
bin/rails routes | grep payments
```

---

## Phase 4: Routes

### Tasks
1. Set up nested resources for taxes and payments
2. Add custom routes for payment actions
3. Set root route

### Implementation

**File**: `config/routes.rb`

```ruby
Rails.application.routes.draw do
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
  
  # Tax management with nested payments
  resources :taxes do
    resources :payments, except: [:index, :show] do
      member do
        patch :mark_paid
        get :calendar_event
      end
      collection do
        post :generate_next
      end
    end
  end
  
  # Root route
  root "taxes#index"
end
```

### Verification
```bash
bin/rails routes
# Should show:
# - root: GET /
# - taxes: GET /taxes, POST /taxes, etc.
# - payments: GET /taxes/:tax_id/payments/new, etc.
# - mark_paid: PATCH /taxes/:tax_id/payments/:id/mark_paid
# - calendar_event: GET /taxes/:tax_id/payments/:id/calendar_event
# - generate_next: POST /taxes/:tax_id/payments/generate_next
```

---

## Phase 5: Views (Basic Structure)

### Tasks
1. Create layout with navigation
2. Create taxes views (index, show, new, edit, _form)
3. Create payments views (new, edit, _form)
4. Add status badges and action buttons

### Implementation

#### 5.1 Application Layout
**File**: `app/views/layouts/application.html.erb`

```erb
<!DOCTYPE html>
<html>
  <head>
    <title>Tax Tracker</title>
    <meta name="viewport" content="width=device-width,initial-scale=1">
    <%= csrf_meta_tags %>
    <%= csp_meta_tag %>

    <%= stylesheet_link_tag "application", "data-turbo-track": "reload" %>
    <%= javascript_importmap_tags %>
  </head>

  <body>
    <header>
      <nav>
        <h1>Tax Tracker</h1>
        <%= link_to "All Taxes", taxes_path %>
        <%= link_to "New Tax", new_tax_path %>
      </nav>
    </header>
    
    <main>
      <% if notice %>
        <p class="notice"><%= notice %></p>
      <% end %>
      <% if alert %>
        <p class="alert"><%= alert %></p>
      <% end %>
      
      <%= yield %>
    </main>
  </body>
</html>
```

#### 5.2 Taxes Index
**File**: `app/views/taxes/index.html.erb`

```erb
<h1>All Taxes</h1>

<%= link_to "New Tax", new_tax_path %>

<table>
  <thead>
    <tr>
      <th>Name</th>
      <th>Category</th>
      <th>Period</th>
      <th>Default Amount</th>
      <th>Pending Payments</th>
      <th>Actions</th>
    </tr>
  </thead>
  <tbody>
    <% @taxes.each do |tax| %>
      <tr>
        <td><%= link_to tax.name, tax %></td>
        <td><%= tax.category_display %></td>
        <td><%= tax.period_display %></td>
        <td>$<%= number_with_precision(tax.default_amount, precision: 2) %></td>
        <td><%= tax.payments.pending.count %></td>
        <td>
          <%= link_to "View", tax %>
          <%= link_to "Edit", edit_tax_path(tax) %>
          <%= button_to "Delete", tax, method: :delete, data: { turbo_confirm: "Are you sure?" } %>
        </td>
      </tr>
    <% end %>
  </tbody>
</table>
```

#### 5.3 Tax Show
**File**: `app/views/taxes/show.html.erb`

```erb
<h1><%= @tax.name %></h1>

<div>
  <p><strong>Category:</strong> <%= @tax.category_display %></p>
  <p><strong>Period:</strong> <%= @tax.period_display %></p>
  <p><strong>Default Amount:</strong> $<%= number_with_precision(@tax.default_amount, precision: 2) %></p>
  <p><strong>Location:</strong> <%= @tax.location %></p>
  <% if @tax.description.present? %>
    <p><strong>Description:</strong> <%= @tax.description %></p>
  <% end %>
</div>

<h2>Payments</h2>

<%= link_to "New Payment", new_tax_payment_path(@tax) %>
<% if @tax.can_generate_next_payment? %>
  <%= button_to "Generate Next Payment", generate_next_tax_payments_path(@tax) %>
<% end %>

<table>
  <thead>
    <tr>
      <th>Due Date</th>
      <th>Amount</th>
      <th>Status</th>
      <th>Paid At</th>
      <th>Actions</th>
    </tr>
  </thead>
  <tbody>
    <% @payments.each do |payment| %>
      <tr class="<%= 'overdue' if payment.overdue? %>">
        <td><%= payment.due_date.strftime('%Y-%m-%d') %></td>
        <td>$<%= number_with_precision(payment.amount, precision: 2) %></td>
        <td><span class="badge badge-<%= payment.status_badge_class %>"><%= payment.status %></span></td>
        <td><%= payment.paid_at&.strftime('%Y-%m-%d %H:%M') %></td>
        <td>
          <% if payment.status == 'pending' %>
            <%= button_to "Mark Paid", mark_paid_tax_payment_path(@tax, payment), method: :patch %>
          <% end %>
          <%= link_to "Add to Calendar", calendar_event_tax_payment_path(@tax, payment) %>
          <%= link_to "Edit", edit_tax_payment_path(@tax, payment) %>
          <%= button_to "Delete", tax_payment_path(@tax, payment), method: :delete, data: { turbo_confirm: "Are you sure?" } %>
        </td>
      </tr>
    <% end %>
  </tbody>
</table>

<%= link_to "Edit Tax", edit_tax_path(@tax) %>
<%= link_to "Back to Taxes", taxes_path %>
```

#### 5.4 Tax Form
**File**: `app/views/taxes/_form.html.erb`

```erb
<%= form_with(model: tax) do |form| %>
  <% if tax.errors.any? %>
    <div>
      <h2><%= pluralize(tax.errors.count, "error") %> prohibited this tax from being saved:</h2>
      <ul>
        <% tax.errors.each do |error| %>
          <li><%= error.full_message %></li>
        <% end %>
      </ul>
    </div>
  <% end %>

  <div>
    <%= form.label :name %>
    <%= form.text_field :name, required: true %>
  </div>

  <div>
    <%= form.label :description %>
    <%= form.text_area :description, rows: 3 %>
  </div>

  <div>
    <%= form.label :category %>
    <%= form.select :category, options_for_select([['Public Service', 'public_service'], ['Car', 'car'], ['Other', 'other']], tax.category), { include_blank: 'Select category' }, required: true %>
  </div>

  <div>
    <%= form.label :period %>
    <%= form.select :period, options_for_select([['Monthly', 'monthly'], ['Bimonthly', 'bimonthly'], ['Annual', 'annual'], ['Unique', 'unique']], tax.period), { include_blank: 'Select period' }, required: true %>
  </div>

  <div>
    <%= form.label :default_amount %>
    <%= form.number_field :default_amount, step: 0.01, min: 0, required: true %>
  </div>

  <div>
    <%= form.label :location %>
    <%= form.text_field :location %>
  </div>

  <div>
    <%= form.label :reminder_days_before %>
    <%= form.number_field :reminder_days_before, min: 0, value: tax.reminder_days_before || 7 %>
  </div>

  <div>
    <%= form.label :active %>
    <%= form.check_box :active %>
  </div>

  <% if tax.new_record? %>
    <fieldset>
      <legend>First Payment (Optional)</legend>
      <%= form.fields_for :payments do |payment_fields| %>
        <div>
          <%= payment_fields.label :due_date %>
          <%= payment_fields.date_field :due_date %>
        </div>
        <div>
          <%= payment_fields.label :amount %>
          <%= payment_fields.number_field :amount, step: 0.01, min: 0, value: tax.default_amount %>
        </div>
      <% end %>
    </fieldset>
  <% end %>

  <div>
    <%= form.submit %>
  </div>
<% end %>
```

#### 5.5 Tax New/Edit
**File**: `app/views/taxes/new.html.erb`

```erb
<h1>New Tax</h1>

<%= render "form", tax: @tax %>

<%= link_to "Back to Taxes", taxes_path %>
```

**File**: `app/views/taxes/edit.html.erb`

```erb
<h1>Edit Tax</h1>

<%= render "form", tax: @tax %>

<%= link_to "View", @tax %>
<%= link_to "Back to Taxes", taxes_path %>
```

#### 5.6 Payment Form
**File**: `app/views/payments/_form.html.erb`

```erb
<%= form_with(model: [@tax, payment]) do |form| %>
  <% if payment.errors.any? %>
    <div>
      <h2><%= pluralize(payment.errors.count, "error") %> prohibited this payment from being saved:</h2>
      <ul>
        <% payment.errors.each do |error| %>
          <li><%= error.full_message %></li>
        <% end %>
      </ul>
    </div>
  <% end %>

  <div>
    <%= form.label :due_date %>
    <%= form.date_field :due_date, required: true %>
  </div>

  <div>
    <%= form.label :amount %>
    <%= form.number_field :amount, step: 0.01, min: 0, required: true %>
  </div>

  <div>
    <%= form.label :status %>
    <%= form.select :status, options_for_select([['Pending', 'pending'], ['Paid', 'paid']], payment.status), {}, required: true %>
  </div>

  <div id="paid-at-field">
    <%= form.label :paid_at %>
    <%= form.datetime_field :paid_at %>
  </div>

  <div>
    <%= form.label :notes %>
    <%= form.text_area :notes, rows: 3 %>
  </div>

  <div>
    <%= form.label :confirmation_number %>
    <%= form.text_field :confirmation_number %>
  </div>

  <div>
    <%= form.submit %>
  </div>
<% end %>
```

#### 5.7 Payment New/Edit
**File**: `app/views/payments/new.html.erb`

```erb
<h1>New Payment for <%= @tax.name %></h1>

<%= render "form", tax: @tax, payment: @payment %>

<%= link_to "Back to Tax", @tax %>
```

**File**: `app/views/payments/edit.html.erb`

```erb
<h1>Edit Payment</h1>

<%= render "form", tax: @tax, payment: @payment %>

<%= link_to "Back to Tax", @tax %>
```

### Verification
```bash
bin/rails server
# Visit http://localhost:3000
# Test creating a tax with first payment
# Test generating next payment
# Test marking payment as paid
# Test Google Calendar link
```

---

## Phase 6: Seeds & Testing

### Tasks
1. Create realistic seed data
2. Write model tests
3. Write controller tests (optional for MVP)
4. Write system tests (optional for MVP)

### Implementation

#### 6.1 Seed Data
**File**: `db/seeds.rb`

```ruby
# Clear existing data
Payment.destroy_all
Tax.destroy_all

puts "Creating taxes and payments..."

# 1. Monthly electricity bill
electricity = Tax.create!(
  name: "Electricity Bill",
  description: "Monthly household electricity",
  category: "public_service",
  period: "monthly",
  default_amount: 150.00,
  location: "Online - Electric Company Portal",
  active: true
)

# Historical payments
electricity.payments.create!(due_date: 3.months.ago.to_date, amount: 145.00, status: "paid", paid_at: 3.months.ago)
electricity.payments.create!(due_date: 2.months.ago.to_date, amount: 152.00, status: "paid", paid_at: 2.months.ago)
electricity.payments.create!(due_date: 1.month.ago.to_date, amount: 148.00, status: "paid", paid_at: 1.month.ago)

# Current and future payments
electricity.payments.create!(due_date: Date.current.beginning_of_month + 15.days, amount: 150.00, status: "pending")
electricity.payments.create!(due_date: 1.month.from_now.beginning_of_month + 15.days, amount: 150.00, status: "pending")

# 2. Bimonthly water bill
water = Tax.create!(
  name: "Water Bill",
  description: "Bimonthly water service",
  category: "public_service",
  period: "bimonthly",
  default_amount: 80.00,
  location: "Water Company Office",
  active: true
)

water.payments.create!(due_date: 2.months.ago.to_date, amount: 78.00, status: "paid", paid_at: 2.months.ago)
water.payments.create!(due_date: Date.current.beginning_of_month + 10.days, amount: 80.00, status: "pending")

# 3. Annual car registration
car_registration = Tax.create!(
  name: "Car Registration",
  description: "Annual vehicle registration renewal",
  category: "car",
  period: "annual",
  default_amount: 350.00,
  location: "DMV Office",
  active: true
)

car_registration.payments.create!(due_date: 1.year.ago.to_date, amount: 330.00, status: "paid", paid_at: 1.year.ago)
car_registration.payments.create!(due_date: 6.months.from_now.to_date, amount: 350.00, status: "pending")

# 4. Monthly car insurance
car_insurance = Tax.create!(
  name: "Car Insurance",
  description: "Monthly auto insurance premium",
  category: "car",
  period: "monthly",
  default_amount: 200.00,
  location: "Online - Insurance Portal",
  active: true
)

car_insurance.payments.create!(due_date: 1.month.ago.to_date, amount: 200.00, status: "paid", paid_at: 1.month.ago)
car_insurance.payments.create!(due_date: Date.current.beginning_of_month + 5.days, amount: 200.00, status: "pending")

# 5. One-time property tax
property_tax = Tax.create!(
  name: "Property Tax Q1 2025",
  description: "First quarter property tax payment",
  category: "other",
  period: "unique",
  default_amount: 1200.00,
  location: "City Tax Office",
  active: true
)

property_tax.payments.create!(due_date: 3.months.from_now.to_date, amount: 1200.00, status: "pending")

# 6. Overdue payment example
internet = Tax.create!(
  name: "Internet Service",
  description: "Monthly internet subscription",
  category: "public_service",
  period: "monthly",
  default_amount: 75.00,
  location: "Online Portal",
  active: true
)

internet.payments.create!(due_date: 10.days.ago.to_date, amount: 75.00, status: "pending") # Overdue!
internet.payments.create!(due_date: Date.current.beginning_of_month + 20.days, amount: 75.00, status: "pending")

puts "Created #{Tax.count} taxes and #{Payment.count} payments"
puts "Pending payments: #{Payment.pending.count}"
puts "Paid payments: #{Payment.paid.count}"
puts "Overdue payments: #{Payment.overdue.count}"
```

#### 6.2 Run Seeds
```bash
bin/rails db:seed
```

### Verification
```bash
bin/rails console
Tax.count
Payment.count
Payment.overdue.count
Tax.first.next_due_date
```

---

## Phase 7: Basic Styling (Optional)

### Tasks
1. Add basic CSS for readability
2. Style status badges
3. Make tables responsive
4. Add overdue highlighting

### Implementation

**File**: `app/assets/stylesheets/application.css`

```css
/* Basic layout */
body {
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
  margin: 0;
  padding: 0;
  line-height: 1.6;
}

header {
  background-color: #2c3e50;
  color: white;
  padding: 1rem 2rem;
}

header h1 {
  margin: 0;
  font-size: 1.5rem;
}

header nav {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

header nav a {
  color: white;
  text-decoration: none;
  margin-left: 1rem;
  padding: 0.5rem 1rem;
  background-color: #34495e;
  border-radius: 4px;
}

header nav a:hover {
  background-color: #3d566e;
}

main {
  max-width: 1200px;
  margin: 0 auto;
  padding: 2rem;
}

/* Notices and alerts */
.notice {
  background-color: #d4edda;
  color: #155724;
  padding: 1rem;
  margin-bottom: 1rem;
  border-radius: 4px;
  border: 1px solid #c3e6cb;
}

.alert {
  background-color: #f8d7da;
  color: #721c24;
  padding: 1rem;
  margin-bottom: 1rem;
  border-radius: 4px;
  border: 1px solid #f5c6cb;
}

/* Tables */
table {
  width: 100%;
  border-collapse: collapse;
  margin: 1rem 0;
  background-color: white;
  box-shadow: 0 1px 3px rgba(0,0,0,0.1);
}

th, td {
  padding: 0.75rem;
  text-align: left;
  border-bottom: 1px solid #ddd;
}

th {
  background-color: #f8f9fa;
  font-weight: 600;
}

tr:hover {
  background-color: #f8f9fa;
}

tr.overdue {
  background-color: #fff5f5;
}

/* Status badges */
.badge {
  display: inline-block;
  padding: 0.25rem 0.75rem;
  border-radius: 12px;
  font-size: 0.875rem;
  font-weight: 500;
}

.badge-success {
  background-color: #d4edda;
  color: #155724;
}

.badge-warning {
  background-color: #fff3cd;
  color: #856404;
}

.badge-danger {
  background-color: #f8d7da;
  color: #721c24;
}

/* Forms */
form div {
  margin-bottom: 1rem;
}

label {
  display: block;
  margin-bottom: 0.25rem;
  font-weight: 500;
}

input[type="text"],
input[type="number"],
input[type="date"],
input[type="datetime-local"],
select,
textarea {
  width: 100%;
  max-width: 400px;
  padding: 0.5rem;
  border: 1px solid #ddd;
  border-radius: 4px;
  font-size: 1rem;
}

textarea {
  resize: vertical;
}

input[type="submit"],
button {
  background-color: #007bff;
  color: white;
  padding: 0.5rem 1rem;
  border: none;
  border-radius: 4px;
  cursor: pointer;
  font-size: 1rem;
}

input[type="submit"]:hover,
button:hover {
  background-color: #0056b3;
}

/* Links */
a {
  color: #007bff;
  text-decoration: none;
}

a:hover {
  text-decoration: underline;
}

/* Fieldset */
fieldset {
  border: 1px solid #ddd;
  border-radius: 4px;
  padding: 1rem;
  margin: 1rem 0;
}

legend {
  font-weight: 600;
  padding: 0 0.5rem;
}
```

---

## Summary Checklist

### Phase 0: Configuration ✅ COMPLETED
- [x] Set timezone to Buenos Aires (GMT-3)
- [x] Verify timezone in console
- **Status**: Timezone configured successfully. Verified output: "Buenos Aires" at GMT-3

### Phase 1: Database ✅ COMPLETED
- [x] Generate Tax model
- [x] Generate Payment model
- [x] Edit migrations (add indexes, constraints)
- [x] Run migrations
- [x] Verify schema
- **Status**: Database schema created with all constraints, indexes, and foreign keys
- **Migrations**: 
  - `20251228195416_create_taxes.rb` - Taxes table with unique name index
  - `20251228195438_create_payments.rb` - Payments table with composite unique index on (tax_id, due_date)

### Phase 2: Models ✅ COMPLETED
- [x] Add Tax validations and methods
- [x] Add Payment validations and methods
- [x] Add scopes
- [x] Add nested attributes
- [x] Test in console
- **Status**: All models implemented with validations, scopes, and helper methods
- **Tax Model**: 60 lines with associations, validations, scopes, and 6 instance methods
- **Payment Model**: 80 lines with scopes, Google Calendar integration, status badges
- **RuboCop**: 0 offenses

### Phase 3: Controllers ✅ COMPLETED
- [x] Generate controllers
- [x] Implement TaxesController
- [x] Implement PaymentsController
- [x] Add strong parameters
- **Status**: Full CRUD controllers with custom actions implemented
- **TaxesController**: 67 lines with index, show, new, create, edit, update, destroy (with paid payment warning)
- **PaymentsController**: 96 lines with CRUD + mark_paid, generate_next, calendar_event
- **RuboCop**: 0 offenses

### Phase 4: Routes ✅ COMPLETED
- [x] Set up nested resources
- [x] Add custom routes
- [x] Set root route
- [x] Verify routes
- **Status**: RESTful nested routes configured
- **Routes Count**: 19 routes total (taxes CRUD + nested payments + 3 custom actions)
- **Custom Routes**:
  - PATCH `/taxes/:tax_id/payments/:id/mark_paid`
  - GET `/taxes/:tax_id/payments/:id/calendar_event`
  - POST `/taxes/:tax_id/payments/generate_next`

### Phase 5: Views ⏳ PENDING
- [ ] Create layout
- [ ] Create taxes views
- [ ] Create payments views
- [ ] Add forms with nested attributes
- **Status**: View files generated but need implementation

### Phase 6: Seeds & Testing ⏳ PENDING
- [ ] Create seed data
- [ ] Run seeds
- [ ] Test in browser

### Phase 7: Styling ⏳ PENDING
- [ ] Add basic CSS
- [ ] Style badges and tables
- [ ] Test responsive design

---

## Implementation Progress

### ✅ Completed (Phases 0-4)
1. **Configuration**: Timezone set to Buenos Aires (GMT-3)
2. **Database**: 2 tables, 9 indexes, 1 foreign key constraint
3. **Models**: Tax (60 LOC), Payment (80 LOC) - fully functional with business logic
4. **Controllers**: TaxesController (67 LOC), PaymentsController (96 LOC)
5. **Routes**: 19 RESTful routes including 3 custom payment actions
6. **Code Quality**: RuboCop 0 offenses on all files

### ⏳ In Progress
- **Next Step**: Phase 5 - Implement Views

### 📊 Statistics
- **Files Created**: 8 (2 migrations, 2 models, 2 controllers, 4 generated view files)
- **Total Lines of Code**: ~303 LOC (models + controllers)
- **Test Coverage**: Model functionality verified in console
- **Database Tables**: 2 (taxes, payments)
- **Routes**: 19 RESTful endpoints

---

## Final Verification

After completing all phases:

```bash
# 1. Run linter
bin/rubocop

# 2. Run tests (if written)
bin/rails test

# 3. Start server
bin/rails server

# 4. Test in browser
# - Visit http://localhost:3000
# - Create a new tax with first payment
# - Generate next payment
# - Mark payment as paid
# - Click "Add to Google Calendar" link
# - Edit and delete taxes/payments
```

## Next Steps (Future Enhancements - v2)

- Dashboard with overview of all upcoming/overdue payments
- Filtering and sorting options
- Bulk payment generation
- Email reminders
- Reports and analytics
- Export to CSV/PDF
- File attachments for receipts
