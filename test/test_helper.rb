ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  # Run tests in parallel with specified workers
  parallelize(workers: :number_of_processors)

  # Don't load fixtures by default - tests will create their own data
  # This prevents fixture data from interfering with test assertions
  # fixtures :all

  # Add more helper methods to be used by all tests here...
end
