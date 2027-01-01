source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.1"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use sqlite3 as the database for Active Record
gem "sqlite3", ">= 2.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Use Tailwind CSS [https://github.com/rails/tailwindcss-rails]
gem "tailwindcss-rails"
# Heroicons, synced into the app and rendered inline [https://github.com/Rails-Designer/rails_icons]
gem "rails_icons", "~> 1.9"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 2.0"

# Authorization policies [https://github.com/palkan/action_policy]
gem "action_policy"

# Member status transitions, per ADR 0008 [https://github.com/state-machines/state_machines-activerecord]
gem "state_machines-activerecord"

# A member status change row per transition, per ADR 0008 [https://github.com/state-machines/state_machines-audit_trail]
gem "state_machines-audit_trail"

# WHY: Ruby 4.0 ships `csv` as a bundled gem rather than a default one, so `require "csv"` fails under Bundler unless it is listed; `members:import` reads its rows with it.
gem "csv"

# Checks a group import file against config/schemas/group_import.json [https://github.com/davishmcclurg/json_schemer]
gem "json_schemer"

# Croatian collation keys for the members list order, per ADR 0009 [https://github.com/erickguan/ffi-icu]
gem "ffi-icu"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
  gem "rubocop-rspec", require: false
  # The FactoryBot cops, which rubocop-rspec carried until its 3.0 and no longer does
  gem "rubocop-factory_bot", require: false
  gem "rubocop-md", require: false
  gem "rubocop-rake", require: false
  gem "rubocop-thread_safety", require: false

  # Testing
  gem "rspec-rails", "~> 8.1.0"
  gem "shoulda-matchers", "~> 8.0"
end

# WHY: demo seeds its sample data with these, and the image installs every group but development and test.
group :development, :test, :demo do
  gem "factory_bot_rails"
  gem "faker"
end

# Keeps every email the app sends and shows it in a browser at /mailbin [https://github.com/excid3/mailbin]
group :development, :demo do
  gem "mailbin"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "annotaterb"
  # Live reload of HTML, CSS and Stimulus controllers on file change [https://github.com/hotwired/spark]
  gem "hotwire-spark"
  gem "ruby-lsp-rspec", require: false
  gem "web-console"
end

group :test do
  # Deque's accessibility engine and its RSpec matcher. `require: false` because the gem's entry
  # point is named `axe-rspec`, which Bundler's autorequire would not find under the gem's own
  # name, and because its whole content is a global include `spec/support/axe.rb` does not want.
  gem "axe-core-rspec", require: false

  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "cuprite"

  # Runs the specs and the browser suite in several processes from `bin/ci` [https://github.com/grosser/parallel_tests]
  gem "parallel_tests", require: false

  # The Capybara cops, which rubocop-rspec carried until its 3.0 and no longer does
  gem "rubocop-capybara", require: false

  # Blocks outbound HTTP so a spec can never depend on the network
  gem "webmock"
end
