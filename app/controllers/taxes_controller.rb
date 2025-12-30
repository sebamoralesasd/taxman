class TaxesController < ApplicationController
  before_action :set_tax, only: [ :show, :edit, :update, :destroy ]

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
      redirect_to @tax, notice: t("taxes.created")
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
      redirect_to @tax, notice: t("taxes.updated")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /taxes/:id
  def destroy
    if @tax.payments.paid.any?
      if params[:confirm] == "true"
        @tax.destroy
        redirect_to taxes_path, notice: t("taxes.destroyed_with_payments")
      else
        redirect_to @tax, alert: t("taxes.has_paid_payments", count: @tax.payments.paid.count), status: :see_other
      end
    else
      @tax.destroy
      redirect_to taxes_path, notice: t("taxes.destroyed")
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
      payments_attributes: [ :id, :due_date, :amount, :status, :notes ]
    )
  end
end
