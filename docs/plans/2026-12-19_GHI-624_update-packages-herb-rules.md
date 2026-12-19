> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: update packages and catch up herb's rules (#624)

## Approach

The round follows *The update order* in `.agents/dependencies.md`, and every Ruby and Node command on this branch runs as `mise exec -- <command>`. The inventory, taken on 2026-12-19, finds the following:

- **Toolchain.** Ruby 4.0.10 and the Node 26 major are current, and Node 27 does not start until 2027-04-22. RubyGems and Bundler are both behind, at 4.1.1 against 4.1.2.
- **npm packages.** `@herb-tools/linter` 0.11.3 is the latest release, and `npm audit` finds nothing.
- **Other dependencies.** Every GitHub Action, daisyUI 5.8.3 and the three followed skills (gh-solo 6.1.0, `action-policy-guru` 1.0.1, `rails-style` 1.0.0) are at their newest tags. The Litestream image is behind, at 0.5.19 against 0.5.21. `bundle outdated` lists the gems named below.

The round stops first on the owner's installs of RubyGems 4.1.2 and Bundler 4.1.2 under Ruby 4.0.10, per step 2 of *The update order*.

A new RuboCop or Herb offense, or a suite failure that is not a mechanical spec adaptation, stops the round for the owner rather than being suppressed or worked around, per the linting rules in `AGENTS.md`.

## AC1, the gems

- **Bundler 4.1.2** goes into the lockfile in its own commit, before any gem moves.
- **The minor and patch gems** move in one `--conservative` commit: `action_policy` 0.7.9, `action_text-trix` 2.1.21, `bigdecimal` 4.1.4, `bootsnap` 1.27.0, `crass` 1.0.10, `date` 3.7.1, `debug` 1.12.0, `drb` 2.3.0, `erb` 6.1.0, `image_processing` 2.3.1, `io-console` 0.9.6, `json` 3.3.1, `msgpack` 1.8.8, `net-sftp` 4.2.1, `puma` 8.2.0, `rbs` 4.3.0, `reline` 0.8.0, `rexml` 3.4.8, `stringio` 3.2.3, `tailwindcss-ruby` 4.3.5, `thruster` 0.1.29 and `uri` 1.1.4.
  - `action_policy` 0.7.9 reverts the initializer-order change 0.7.8 made.
  - `date` 3.7 starts warning on lenient RFC 3339 separators, so any new deprecation in the suite's output is read before the commit.
  - `puma` 8.2.0 adds no default that reaches an option `config/puma.rb` sets.
- **`state_machines-activerecord` 0.305.0** moves in its own commit, per the minor-is-major rule for the `state_machines` gems. Both of its changes touch the enum integration that `Member::Statuses` uses: the integration's options become settable, and enum predicates are detected on Rails edge. It still requires `state_machines (>= 0.306.0)`, which the lock already carries. The member status specs are the guard.
- **`net-imap` 0.7.0** moves in its own commit. It is a 0.x minor with breaking entries, which drop `Net::IMAP::Authenticators` and two deprecated parser options. It arrives only through `mail`, and nothing in the app or its config calls IMAP or Action Mailbox.
- **`webmock` 5.1.1** moves in its own commit. 5.0 tells underscore header names apart from hyphenated ones, but every stub and every `with(headers:)` in `spec/` names hyphenated headers.
- **`hashdiff` 2.0.0** follows in the next commit, since only `webmock` 5.1.1 admits it. Its one breaking change is how an array replacement is reported, which reaches webmock's failure messages and nothing else.
- **`kamal` 2.13.0** moves in its own commit.
  - It refuses a config with an accessory port that has no bind address, and neither `config/deploy.yml` nor `config/deploy.production.yml` publishes one.
  - It requires kamal-proxy v0.10.5, so the first deploy after the merge stops until the proxy is rebooted. That is the hand-over below.
- **`net-ssh` 8.3.0** moves in its own commit, since `kamal` 2.13.0 admits `>= 7.3, < 9.0`. `.agents/dependencies.md` drops it from *Gems held below their latest release* in the same commit.
  - The breaking changes in 8.0 and 8.1 drop deprecated options and change how RSA keys are offered, how unsupported `Match` conditions are treated, and when a prompt is shown without a TTY. Kamal passes none of the removed options.
  - The deploy after the merge is the only thing that exercises it, and the commit reverts alone.
