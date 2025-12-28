class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :tax, null: false, foreign_key: true
      t.date :due_date, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :status, default: "pending", null: false
      t.datetime :paid_at
      t.text :notes
      t.string :confirmation_number

      t.timestamps
    end

    add_index :payments, :due_date
    add_index :payments, :status
    add_index :payments, [ :tax_id, :due_date ], unique: true
    add_index :payments, [ :status, :due_date ]
  end
end
