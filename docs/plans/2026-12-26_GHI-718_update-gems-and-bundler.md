> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: update gems and bundler (#718)

## Approach

The round follows *The update order* in `.agents/dependencies.md`, and every Ruby and Node command on this branch runs as `mise exec -- <command>`. The inventory, taken on 2026-12-26, finds the following:

- **Toolchain.** RubyGems and Bundler were behind, at 4.1.2 against 4.1.4, and the owner has installed both. Node 26 is current, and Node 27 does not start until 2027-04-22. Ruby stays at 4.0.10, per N2 of the issue.
- **npm packages.** `npm outdated` and `npm audit` find nothing, and `.herb.yml` already names the installed `@herb-tools/linter` 0.11.3.
- **Other dependencies.** Every GitHub Action, daisyUI 5.8.3, Litestream 0.5.21 and the three followed skills are at their newest tags. No importmap pin carries an npm version.
- **Gems.** `bundle outdated` lists the gems named below. A `bundle lock --conservative` run on a copy of the lockfile moves those gems and nothing else.

The security gems and the uneventful ones go first. Each gem that can change how the suite behaves then gets a commit of its own, so it can be left at its old version without holding back the audit fix. A new RuboCop offense, or a suite failure that is not a mechanical spec adaptation, stops the round for the owner.

## The gems

- **Bundler 4.1.4** goes into the lockfile in its own commit, before any gem moves.
- **The security releases** move in one commit:
  - `bootsnap` 1.27.1 and `rdoc` 8.2.0 close the three advisories that fail `bin/bundler-audit`. `bootsnap` now ignores a cache entry owned by anyone but the current user, root or the source file's owner. The `Dockerfile` copies the precompiled cache with `--chown=rails:rails` and runs as that user, so the image's cache stays trusted.
  - `puma` 8.2.1 and `nokogiri` 1.19.8 are security releases too, which the advisory database does not list yet. `puma` stops a client that streams tiny chunks from holding up other connections, and `nokogiri` fixes several parser flaws.
- **The minor and patch gems** move in one commit: `csv` 3.4.0, `debug` 1.13.3, `drb` 2.3.2, `hashdiff` 2.0.1, `image_processing` 2.3.3, `json` 3.3.2, `net-ssh` 8.3.1, `nio4r` 2.8.1, `rbs` 4.4.0, `regexp_parser` 2.14.0, `rexml` 3.5.3, `sqlite3` 2.11.0, `tailwindcss-rails` 4.7.1 and `thruster` 0.1.30.
  - `sqlite3` 2.11.0 bundles SQLite 3.55.0, which refuses some schema changes while another statement on the same connection is unfinished.
  - `thruster` 0.1.30 caches fewer responses: none for a range request, and none for a partial response.
  - `csv` 3.4.0 fixes `CSV.filter` and `CSV::Table`. `app/models/member/import.rb` uses only `CSV.new`.
- **`state_machines` 0.306.1** moves in its own commit. The rule in `.agents/dependencies.md` names minors, and this is a patch, but it changes how an event collection reads the stored value, so it is treated like one. The member status specs are the guard.
- **`rspec-rails` 8.1.2** moves in its own commit. 8.1.1 wraps every example in the Rails executor when `executor_around_test_case` is on, and `load_defaults 8.1` turns it on here. That changes when `Current` is reset around an example. It also fixes negated mail, job and broadcast matchers that passed when several were sent, so a spec that was wrongly green can turn red.
- **`webmock` 6.0.0** moves in its own commit, per N1 of the issue. It enables itself as soon as `webmock/rspec` is required, and `spec/rails_helper.rb` requires it after the app has loaded. It also decompresses stubbed gzip responses, and no spec stubs one.
- **Deliberately left**, each held upstream per *Gems held below their latest release*: `diff-lcs`, `marcel` and `prism`.

## Changelog impact

No package that ships markup or CSS moves. `tailwindcss-rails` 4.7.1 changes only a scaffold template, and `tailwindcss-ruby`, which carries the Tailwind CSS build, stays where it is.

## After the merge

The owner runs `bin/kamal deploy -d production`. Neither Kamal nor the Litestream image moves, so nothing else is needed.

## Steps

- ::S1:: Confirm the owner's installs: `mise exec ruby@4.0.10 -- gem --version` prints 4.1.4, and `bundler-4.1.4.gem` is in that Ruby's gem cache.
- ::S2:: Run `mise exec -- bundle update --bundler=4.1.4` in its own commit.
- ::S3:: Run `mise exec -- bundle update --conservative` on the security releases in one commit, with `bin/bundler-audit` green.
- ::S4:: Run `mise exec -- bundle update --conservative` on the minor and patch gems in one commit.
- ::S5:: Run `mise exec -- bundle update --conservative state_machines` in its own commit, with the member status specs green.
- ::S6:: Run `mise exec -- bundle update --conservative rspec-rails` in its own commit, with the suite outside `spec/system` green.
- ::S7:: Run `mise exec -- bundle update --conservative webmock` in its own commit, with the WebMock specs green.
- ::S8:: Check the `Gemfile.lock` diff against `main` by eye: only the gems named here and the Bundler lines moved.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-26_GHI-718_update-gems-and-bundler.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-26_GHI-718_update-gems-and-bundler.md` exits 0
- ::V3:: `mise exec -- bin/bundler-audit` exits 0. It is seen to exit 1 against `main` (AC1).
- ::V4:: `grep -A1 '^BUNDLED WITH' Gemfile.lock | grep -q '4\.1\.4' && grep -q '^  bundler (4\.1\.4) sha256=' Gemfile.lock` exits 0. It is seen to exit 1 against `main` (AC2).
- ::V5:: `test "$(mise exec -- bundle outdated --parseable | grep . | cut -d' ' -f1 | sort | tr '\n' ' ')" = 'diff-lcs marcel prism '` exits 0. It is seen to exit 1 against `main` (AC3).
- ::V6:: `capped -p mise exec -- bin/ci` passes, browser suite included, on whichever group `capped status` names free (AC4).

No gate builds the Docker image or deploys. So `thruster`, `net-ssh`, the trust `bootsnap` puts in the image's cache, and `puma` behind the proxy are proved only by the deploy after the merge.

## Open questions

None.

## Settled

None yet.