- **Deliberately left**, each held upstream: `diff-lcs` by `rspec`'s `< 2.0` and `marcel` by `activestorage`'s `~> 1.0`, per *Gems held below their latest release*, and `prism` by `ruby-lsp` 0.26.11's `< 2.0`, the newest stable `ruby-lsp`.

## AC1, the Litestream image

The tag moves from 0.5.19 to 0.5.21 in `config/deploy.production.yml` and at both places `docs/BACKUP.md` names it, in its own commit. Neither release renames or removes a key that `config/litestream.yml` uses. 0.5.21 changes how the S3 region is resolved, but the config sets an explicit endpoint and `region: auto`, so that change does not reach it.

## AC2, Herb's rules

`node_modules/.bin/herb-lint --upgrade` raises `.herb.yml`'s `version:` from 0.11.1 to 0.11.3. The one rule that arrives with it, `erb-no-trailing-comment`, has no offenses in the app, so the upgrade enables it without writing an entry.

AC2 asks for a decision with a comment saying why, so `.herb.yml` gains an explicit entry that enables the rule. The comment gives the reason: under Erubi, a Ruby comment that runs to `%>` comments out the code compiled after the tag, which either raises a `SyntaxError` or silently drops the rest of the template.

The file's header comment changes in the same commit. It says `--upgrade` disables every new rule and is a Dependabot-only step, and both are wrong: the upgrade enables a rule that has no offenses, and the step belongs to every round. The reworded comment points at *The update order* in `.agents/dependencies.md`, which owns the step.

## AC3 and AC4, the update order

- **AC3.** Step 7 of *The update order* gains the Herb step: a `@herb-tools/linter` bump runs `mise exec -- node_modules/.bin/herb-lint --upgrade` and decides each newly arrived rule in `.herb.yml`, with a comment saying why.
- **AC4.** A new section says what the agent does once an update round's pull request merges. It hands the owner the deploy commands to run inside the session, each typed with a leading `!`:
  - `bin/kamal deploy -d production`
  - `bin/kamal accessory reboot litestream -d production`, where the round moved the Litestream image
  - any upgrade step that the round's Kamal release notes name before a deploy
- **A deviation from the issue's wording.** AC4 names the commands bare, but `config/deploy.yml` sets `require_destination: true`, so each is written with `-d production`, as step 10 already writes them.

## Changelog impact

- **`tailwindcss-ruby` 4.3.5** bundles Tailwind CSS 4.3.5. Its entries are fixes only: `color-mix(…)` without an interpolation method, stray HTML comment markers between rules, canonicalisation speed and wasm loading. `grep -rn 'color-mix' app/assets app/views` finds nothing. The compiled stylesheet is built on `main` and on the branch, and the two are compared, which shows whether the output moved at all.
- **`action_text-trix` 2.1.21** ships JavaScript and CSS, including the sanitiser fixes in 2.1.20. The app uses no Action Text: `grep -rnE 'has_rich_text|rich_text_area|trix' app config Gemfile package.json` finds only two prose comments in views. It is in the lockfile only because `rails/all` requires `actiontext`, so it reaches no view.
- daisyUI does not move.

## After the merge

This round's hand-over, per AC4, is the following:

- Pause both uptime checks as `docs/UPTIME.md` describes, since the proxy reboot takes the app down briefly and the proxy serves every app on the host.
- Run `bin/kamal proxy reboot -d production`.
- Run `bin/kamal deploy -d production`. The first build uses a new, empty builder cache, because kamal 2.13.0 names builders after the registry account.
- Run `bin/kamal accessory reboot litestream -d production`.
- Resume both checks.

## Steps

