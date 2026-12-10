> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: serve the sample data on a demo host (#419)

## Approach

**A `demo` Rails environment built on production's.** `config/environments/demo.rb` (new) opens with `require_relative "production"` and overrides only what has to differ, the shape Fizzy's staging and beta environments take: `config.hosts` and the mailer's `default_url_options` name `demo.groupifico.com`, mail goes to the catcher, and `config.x.file_feedback` is off. Requiring rather than copying keeps every production setting, `consider_all_requests_local = false` among them, so an error shows the generic page (AC3) and a later production change reaches demo without a second edit. `config/database.yml`, `config/cable.yml`, `config/cache.yml`, `config/queue.yml` and `config/recurring.yml` each gain a `demo` key pointing at production's block through a YAML anchor.

**Its own credentials.** `config/credentials/demo.yml.enc` (new) holds a `secret_key_base` and nothing else, so neither the MailPace token nor the feedback token can reach demo (N5). Its key, `config/credentials/demo.key`, is what demo's `RAILS_MASTER_KEY` carries. `.gitignore` ignores `/config/*.key` but not `/config/credentials/*.key`, which `.dockerignore` already does, so `.gitignore` gains that line before the key exists. The key is created in this worktree, which is removed after the merge, so it is copied into the main checkout's `config/credentials/` (new) at once and kept in the owner's password manager, since `.kamal/secrets.demo` (new) reads it from whichever checkout deploys.

**The image drops the test gems, and seeding opens for demo alone**, per Q2. The `Dockerfile` sets `BUNDLE_WITHOUT="development"`, the Rails generator's default since DHH's "Bundle test gems so this image can also be used for CI testing", so RSpec, Capybara, FactoryBot, Faker and the RuboCop plugins ship in production's image unused. This repository's CI builds no image, so that reason does not hold here, and the image follows Fizzy's own `Dockerfile` instead: `BUNDLE_WITHOUT="development:test"`. Demo still needs FactoryBot, Faker and `spec/factories` to seed, so `factory_bot_rails` and `faker` move into `development`, `test` and a new `demo` group, which the image installs and `Bundler.require(*Rails.groups)` loads only when `RAILS_ENV` is `demo`. `.dockerignore` excludes `/spec/*` and re-admits `spec/factories`, per Q3, so the factories ship and the specs do not. The seeds guard in `db/seeds.rb` admits `Rails.env.demo?`, its WHY comment rewritten to match. `db:prepare` in `bin/docker-entrypoint` then seeds demo's first boot, and a `reseed` alias in the destination runs `bin/rails db:seed:replant`, which undoes whatever visitors changed (AC4).

**Reseeding truncates the queue under a running Solid Queue.** `SOLID_QUEUE_IN_PUMA` runs the supervisor and its workers inside demo's Puma, and `db:seed:replant` truncates every table of every database the environment names, `config/queue.yml`'s included, so the supervisor's process rows, its pending jobs and its recurring-task records vanish beneath it while it runs. What it does next is not known: it may re-register on its next heartbeat, or keep running without its rows and never pick up another job, which would leave every `deliver_later` mail, sign-in links included, sitting unsent. S13 is where this is found out, by requesting a sign-in link after the reseed and seeing it arrive at `/mailbin`. If it does not arrive, the `reseed` alias gains a `bin/kamal app boot -d demo` after the replant, which restarts Puma and its supervisor against the emptied queue, and the finding is recorded in `docs/DEMO.md` (new). A reseed run from inside the app, such as a scheduled job, would truncate its own queue mid-run, so scheduling the reset is left to a later issue.

**The first boot seeds before Puma answers**, and Kamal's `deploy_timeout` defaults to 30 seconds; a fresh development database took 7.9 seconds to prepare and seed here. A timed-out boot is stopped mid-seed, the seeds' one transaction rolls back, and the retry finds a database that exists and seeds nothing. So the destination sets `deploy_timeout: 120`, and should a first boot still come up empty, the `reseed` alias is the fallback.

**The mail catcher is Mailbin, in demo and in development**, per Q1: a mounted engine built on importmap and Turbo, which this app already runs, in the `Gemfile`'s `development` and `demo` groups and mounted at `/mailbin` in those two environments only. Demo writes each mail to `storage/mailbin` on its volume, so mail survives a redeploy, and a visitor asks for a sign-in link for a sample address, such as `owner.one@example.com`, and opens it from there (AC5). Development keeps Mailbin's default, `tmp/mailbin`, and gains the mail it silently drops today, since it sets no delivery method and SMTP on localhost answers nothing; `AGENTS.md`'s "Development delivers no mail" line changes to say where it lands, and its minted sign-in links keep working. Test keeps `:test`. Because sign-up and invitations mail whatever address a visitor types, demo registers `SampleAddressesInterceptor` from `app/mailers/sample_addresses_interceptor.rb` (new), which drops every recipient outside `example.com`, the domain every seeded user has, and stops delivery when none is left, so `/mailbin` only ever shows sample addresses (AC10). The gem is added under `mise exec --`, per `.agents/dependencies.md`.

**A Kamal destination with its own everything.** `config/deploy.demo.yml` (new) overrides the service (`groupifico-demo`), the image (`izkreny/groupifico-demo`), the volume (`groupifico_demo_storage`), the proxy host, `RAILS_ENV` and `deploy_timeout`, and `.kamal/secrets.demo` supplies the registry password and the demo key. Kamal 2.12.0 deep-merges a destination over `config/deploy.yml`, so demo would inherit the `litestream` accessory, mounting production's volume and replicating to production's bucket. That accessory moves under an ERB guard on `ENV["KAMAL_DESTINATION"]`, which Kamal sets before it reads the file, the guard Fizzy's `config/deploy.yml` puts around an accessory only some destinations run. `.kamal/hooks/post-deploy` passes the destination per N8, so a demo deploy rekeys demo's members, not production's (AC7).

`spec/config/deploy_spec.rb` (new) loads both merged configurations through `Kamal::Configuration.create_from` and asserts demo's overrides, demo's lack of accessories, and production's unchanged service, volume and `litestream` accessory. It sets `KAMAL_SERVER`, which CI does not, and restores `KAMAL_DESTINATION`, which `create_from` overwrites. `docs/DEMO.md` (new) says how to deploy, reseed and read mail.

## Steps

- ::S1:: Owner step: A and AAAA records for `demo.groupifico.com` pointing at the production server, set up as production's records are (N6)
- ::S2:: Add `/config/credentials/*.key` to `.gitignore`; then owner step, in this worktree: `bin/rails credentials:edit --environment demo`, saving the generated `secret_key_base` and nothing else, copying `config/credentials/demo.key` into the main checkout's `config/credentials/` (new), and storing it in the password manager
- ::S3:: Write `config/environments/demo.rb` (new) and add the `demo` key to `config/database.yml`, `config/cable.yml`, `config/cache.yml`, `config/queue.yml` and `config/recurring.yml`
- ::S4:: Set `BUNDLE_WITHOUT="development:test"` in the `Dockerfile`, move `factory_bot_rails` and `faker` into the `development`, `test` and `demo` groups in the `Gemfile`, make `.dockerignore` ship `spec/factories` alone, and open the seeds guard in `db/seeds.rb` to `Rails.env.demo?`
- ::S5:: Add `mailbin` in the `development` and `demo` groups, deliver both environments' mail with it, demo's into `storage/mailbin`, mount it at `/mailbin` in those two environments only, and rewrite `AGENTS.md`'s "Development delivers no mail" line
- ::S15:: Write `app/mailers/sample_addresses_interceptor.rb` (new) and its spec `spec/mailers/sample_addresses_interceptor_spec.rb` (new), and register it in `config/environments/demo.rb` (new)
- ::S6:: Write `config/deploy.demo.yml` (new) and `.kamal/secrets.demo` (new), and move the `litestream` accessory in `config/deploy.yml` under the ERB guard
- ::S7:: Make `.kamal/hooks/post-deploy` pass `-d "$KAMAL_DESTINATION"` when it is set, and extend `spec/lib/scripts/kamal_post_deploy_hook_spec.rb` with that case, its existing example run with the variable unset
- ::S8:: Write `spec/config/deploy_spec.rb` (new)
- ::S9:: Rehearse the environment locally against a scratch database: `RAILS_ENV=demo bin/rails db:prepare` seeds the sample data and is timed, `db:seed:replant` writes the same counts again, and a demo server answering with `Host: demo.groupifico.com` renders a sign-in page, a missing path's generic 404 and, after a sign-in link is requested, that mail at `/mailbin`
- ::S10:: Write `docs/DEMO.md` (new)
- ::S11:: Owner step: `bin/kamal setup -d demo`, as the agent hands it over; the agent reads the deploy output for the rekey running in demo's container and reads production's containers before and after
- ::S12:: Prove AC2, AC3, AC5 and AC6 against the live host: the certificate, a missing path answering the generic 404 page, a sign-in link requested for a sample address arriving at `/mailbin` and signing in, and feedback sent from demo filing no issue
- ::S13:: Prove AC4: change a sample record through the UI, run the `reseed` alias as an owner step, see the change gone, and request a sign-in link again to see mail still delivered after the queue database was truncated
- ::S14:: Tick each of the issue's acceptance criteria as its proof lands

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-419_serve-demo-host.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-419_serve-demo-host.md docs/DEMO.md docs/BACKUP.md` exits 0
- ::V3:: `bin/rspec spec/config/deploy_spec.rb` exits 0, having been seen to exit 1 with the `service` override deleted from `config/deploy.demo.yml` (new), and again with the ERB guard around the `litestream` accessory removed
- ::V4:: `bin/rspec spec/lib/scripts/kamal_post_deploy_hook_spec.rb` exits 0, having been seen to exit 1 on the hook as it stands on `main`
- ::V5:: `RAILS_ENV=demo bin/rails runner 'exit Group.count.positive? ? 0 : 1'` exits 0 after S9's `db:prepare`, having been seen to exit 1 with the seeds guard as it stands on `main`
- ::V8:: `bundle list --name-only --without-group development test | ruby -e 'names = STDIN.read.split; exit((%w[factory_bot_rails faker] - names).empty? && (names & %w[rspec-rails capybara cuprite]).empty? ? 0 : 1)'` exits 0, having been seen to exit 1 on the `Gemfile` as it stands on `main`
- ::V9:: `bin/rspec spec/mailers/sample_addresses_interceptor_spec.rb` (new) exits 0, having been seen to exit 1 with the interceptor's domain check removed
- ::V6:: `git check-ignore -q config/credentials/demo.key` exits 0, having been seen to exit 1 before the `.gitignore` line
- ::V7:: `bin/ci` passes, browser suite included

AC1 to AC3, AC5 and AC6 are proven on the live host and AC7 by the deploy's own output, which the owner judges, since no gate reaches the server. V3 sees the configuration Kamal would deploy, not what Docker ends up running, which S11 reads. V5 and S9 run the demo environment locally, so they see the seeds, the gems and Mailbin load, not the image; S11's first boot is where the image is proven, and its boot time is the one that counts against `deploy_timeout`. V8 reads the `Gemfile`'s groups the way `BUNDLE_WITHOUT` does, not the built image; S11's build is the first image without the test gems, and production first runs one at its next `bin/kamal deploy` after the merge, where `/up` answering is the owner's check. Demo adds a second Puma and its queue beside production on the same server, and only `docker stats` after S11 shows what that costs.

## Open questions

None.

## Settled

- ::Q1:: Which mail catcher: Mailbin, letter_opener_web or Mailpit? Mailbin, in demo and in development, per the owner on the plan thread.
- ::Q2:: The production image installs the `test` group; trim it in a separate issue or here? Here, per the owner on the plan thread: `BUNDLE_WITHOUT="development:test"`, with FactoryBot and Faker kept for demo through a `demo` group.
- ::Q3:: Should `spec/` leave the image too? Yes, here, per the owner in the session: `.dockerignore` excludes `/spec/*` and re-admits `spec/factories`, which demo's seeds need.
- ::Q4:: Should demo mail reach any address a visitor types? No, per the owner in the session: an interceptor drops every recipient outside `example.com`.
