class PaymentsController < ApplicationController
  before_action :set_tax
  before_action :set_payment, only: [ :edit, :update, :destroy, :mark_paid, :calendar_event ]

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
      redirect_to @tax, notice: "Payment was successfully created."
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
      redirect_to @tax, notice: "Payment was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /taxes/:tax_id/payments/:id
  def destroy
    @payment.destroy
    redirect_to @tax, notice: "Payment was successfully deleted."
  end

  # PATCH /taxes/:tax_id/payments/:id/mark_paid
  def mark_paid
    if @payment.mark_as_paid!
      redirect_to @tax, notice: "Payment marked as paid."
    else
      redirect_to @tax, alert: "Failed to mark payment as paid."
    end
  end

  # POST /taxes/:tax_id/payments/generate_next
  def generate_next
    next_due_date = @tax.next_due_date

    if next_due_date.nil?
      redirect_to @tax, alert: "Cannot generate next payment for this tax."
      return
    end

    @payment = @tax.payments.build(
      due_date: next_due_date,
      amount: @tax.default_amount,
      status: "pending"
    )

    if @payment.save
      redirect_to @tax, notice: "Next payment was successfully generated."
    else
      redirect_to @tax, alert: "Failed to generate payment: #{@payment.errors.full_messages.join(", ")}"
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
