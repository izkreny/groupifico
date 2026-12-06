> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: update state_machines and record the milestone rule (#591)

## Approach

Both upstream blockers are released: `state_machines` 0.306.0 carries state-machines/state_machines#193 and `state_machines-activerecord` 0.304.1 carries state-machines/state_machines-activerecord#153, so the `blocked` label is off. The round follows *The update order* in `.agents/dependencies.md`, and every Ruby and Node command on this branch runs as `mise exec -- <command>`. Nothing in the toolchain moves: Ruby 4.0.10, RubyGems 4.1.1, Bundler 4.1.1 and Node 26.14.0 are each the latest on 2026-12-06, every GitHub Action is on its newest major, daisyUI is at 5.8.3, and the followed skills are at their newest tags (gh-solo 6.1.0, `action-policy-guru` 1.0.1, `rails-style` 1.0.0).

A new RuboCop or Herb offense, or a browser-suite failure that is not a mechanical spec adaptation, stops the round for the owner rather than being suppressed or worked around, per the linting rules in `AGENTS.md`.

## AC1 and AC2, the state_machines pair

- `state_machines` 0.306.0 moves first, in a commit of its own. Its one change adds the hook integrations use to claim a predicate the owner class already has.
- `state_machines-activerecord` 0.304.1 follows in the next commit, since it requires `state_machines (>= 0.306.0)`. Besides claiming the enum predicates through the hook, it guards state writers in subclasses and for machines owned by an abstract class, and reads the schema in that abstract case. `Member` owns its machine directly through `Member::Statuses`, so none of those reaches it; the member status transition specs are the guard, not this reading.
- Today `bin/rails runner 'Member'` prints four `is already defined` warnings, one per enum predicate (`invited?`, `active?`, `paused?`, `inactive?`), and so does a run of `spec/models/member_spec.rb` with `spec/models/member/status_change_spec.rb`. After the pair moves, both print none.
- ADR 0008 lists the warning among the accepted costs. It stays as written, since it records what was decided on 2026-11-21.

## AC3, the rest of the inventory

- One `--conservative` commit takes the minor and patch gems: `crass` 1.0.9, `globalid` 1.5.0, `image_processing` 2.3.0, `rexml` 3.4.5, `webmock` 4.3.0 and `websocket-driver` 0.9.2. `image_processing` 2.3.0 hardens `#apply` against operation names from user input and changes `valid_image?`; the app calls neither, and Active Storage is its only caller.
- `cuprite` 1.0 and `ferrum` 1.0 move together, in one commit, as the owner asked on the issue. Neither can move alone, since `cuprite` 1.0 requires `ferrum (~> 1.0)`, so the pull request names that as a deviation from one commit per major.
- `spec/support/cuprite.rb` passes `browser_path`, `window_size`, `process_timeout` and `browser_options`, none of which 0.22 or 1.0 removes. In 0.22 `driver.browser` became a plain `Ferrum::Browser` whose `page` is the first window, which the `browser.page.command` calls in `spec/support/colour_scheme_helper.rb`, `spec/support/filter_sheet_helper.rb`, `spec/system/members_list_spec.rb` and `spec/system/member_detail_spec.rb` read; no spec opens a second window. `Capybara::Cuprite::Browser` is gone, so the comment in `spec/support/axe.rb` that names it is reworded in the same commit.
- So the browser suite decides. Green, or red only where a spec needs a mechanical adaptation, and both move. Red for anything else, and the commit is reverted, both gems are named on the pull request as deliberately left with that failure as the reason, and V5's expected set gains them.
- `@herb-tools/linter` 0.11.3 moves in a commit of its own. It adds no rule, so `.herb.yml`'s `version:` stays at 0.11.1, as it did when #466 took 0.11.2; it fixes existing rules, `erb-no-unsafe-script-interpolation` among them, so `herb-lint` runs before the commit.
- The Litestream image moves from 0.5.18 to 0.5.19 in `config/deploy.yml` and both lines of `docs/BACKUP.md`, in a commit of its own. Its notes rename no configuration key; it starts warning about keys it does not recognise.
- Deliberately left, each held upstream: `diff-lcs` and `marcel` per *Gems held below their latest release* in `.agents/dependencies.md`, `net-ssh` by `kamal` 2.12.0's `net-ssh (~> 7.3)`, and `prism` by `ruby-lsp` 0.26.11's `prism (>= 1.2, < 2.0)`. Both holders are at their latest release.

## Changelog impact

No package in the round ships markup or CSS, so the check in `.agents/dependencies.md` has nothing to list.

## AC4, the milestone rule

A section in `.agents/gh-solo.md` states that every issue except an epic carries a milestone, that an epic never carries one because it is a context container rather than a release, and that `BACKLOG` is the milestone when no other fits. It says this overrides the tracker skill's advice to milestone the epic too.

## Steps

- ::S1:: `mise exec -- bundle update --conservative state_machines` in its own commit, then `mise exec -- bundle update --conservative state_machines-activerecord` in the next, each after its release notes, with the member status transition specs green after each
- ::S2:: `mise exec -- bundle update --conservative crass globalid image_processing rexml webmock websocket-driver`, in one commit
- ::S3:: `mise exec -- bundle update --conservative cuprite ferrum`, the `spec/support/axe.rb` comment reworded, `mise exec -- bin/rails tailwindcss:build` and the browser suite, in one commit, then keep it or revert it per *AC3, the rest of the inventory*
- ::S4:: `mise exec -- npm install --save-exact @herb-tools/linter@0.11.3` and `mise exec -- npm audit fix`, then `mise exec -- node_modules/.bin/herb-lint --ignore-disable-comments`, the ERB step `bin/ci` runs, in one commit
- ::S5:: Move the Litestream tag to 0.5.19 in `config/deploy.yml` and `docs/BACKUP.md`, in one commit
- ::S6:: Add the milestone section to `.agents/gh-solo.md`, in one commit
- ::S7:: Check the `Gemfile.lock` diff against `main` by eye: only the gems named here moved
- ::S8:: If `--conservative` refuses a gem or drags in one that is not named, update this plan's lists on the pull request and say so there

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-591_update-state-machines.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore scripts/capture.mjs docs/plans/2026-12-06_GHI-591_update-state-machines.md .agents/gh-solo.md docs/BACKUP.md` exits 0
- ::V3:: `for g in 'state_machines (0\.306\.0)' 'state_machines-activerecord (0\.304\.1)'; do grep -q "^    $g\$" Gemfile.lock || exit 1; done` exits 0; seen to exit 1 against `main` (AC1)
- ::V4:: A scratchpad script that runs `mise exec -- bin/rails runner 'Member'` and `mise exec -- bin/rspec spec/models/member_spec.rb spec/models/member/status_change_spec.rb`, and exits 0 only when neither output contains `is already defined` and the spec run reports `0 failures`; seen to exit 1 against `main`, where each prints four (AC2)
- ::V5:: `test "$(mise exec -- bundle outdated --parseable | grep . | cut -d' ' -f1 | sort | tr '\n' ' ')" = 'diff-lcs marcel net-ssh prism '` exits 0; seen to exit 1 against `main` (AC3)
- ::V6:: `grep -q '"@herb-tools/linter": "0\.11\.3"' package.json && test "$(cat config/deploy.yml docs/BACKUP.md | grep -o 'litestream/litestream:0\.5\.19' | wc -l)" -eq 3 && ! grep -rq 'litestream/litestream:0\.5\.18' config docs/BACKUP.md` exits 0; seen to exit 1 against `main` (AC3)
- ::V7:: `grep -q 'BACKLOG' .agents/gh-solo.md && grep -qi 'epic' .agents/gh-solo.md` exits 0; seen to exit 1 against `main` (AC4)
- ::V8:: `capped -p mise exec -- bin/ci` passes, browser suite included (AC5)

AC4 is a READ criterion a file read settles, and V7 only proves the words are present. No gate builds the Docker image, and nothing here runs the new Litestream image: after the merge the owner runs `bin/kamal accessory reboot litestream`, and `bin/kamal accessory details litestream` showing 0.5.19, with no unrecognised-key warning in `bin/kamal accessory logs litestream`, is what proves that move. Cuprite 1.0 is gated only by the local browser suite, which reports nowhere.

## Open questions

- ::Q1:: Whether `net-ssh` and `prism` join *Gems held below their latest release* in `.agents/dependencies.md`. Assumed not: the issue asks only that the pull request names them, and both may move with their holders' next release.

## Settled

None yet.
