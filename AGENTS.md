# Agent Guidelines for Orga

This file provides guidelines for AI coding agents working in this repository.

## Project Overview

- **Framework**: Ruby on Rails 8.1.1
- **Ruby Version**: 3.4.7
- **Database**: SQLite3 (2.1+)
- **Frontend**: Hotwire (Turbo + Stimulus), Importmap
- **Asset Pipeline**: Propshaft
- **Background Jobs**: Solid Queue
- **Caching**: Solid Cache
- **WebSockets**: Solid Cable
- **Deployment**: Kamal (Docker-based)

## Build, Lint, and Test Commands

### Setup
```bash
bin/setup              # Initial setup with database creation
bin/setup --skip-server # Setup without starting server (CI)
```

### Development Server
```bash
bin/dev                # Start development server
bin/rails server       # Rails server only
```

### Testing
```bash
bin/rails test                         # Run all unit/integration tests
bin/rails test:system                  # Run system tests (Capybara/Selenium)
bin/rails test test/models/payment_test.rb     # Run single test file
bin/rails test test/models/payment_test.rb:12  # Run single test at line 12
bin/rails test:all                     # Run all tests (unit + system)
env RAILS_ENV=test bin/rails db:seed:replant  # Test database seeding
```

### Linting and Code Quality
```bash
bin/rubocop            # Run RuboCop linter
bin/rubocop -a         # Auto-fix safe offenses
bin/rubocop -A         # Auto-fix all offenses (use with caution)
bin/rubocop app/models/user.rb # Lint specific file
```

### Security Audits
```bash
bin/bundler-audit      # Check gems for security vulnerabilities
bin/brakeman           # Static security analysis
bin/brakeman --quiet --no-pager --exit-on-warn # CI mode
bin/importmap audit    # Check importmap for vulnerabilities
```

### CI Pipeline
```bash
bin/ci                 # Run full CI pipeline (all checks + tests)
```

### Database
```bash
bin/rails db:create    # Create database
bin/rails db:migrate   # Run migrations
bin/rails db:rollback  # Rollback last migration
bin/rails db:seed      # Seed database
bin/rails db:reset     # Drop, create, migrate, seed
```

### Console
```bash
bin/rails console      # Interactive Rails console
bin/rails console --sandbox # Console with automatic rollback
```

## Code Style Guidelines

### Style Enforcement
- **Linter**: RuboCop with `rubocop-rails-omakase` gem
- **Configuration**: `.rubocop.yml` inherits from Omakase Ruby styling
- Always run `bin/rubocop` before committing
- CI will fail on style violations

### Ruby Conventions

#### Naming
- **Classes/Modules**: `PascalCase` (e.g., `UserAccount`)
- **Methods/Variables**: `snake_case` (e.g., `calculate_total`)
- **Constants**: `SCREAMING_SNAKE_CASE` (e.g., `MAX_RETRY_COUNT`)
- **Files**: `snake_case.rb` matching class name (e.g., `user_account.rb`)

#### Imports/Requires
- Place `require` statements at the top of the file
- Use `require_relative` for local files
- Rely on Rails autoloading; avoid explicit requires in `app/` directory
- Example:
  ```ruby
  require "json"
  require_relative "concerns/authenticatable"
  ```

#### String Formatting
- Prefer double quotes for strings: `"hello"`
- Use interpolation: `"Hello, #{name}"`
- Use single quotes only when avoiding escapes: `'He said "hello"'`

#### Collections
- Prefer `%w[]` for word arrays: `%w[red green blue]`
- Prefer `%i[]` for symbol arrays: `%i[pending active completed]`
- Use trailing commas in multi-line collections

#### Methods
- Prefer keyword arguments for methods with multiple parameters
- Use `?` suffix for predicate methods: `active?`, `valid?`
- Use `!` suffix for dangerous methods: `save!`, `update!`
- Keep methods under 10 lines when possible

#### Blocks and Iterators
- Use `do...end` for multi-line blocks
- Use `{...}` for single-line blocks
- Prefer `each` over `for`

### Rails-Specific Conventions

#### Models
- Inherit from `ApplicationRecord`
- Organize sections with comments: `# Associations`, `# Validations`, `# Scopes`, `# Instance Methods`
- Order: associations, nested attributes, validations, scopes, callbacks, class methods, instance methods, private methods
- Example structure:
  ```ruby
  class Payment < ApplicationRecord
    # Associations
    belongs_to :tax
    
    # Validations
    validates :amount, presence: true
    
    # Scopes
    scope :pending, -> { where(status: "pending") }
    
    # Instance Methods
    def overdue?
      # ...
    end
    
    private
    
    def custom_validation
      # ...
    end
  end
  ```

#### Controllers
- Inherit from `ApplicationController`
- Keep actions thin; move logic to models or services
- Use strong parameters
- Standard action order: index, show, new, create, edit, update, destroy

#### Views
- Use ERB templates (`.html.erb`)
- Prefer partials for reusable components
- Use helpers for complex view logic

#### Routes
- RESTful routes preferred
- Use concerns for shared route groups
- Place custom routes after RESTful resources

### Error Handling
- Use exceptions for exceptional cases
- Rescue specific exceptions, not generic `StandardError`
- Log errors appropriately in production
- Example:
  ```ruby
  begin
    User.find(id)
  rescue ActiveRecord::RecordNotFound => e
    Rails.logger.error("User not found: #{e.message}")
    redirect_to root_path, alert: "User not found"
  end
  ```

### Testing
- Place tests in corresponding directories under `test/`
- Use fixtures in `test/fixtures/`
- Tests run in parallel by default
- Use `assert` statements, not RSpec syntax
- Test file naming: `{class_name}_test.rb`

### Comments and Documentation
- Write self-documenting code; use comments sparingly
- Document non-obvious business logic
- Use YARD-style comments for complex methods
- Keep comments up-to-date with code changes

## File Organization

- **Models**: `app/models/`
- **Controllers**: `app/controllers/`
- **Views**: `app/views/`
- **Helpers**: `app/helpers/`
- **Jobs**: `app/jobs/`
- **Mailers**: `app/mailers/`
- **JavaScript**: `app/javascript/`
- **Stylesheets**: `app/assets/stylesheets/`
- **Tests**: `test/` (mirrors app structure)
- **Config**: `config/`
- **Database**: `db/`
- **Library code**: `lib/`

## Important Notes

- Modern browsers only (webp, web push, CSS nesting, `:has` selector)
- Browser compatibility enforced via `allow_browser versions: :modern`
- Use Stimulus controllers for JavaScript interactions
- Importmap changes invalidate HTML ETags automatically
- Tests parallelize by default (adjust in `test/test_helper.rb`)
- Security checks are mandatory in CI pipeline

## Before Committing

1. Run `bin/rubocop` and fix all offenses
2. Run `bin/rails test` to ensure tests pass
3. Run security audits: `bin/bundler-audit`, `bin/brakeman`
4. Verify changes don't break system tests: `bin/rails test:system`
5. Consider running full CI: `bin/ci`
