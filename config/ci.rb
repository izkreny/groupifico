# Run using bin/ci

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"
  # `--ignore-disable-comments` for the reason `bin/rubocop` passes the flag of
  # the same name: `<%# herb:disable %>` is an inline suppression, and CLAUDE.md
  # bans those outright, so the flag is what leaves the ban no exception.
  step "Style: ERB", "node_modules/.bin/herb-lint --ignore-disable-comments"

  step "Security: Gem audit", "bin/bundler-audit"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"

  step "Tests: Uptime Worker", "node --test lib/cloudflare/"
  step "Tests: Seeds", "env RAILS_ENV=test bin/rails db:seed:replant"
  # WHY: four, because on eight CPUs more processes saved next to nothing and slowed every example, and a file runs whole in one process, so past four the browser suite's largest one finishes last - #672.
  processes = 4
  # `db:seed:replant` leaves the seeds in the first process's database, so both suites start from reset ones - #75.
  # Reset before the suites, not after the seed step: delete it and this run goes red instead of the next one.
  step "Tests: Databases", "bundle exec parallel_test -n #{processes} -e 'bin/rails db:test:prepare'"
  # WHY: `parallel_rspec` picks the files itself and never reads the exclude pattern in `.rspec`, so the two browser directories are named here as well - #745.
  step "Tests: Rails", "bundle exec parallel_rspec -n #{processes} --exclude-pattern 'spec/(system|styleguide)/' spec"

  # `app/assets/builds` is gitignored, so a fresh checkout has no compiled CSS and every page the
  # browser loads renders unstyled - which makes a paint assertion pass for the wrong reason. The
  # suite refuses outright without it; this is what stops that refusal being a daily surprise.
  step "Tests: Stylesheet", "bin/rails tailwindcss:build"
  # Last, and after the RSpec step: the browser suite is the slowest thing in this gate and should
  # not sit in front of everything else's result.
  step "Tests: System", "bundle exec parallel_rspec -n #{processes} spec/system"
end
