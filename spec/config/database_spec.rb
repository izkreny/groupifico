require "rails_helper"

RSpec.describe "config/database.yml" do
  around do |example|
    original = ENV.fetch("TEST_ENV_NUMBER", nil)
    example.run
    ENV["TEST_ENV_NUMBER"] = original
  end

  def test_database(number)
    ENV["TEST_ENV_NUMBER"] = number
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/database.yml")).dig("test", "database")
  end

  # WHY: GHI-672 AC2. Two processes on one test database would read each other's rows and wait on each other's locks.
  it "gives every numbered process a test database of its own" do
    expect([ "", "2", "3", "4" ].map { test_database(it) }).to eq %w[ storage/test.sqlite3 storage/test2.sqlite3 storage/test3.sqlite3 storage/test4.sqlite3 ]
  end

  it "leaves a process without a number on the test database" do
    expect(test_database(nil)).to eq "storage/test.sqlite3"
  end
end
