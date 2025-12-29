# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Clear existing data
Payment.destroy_all
Tax.destroy_all

puts "Creating taxes..."

# 1. Aguas Santafesinas
Tax.create!(
  name: "Aguas Santafesinas",
  category: "public_service",
  period: "monthly",
  default_amount: 20000.00,
  active: true
)

# 2. Litoral Gas
Tax.create!(
  name: "Litoral gas",
  category: "public_service",
  period: "monthly",
  default_amount: 10000.00,
  active: true
)

# 3. EPE (Empresa Provincial de Energía)
Tax.create!(
  name: "EPE",
  category: "public_service",
  period: "monthly",
  default_amount: 35000.00,
  active: true
)

# 4. TGI
Tax.create!(
  name: "TGI",
  category: "public_service",
  period: "monthly",
  default_amount: 15000.00,
  active: true
)

puts "Created #{Tax.count} taxes"
puts "All taxes are active and ready for payment tracking"
