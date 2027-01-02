# Sample data for development, test and demo, written by `bin/rails db:seed` into an empty database and never into production, whose records are people's own. It is idempotent: one transaction seeds everything or nothing, and a run against a seeded database changes nothing.

require "active_support/testing/time_helpers"

NUMBER_OF_MEMBERS_PER_GROUP = 44  # Every combination below, plus a second active owner! Also `STYLEGUIDE_NAMES`' length.
NUMBER_OF_EVENTS_PER_GROUP  = 44  # Use even number!


# Every common-sense role set, held under every member status. A set where one role already implies another, such as `owner` with `administrator`, adds nothing the first role does not grant, so it stays out. Derived from `Role::NAMES` rather than listed, so a new role arrives seeded.
def member_combinations
  role_sets = (0..Role::NAMES.size).flat_map { Role::NAMES.combination(it).to_a }
  common_sense_role_sets = role_sets.reject { |names| names.any? { |name| names.any? { Role.new(name:).implies?(it) } } }

  common_sense_role_sets.product(Member.statuses.keys)
end

def create_member(group:, user:, combination:)
  names, status = combination

  FactoryBot.create(:member, group:, user:, status:, roles: names.map { Role.new(name: it) })
end

# Everyone answers, and only then is the event settled, because that is the order it happens in: people say whether they are coming, and afterwards somebody concludes it or calls it off. `Registration` refuses an answer to an event that is already over, so writing the outcome first would seed a history that could not have occurred. An event that has ended takes no `maybe` either, so its answers are written the day before it started, when they were given; `travel_to` without a block, because the seeds already run inside one. The caller decides which answer each member gives, and the factory traits stay the authority on which outcome each event ends up with.
def answer_then_settle(event, answers)
  outcome = event.status
  now = Time.current
  travel_to(event.starts_at - 1.day) if event.ends_at.past?
  event.update!(status: :confirmed)

  # WHY: half the unanswered were sent a request, in blocks rather than every other one, because the styleguide's answers repeat at an even interval and would put all of an event's unanswered on one side.
  answers.each_with_index do |(member, answer), index|
    requested = answer == "unanswered" && member.active? && index % 8 < 4
    FactoryBot.create(:registration, event:, member:, answer:, answer_requested_at: (Time.current if requested))
  end

  travel_to(now)
  event.update!(status: outcome)
end

# Marks the given accounts as having signed in, so no screen draws them as never having done so. One statement for all of them rather than one update per record; `insert_all` would write new rows, and these already exist.
def sign_in(users)
  users.update_all(first_signed_in_at: Time.current)
end

# Every model the application has, asked directly, so a model added later is covered the moment it exists. Development loads a model only when something first names it, hence the eager load.
def empty_database?
  Rails.application.eager_load!
  ApplicationRecord.descendants.all?(&:none?)
end

# WHY: every random choice, Faker's included, draws from Ruby's one global generator, which `srand` seeds: Faker falls back to the `Random` class when nothing configures it, and `Array#sample` reads the same generator. One frozen clock makes every `ago` and every timestamp the same instant, so two runs write the same rows at the same offsets from the day they ran.
def populate_empty_database
  srand(666)

  extend ActiveSupport::Testing::TimeHelpers
  ActiveRecord::Base.transaction do
    travel_to(Time.current) do
      require_relative "seeds/sample_groups"
      # Last, because its id is fixed and SQLite's `AUTOINCREMENT` continues from the highest id.
      require_relative "seeds/styleguide"
    end
  end
end

# WHY: `bin/docker-entrypoint` runs `db:prepare`, which seeds a database it creates, so production would get sample data on its first boot; demo is the one deployed environment that wants it, and FactoryBot and Faker are in its bundle alone.
if !Rails.env.local? && !Rails.env.demo?
  puts "Sample data is for development, test and demo only, so the '#{Rails.env}' database gets none."
elsif empty_database?
  puts "Loading sample data from the 'db/seeds.rb' file..."
  populate_empty_database
else
  puts "Database is not empty! To load sample data from the 'db/seeds.rb' file, use 'rails db:reset' or 'rails db:seed:replant' command."
end
