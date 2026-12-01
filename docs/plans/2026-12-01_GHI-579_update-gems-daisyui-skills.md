> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: update gems, daisyui and followed skills (#579)

## Approach

The round follows *The update order* in `.agents/dependencies.md`, and every Ruby command on this branch runs as `mise exec -- <command>`. It stops first on the owner's installs from N3: RubyGems 4.1.1 and Bundler 4.1.1 under Ruby 4.0.10, and the `action-policy-guru` skill. Both are still the latest releases on 2026-12-01.

The settings block in `.agents/gh-solo.md` lands before any gem moves, because every gh-solo gate after it reads the commit types, and without the block they fall back to a set that lacks `build`, the type this branch carries. Then the toolchain moves, then the gems, then daisyUI, then the skill work. A new RuboCop offense under `NewCops: enable`, or a browser-suite failure that is not a mechanical spec adaptation, stops the round for the owner rather than being suppressed or worked around, per the linting rules in `AGENTS.md`.

## AC3, the three majors

- `webmock` 4.0.0 moves in a commit of its own. Its one breaking change is Ruby 3.0 and `crack` 0.4.6 as minimums, against Ruby 4.0.10 and `crack` 1.0.1 here. Its fixes make a stub that did nothing raise at declaration, stop a non-JSON body matching a hash pattern, and stream real requests. Every `stub_request` in `spec/lib/mailpace_delivery_spec.rb`, `spec/models/feedback/filing_spec.rb` and `spec/jobs/feedback/file_issue_job_spec.rb` passes arguments or a lone block, raises exception classes rather than `:timeout`, and matches bodies with a block or a string, and `spec/rails_helper.rb` allows only localhost. The specs, not this reading, are the gate.
- `ferrum` 0.21.0 and `cuprite` 0.21 move together, in one commit. AC3 asks for a commit each, but neither can move alone: `cuprite` 0.20.1 requires `ferrum (~> 0.20.1)` and `cuprite` 0.21 requires `ferrum (~> 0.21.0)`. The pull request names this as a deviation.
- `ferrum` 0.21 returns `nil` from commands without a result, runs every script under its new JS API, and changes click offsets and timeouts. `cuprite` 0.21 fills text and number fields with real key presses and stops `send_keys` clicking first. `spec/support/cuprite.rb` passes no option either changelog touches. Two uses stay unverified by reading: the `mouse.move(...).down` chains in `spec/support/pointer_helper.rb`, and the values the helpers under `spec/support/` return from scripts.
- So the browser suite decides. Green, or red only where a spec needs a mechanical adaptation, and both move. Red for anything else, and the commit is reverted, both gems are named on the pull request as deliberately left with that failure as the reason, and V5's expected set gains them.

## The other gems

- One `--conservative` commit takes `addressable` 2.10.0, `factory_bot` 6.7.0, `hashdiff` 1.3.0, `image_processing` 2.2.2, `json` 3.2.0, `net-sftp` 4.2.0, `public_suffix` 7.1.0, `puma` 8.1.4, `rubocop` 1.93.0, `rubocop-ast` 1.54.0 and `rubocop-rspec` 3.11.0. `net-sftp` 4.2.0 requires `net-ssh (>= 5.0.0, < 9.0.0)`, so it moves without `net-ssh`, which N1 holds.
- `websocket-extensions` 0.3.0 is a 0.x minor, so it moves in a commit of its own. Its one change refuses to serialize a parameter value outside RFC 6455's `token` grammar.
- `websocket-driver` 0.9.1 moves in the commit after it. Its one change stops buffering incoming data after a socket has failed or closed.

## Changelog impact

daisyUI is the only package in the round that ships CSS. Its changelog between 5.8.2 and 5.8.3 has one entry:

- 5.8.3: `radial-progress` prints its ring instead of dropping it with the page backgrounds. `grep -rln 'radial-progress' app --include=*.erb --include=*.rb --include=*.css --include=*.js` finds nothing, so it reaches no view, and no spec covers a change.

## The followed skills

- gh-solo 6.1.0 reads keys only from one fenced `json` block in `.agents/gh-solo.md`, per N4. The block sets `commit_types` and nothing else, since AC9 asks for nothing else and every other key's default already holds here.
- The `action-policy-guru` 1.0.1 rule that bears here is never pointing `describe_rule` at an alias, per N5. It goes into `.agents/testing.md` next to the policy-spec rules.
- The same skill observes, on Action Policy 0.7.7, that within one class declaration order decides between a rule method and an alias of the same name. The repository is on 0.7.8, so a runner check confirms it there before the spec comments say so.
- `rails-style` 1.0.0 has no change since its tag, per N6, so its entry is the recorded baseline only.
- Every other skill with a tag in the same source is named nowhere in the repository's instruction files, so the inventory covers exactly these three.

## Steps

- ::S1:: Confirm the owner's installs: `mise exec ruby@4.0.10 -- gem --version` prints 4.1.1, `mise exec ruby@4.0.10 -- gem list --exact bundler` lists 4.1.1, and the `action-policy-guru` skill is among the session's skills. Stop and name what is missing otherwise
- ::S2:: Add the settings block to `.agents/gh-solo.md` with `commit_types` set to `build`, `docs`, `feat`, `fix`, `refactor` and `test`, and reword its opening to say its prose sets conventions and only the block sets keys; `read-config.py path` and `get-all` must exit 0 before the commit
- ::S3:: `mise exec -- bundle update --bundler=4.1.1`, in its own commit
- ::S4:: Read the `rubocop` 1.93.0 and `rubocop-rspec` 3.11.0 changelogs for new cops, then `mise exec -- bundle update --conservative addressable factory_bot hashdiff image_processing json net-sftp public_suffix puma rubocop rubocop-ast rubocop-rspec` and `mise exec -- bin/rubocop`, in one commit
- ::S5:: `mise exec -- bundle update --conservative websocket-extensions` in one commit, then `mise exec -- bundle update --conservative websocket-driver` in the next
- ::S6:: `mise exec -- bundle update --conservative webmock` and the specs that stub requests, in its own commit
- ::S7:: `mise exec -- bundle update --conservative cuprite ferrum` and `mise exec -- bin/rspec spec/system`, in one commit, then keep it or revert it per *AC3, the three majors*
- ::S8:: Run `bin/update-daisyui`, stopping if `app/assets/tailwind/daisyui.mjs` then names anything but 5.8.3, and commit it with 5.8.2 → 5.8.3 named in the body
- ::S9:: Name the `action-policy-guru` skill in `AGENTS.md` and `.agents/rails-style.md`, and add to `.agents/testing.md` that a policy spec never describes an alias rule, in one commit
- ::S10:: Check on Action Policy 0.7.8 with a throwaway `bin/rails runner` script that a rule method declared after an alias of its name replaces it, and an alias declared after the method replaces the method; stop for the owner if either fails
- ::S11:: Rewrite the alias comments in `spec/policies/user_profile_policy_spec.rb` and `spec/policies/address_policy_spec.rb` to say that declaration order decides between a rule method and an alias of the same name, one line per paragraph, in one commit
- ::S12:: In `.agents/dependencies.md`, add an inventory entry for the followed skills, an update-order step for one, and a record of the version each was last aligned to, and replace the pointer at a layer axis in `.agents/gh-solo.md`, in one commit
- ::S13:: Check the `Gemfile.lock` diff against `main` by eye: only the gems named here moved, plus the `BUNDLED WITH` and `bundler (4.1.1)` checksum lines
- ::S14:: If `--conservative` refuses a gem or drags in one that is not named, update the issue's AC2 and AC5 to match and name the change on the pull request

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-01_GHI-579_update-gems-daisyui-skills.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-01_GHI-579_update-gems-daisyui-skills.md .agents/dependencies.md .agents/gh-solo.md .agents/testing.md .agents/rails-style.md AGENTS.md` exits 0
- ::V3:: `grep -A1 '^BUNDLED WITH' Gemfile.lock | grep -qx '  4\.1\.1' && grep -q '^  bundler (4\.1\.1) sha256=' Gemfile.lock` exits 0; seen to exit 1 against `main` (AC1)
- ::V4:: `for g in 'addressable (2\.10\.0)' 'factory_bot (6\.7\.0)' 'hashdiff (1\.3\.0)' 'image_processing (2\.2\.2)' 'json (3\.2\.0)' 'net-sftp (4\.2\.0)' 'public_suffix (7\.1\.0)' 'puma (8\.1\.4)' 'rubocop (1\.93\.0)' 'rubocop-ast (1\.54\.0)' 'rubocop-rspec (3\.11\.0)' 'websocket-driver (0\.9\.1)' 'websocket-extensions (0\.3\.0)' 'webmock (4\.0\.0)' 'ferrum (0\.21\.0)' 'cuprite (0\.21)'; do grep -q "^    $g\$" Gemfile.lock || exit 1; done` exits 0; seen to exit 1 against `main`'s `Gemfile.lock` (AC2, AC3)
- ::V5:: `test "$(mise exec -- bundle outdated --parseable | cut -d' ' -f1 | sort | tr '\n' ' ')" = 'diff-lcs marcel net-ssh prism '` exits 0; seen to exit 1 against `main` (AC5)
- ::V6:: `grep -q 'var version = "5\.8\.3"' app/assets/tailwind/daisyui.mjs` exits 0; seen to exit 1 against `main` (AC4)
- ::V7:: `python3 <skill-dir>/scripts/read-config.py get commit_types --no-default | python3 -c 'import json, sys; sys.exit(json.load(sys.stdin) != ["build", "docs", "feat", "fix", "refactor", "test"])'` exits 0; seen to exit non-zero against `main`, which has no block (AC9)
- ::V8:: `! git grep -q '\`action-policy\` skill' -- AGENTS.md .agents && git grep -q '\`action-policy-guru\` skill' -- AGENTS.md && git grep -q '\`action-policy-guru\` skill' -- .agents/rails-style.md && test -z "$(git diff --name-only --diff-filter=MDR origin/main -- docs/plans docs/adr)"` exits 0; seen to exit 1 against `main` (AC12)
- ::V9:: `! grep -q 'layer axis' .agents/dependencies.md` exits 0; seen to exit 1 against `main` (AC11)
- ::V10:: `grep -q 'gh-solo.*6\.1\.0' .agents/dependencies.md && grep -q 'action-policy-guru.*1\.0\.1' .agents/dependencies.md && grep -q 'rails-style.*1\.0\.0' .agents/dependencies.md` exits 0; seen to exit 1 against `main` (AC8)
- ::V11:: `capped -p mise exec -- bin/ci` passes, browser suite included (AC15)

The READ criteria AC6, AC7, AC10, AC13 and AC14 are the owner's reading, and V8 to V10 only prove the words are present. No gate builds the Docker image, and nothing exercises Action Cable's server side under the new `websocket-driver` and `websocket-extensions`, since no view subscribes to a stream. Cuprite's real key presses are gated only by the browser suite, which runs locally and reports nowhere.

## Open questions

- ::Q1:: Where the aligned skill versions are recorded. Assumed: `.agents/dependencies.md`, as N7 does.
- ::Q2:: Whether the inventory's comparison names each skill's public source repository. Assumed not: no tracked file names it today, so the entry compares against the newest `<skill>_<version>` tag in the skill's source without naming where that is.
- ::Q3:: Whether to set `test_files` to `spec/**/*_spec.rb`. Assumed not this round: it turns the criteria gate on for this branch, where AC1 to AC5, AC9 and AC15 are gates no spec names, so it would refuse its own merge.
- ::Q4:: Whether to pin `reviewer_model`. Assumed not: the reviewer agent's own frontmatter keeps choosing.

## Settled

None yet.
