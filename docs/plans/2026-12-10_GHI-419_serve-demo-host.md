> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: serve the sample data on a demo host (#419)

## Approach

**A `demo` Rails environment built on production's.** `config/environments/demo.rb` (new) opens with `require_relative "production"` and overrides only what has to differ, the shape Fizzy's staging and beta environments take: `config.hosts` and the mailer's `default_url_options` name `demo.groupifico.com`, mail goes to the catcher, and `config.x.file_feedback` is off. Requiring rather than copying keeps every production setting, `consider_all_requests_local = false` among them, so an error shows the generic page (AC3) and a later production change reaches demo without a second edit. `config/database.yml`, `config/cable.yml`, `config/cache.yml`, `config/queue.yml` and `config/recurring.yml` each gain a `demo` key pointing at production's block through a YAML anchor.

**Its own credentials.** `config/credentials/demo.yml.enc` (new) holds a `secret_key_base` and nothing else, so neither the MailPace token nor the feedback token can reach demo (N5). Its key, `config/credentials/demo.key`, is what demo's `RAILS_MASTER_KEY` carries. `.gitignore` ignores `/config/*.key` but not `/config/credentials/*.key`, which `.dockerignore` already does, so `.gitignore` gains that line before the key exists. The key is created in this worktree, which is removed after the merge, so it is copied into the main checkout's `config/credentials/` (new) at once and kept in the owner's password manager, since `.kamal/secrets.demo` (new) reads it from whichever checkout deploys.

**Seeding opens for demo alone.** FactoryBot, Faker and `spec/factories` are already in the production image, since the `Dockerfile` drops only the `development` group and `.dockerignore` keeps `spec/`. What stops demo is that `Bundler.require(*Rails.groups)` never loads them outside development and test, and that `db/seeds.rb` returns early unless `Rails.env.local?`. So `factory_bot_rails` and `faker` join a `demo` group in the `Gemfile`, and the seeds guard admits `Rails.env.demo?`, its WHY comment corrected to say the gems are installed but not loaded. `db:prepare` in `bin/docker-entrypoint` then seeds demo's first boot, and a `reseed` alias in the destination runs `bin/rails db:seed:replant`, which undoes whatever visitors changed (AC4).

**The first boot seeds before Puma answers**, and Kamal's `deploy_timeout` defaults to 30 seconds; a fresh development database took 7.9 seconds to prepare and seed here. A timed-out boot is stopped mid-seed, the seeds' one transaction rolls back, and the retry finds a database that exists and seeds nothing. So the destination sets `deploy_timeout: 120`, and should a first boot still come up empty, the `reseed` alias is the fallback.

**The mail catcher is Mailbin, in demo and in development**, per Q1: a mounted engine built on importmap and Turbo, which this app already runs, in the `Gemfile`'s `development` and `demo` groups and mounted at `/mailbin` in those two environments only. Demo writes each mail to `storage/mailbin` on its volume, so mail survives a redeploy, and a visitor asks for a sign-in link for a sample address, such as `owner.one@example.com`, and opens it from there (AC5). Development keeps Mailbin's default, `tmp/mailbin`, and gains the mail it silently drops today, since it sets no delivery method and SMTP on localhost answers nothing; `AGENTS.md`'s "Development delivers no mail" line changes to say where it lands, and its minted sign-in links keep working. Test keeps `:test`. The gem is added under `mise exec --`, per `.agents/dependencies.md`.

**A Kamal destination with its own everything.** `config/deploy.demo.yml` (new) overrides the service (`groupifico-demo`), the image (`izkreny/groupifico-demo`), the volume (`groupifico_demo_storage`), the proxy host, `RAILS_ENV` and `deploy_timeout`, and `.kamal/secrets.demo` supplies the registry password and the demo key. Kamal 2.12.0 deep-merges a destination over `config/deploy.yml`, so demo would inherit the `litestream` accessory, mounting production's volume and replicating to production's bucket. That accessory moves under an ERB guard on `ENV["KAMAL_DESTINATION"]`, which Kamal sets before it reads the file, the guard Fizzy's `config/deploy.yml` puts around an accessory only some destinations run. `.kamal/hooks/post-deploy` passes the destination per N8, so a demo deploy rekeys demo's members, not production's (AC7).

`spec/config/deploy_spec.rb` (new) loads both merged configurations through `Kamal::Configuration.create_from` and asserts demo's overrides, demo's lack of accessories, and production's unchanged service, volume and `litestream` accessory. It sets `KAMAL_SERVER`, which CI does not, and restores `KAMAL_DESTINATION`, which `create_from` overwrites. `docs/DEMO.md` (new) says how to deploy, reseed and read mail.

## Steps

- ::S1:: Owner step: A and AAAA records for `demo.groupifico.com` pointing at the production server, set up as production's records are (N6)
- ::S2:: Add `/config/credentials/*.key` to `.gitignore`; then owner step, in this worktree: `bin/rails credentials:edit --environment demo`, saving the generated `secret_key_base` and nothing else, copying `config/credentials/demo.key` into the main checkout's `config/credentials/` (new), and storing it in the password manager
- ::S3:: Write `config/environments/demo.rb` (new) and add the `demo` key to `config/database.yml`, `config/cable.yml`, `config/cache.yml`, `config/queue.yml` and `config/recurring.yml`
- ::S4:: Add the `demo` group to `factory_bot_rails` and `faker` in the `Gemfile`, and open the seeds guard in `db/seeds.rb` to `Rails.env.demo?`
- ::S5:: Add `mailbin` in the `development` and `demo` groups, deliver both environments' mail with it, demo's into `storage/mailbin`, mount it at `/mailbin` in those two environments only, and rewrite `AGENTS.md`'s "Development delivers no mail" line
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
- ::V6:: `git check-ignore -q config/credentials/demo.key` exits 0, having been seen to exit 1 before the `.gitignore` line
- ::V7:: `bin/ci` passes, browser suite included

AC1 to AC3, AC5 and AC6 are proven on the live host and AC7 by the deploy's own output, which the owner judges, since no gate reaches the server. V3 sees the configuration Kamal would deploy, not what Docker ends up running, which S11 reads. V5 and S9 run the demo environment locally, so they see the seeds, the gems and Mailbin load, not the image; S11's first boot is where the image is proven, and its boot time is the one that counts against `deploy_timeout`. Demo adds a second Puma and its queue beside production on the same server, and only `docker stats` after S11 shows what that costs.

## Open questions

- ::Q2:: The production image installs the `test` group, Capybara and RSpec included, because the `Dockerfile` drops only `development`; this plan relies on that for FactoryBot and Faker but does not change it. Recommendation: a separate issue, since trimming the image changes production and this branch should not.

## Settled

- ::Q1:: Which mail catcher: Mailbin, letter_opener_web or Mailpit? Mailbin, in demo and in development, per the owner on the plan thread.