- ::S1:: Confirm the owner's installs: `mise exec ruby@4.0.10 -- gem --version` prints 4.1.2, and `mise exec ruby@4.0.10 -- gem list --exact bundler` lists 4.1.2. If either is missing, stop and name what is missing.
- ::S2:: Run `mise exec -- bundle update --bundler=4.1.2` in its own commit.
- ::S3:: Run `mise exec -- bundle update --conservative` on the minor and patch gems named in *AC1, the gems*, in one commit, after reading the suite's output for new deprecations.
- ::S4:: Run `mise exec -- bundle update --conservative state_machines-activerecord` in its own commit, with the member status specs green.
- ::S5:: Run `mise exec -- bundle update --conservative net-imap` in its own commit.
- ::S6:: Run `mise exec -- bundle update --conservative webmock` in its own commit, then `mise exec -- bundle update --conservative hashdiff` in the next, with the WebMock specs green after each.
- ::S7:: Run `mise exec -- bundle update --conservative kamal` in its own commit.
- ::S8:: Run `mise exec -- bundle update --conservative net-ssh` and drop `net-ssh` from *Gems held below their latest release* in `.agents/dependencies.md`, in one commit.
- ::S9:: Move the Litestream tag to 0.5.21 in `config/deploy.production.yml` and `docs/BACKUP.md`, in one commit.
- ::S10:: Run `mise exec -- node_modules/.bin/herb-lint --upgrade`, add the `erb-no-trailing-comment` entry and reword the header comment in `.herb.yml`, in one commit.
- ::S11:: Add the Herb step to step 7 of *The update order* and add the after-merge section to `.agents/dependencies.md`, in one commit.
- ::S12:: Build the stylesheet with `mise exec -- bin/rails tailwindcss:build` on `main` and on the branch, and compare the two outputs. Name any difference on the pull request.
- ::S13:: Check the `Gemfile.lock` diff against `main` by eye: only the gems named here and the Bundler lines moved. If `--conservative` refuses a gem or drags in one that is not named, update this plan's lists on the pull request and say so there.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-19_GHI-624_update-packages-herb-rules.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore scripts/capture.mjs docs/plans/2026-12-19_GHI-624_update-packages-herb-rules.md .agents/dependencies.md docs/BACKUP.md` exits 0
- ::V3:: A scratchpad script exits 0 when `Gemfile.lock` carries `BUNDLED WITH` 4.1.2 and every version named in *AC1, the gems*. It is seen to exit 1 against `main` (AC1).
- ::V4:: `test "$(mise exec -- bundle outdated --parseable | grep . | cut -d' ' -f1 | sort | tr '\n' ' ')" = 'diff-lcs marcel prism '` exits 0. It is seen to exit 1 against `main` (AC1).
- ::V5:: `test "$(cat config/deploy.production.yml docs/BACKUP.md | grep -o 'litestream/litestream:0\.5\.21' | wc -l)" -eq 3 && ! grep -rq 'litestream/litestream:0\.5\.19' config docs/BACKUP.md` exits 0. It is seen to exit 1 against `main` (AC1).
- ::V6:: A scratchpad script exits 0 when `.herb.yml`'s `version:` is 0.11.3 and `.herb.yml` names `erb-no-trailing-comment`. The script also writes `<p><%= Time.current # a trailing comment %></p>` into a throwaway template under `app/views`, lints it, removes it, and requires `erb-no-trailing-comment` in the linter's output. It is seen to exit 1 against `main`, where the rule is off (AC2).
- ::V7:: `grep -q 'herb-lint --upgrade' .agents/dependencies.md && grep -q 'accessory reboot litestream -d production' .agents/dependencies.md && grep -q '`!`' .agents/dependencies.md && ! grep -q '^- \*\*`net-ssh`\*\*' .agents/dependencies.md` exits 0. It is seen to exit 1 against `main` (AC3, AC4).
- ::V8:: The member status specs, `mise exec -- bin/rspec spec/models/member_spec.rb spec/models/member/status_change_spec.rb`, and the WebMock specs, `mise exec -- bin/rspec spec/lib/mailpace_delivery_spec.rb spec/jobs/feedback/file_issue_job_spec.rb spec/models/feedback/filing_spec.rb`, pass after S4 and S6. These are existing specs, run as regression guards.
- ::V9:: `capped -e mise exec -- bin/ci` passes, browser suite included, on whichever group `capped status` names free (AC5).

AC3 and AC4 are READ criteria that a file read settles; V7 proves only that the words are present. No gate here deploys or opens an SSH connection, so `kamal` 2.13.0, `net-ssh` 8.3.0, the proxy reboot and the Litestream 0.5.21 image are proved only by the hand-over under *After the merge*. After that hand-over, `bin/kamal accessory details litestream -d production` should show 0.5.21. No gate builds the Docker image either.

## Open questions

None.

## Settled

None yet.
