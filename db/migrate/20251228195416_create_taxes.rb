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
    add_index :taxes, [ :category, :active ]
  end
end
