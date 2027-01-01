> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: speed up the browser suite (#672)

Issue #672 holds the acceptance criteria.

## What the measurements show

All of them were taken on `main`'s code at 7a867c7, on the same machine, before any change. The runs were limited to ten CPUs at first and to eight from the comparison of process counts on, so the baseline for AC3 is taken again on the eight.

- **The baseline.** `bin/ci` takes 7 min 29 s, and its "Tests: System" step 5 min 59 s of that, with all 630 examples green.
- **Four processes take 2 min.** Two full runs, each process with its own database and its own Chromium, took 120.1 s and 120.3 s with no failures. The databases were named through `DATABASE_URL`, so no file changed for the trial.
- **More than four barely helps, even with a perfect split.** On a quarter of the suite, shared out example by example, 4, 6 and 8 processes all took 33 to 36 s on eight performance CPUs. On eight efficiency CPUs, 6 saved about 3 s of 41. The processor is the limit, so each extra process makes every example slower.
- **Six would be held back by the largest file.** A file runs whole in one process, and `spec/system/event_detail_spec.rb` is 96 s of work on its own. Over four processes that is already an even share, since a perfect split is 94 s each. Over six it would finish last, at an estimated 170 s at worst, against 120 s for the whole suite over four.
- **Load from elsewhere brings failures.** Trials that overlapped another session's work for at least part of the time took 164 to 181 s and had 1 to 5 failures each, whatever the number of processes. Among them were the Load more examples of the kind #720 already lists.

## Approach

- **The `parallel_tests` gem runs the suite**, in the `Gemfile`'s test group with `require: false`, because only its commands are used. Rails' own `parallelize` cannot do it: it hands its work to Minitest's executor, and the classes behind it are private.
- **Four processes, written in `config/ci.rb`.** Left alone the gem starts one per CPU it can see, which costs memory and makes every example slower without saving time.
- **Each process gets its own database** from `TEST_ENV_NUMBER` in `config/database.yml`. The gem leaves that empty for the first process, which goes on using `storage/test.sqlite3`, and the others get `storage/test2.sqlite3` and up. A plain `bin/rspec` sets no number and is unchanged.
- **`bin/ci` prepares those databases in a step of its own**, `bin/rails db:test:prepare` once per process, just before the suite. The existing "Tests: Reset database" step stays, since "Tests: Rails" needs it.
- **Each process starts its own Chromium** with no change to `spec/support/cuprite.rb`, because the driver belongs to the process that registers it. Capybara already picks a free port for each.
- **Files are shared out by size**, the gem's default. By the recorded times that gives the longest process 108 s of work against 96 s for a split by time, and a split by time would need a timing log that someone keeps current.
- **`bin/rspec spec/system` still runs the whole suite in one process**, and single files run as before.

## Left out

- **Making the examples themselves cheaper**, such as auditing fewer repeated states, belongs to #717.
- **Fixing the examples that flake under load** belongs to #720. If one of them fails in the three runs AC4 asks for, the work stops and the owner decides.

## Steps

- ::S1:: `build:` add `parallel_tests` to the `Gemfile` and `Gemfile.lock`, with nothing else in the lockfile moving
- ::S2:: `build:` name the test database after `TEST_ENV_NUMBER` in `config/database.yml`, with `spec/config/database_spec.rb` (new) reading the file for a process without a number and for one with it
- ::S3:: `build:` run "Tests: System" in four processes from `config/ci.rb`, with the step that prepares their databases before it
- ::S4:: `docs:` say in `.agents/testing.md` and `.agents/gh-solo.md` that `bin/ci` runs the browser suite in four processes, why four, and how to run it by hand
- ::S5:: post the 20 slowest examples and both "Tests: System" times on the pull request

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-672_speed-up-browser-suite.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2027-01-01_GHI-672_speed-up-browser-suite.md .agents/testing.md .agents/gh-solo.md` exits 0
- ::V3:: `bin/rspec spec/config/database_spec.rb` passes, its example for a numbered process watched failing on `main`'s `config/database.yml`
- ::V4:: A script that watches a "Tests: System" run exits 0 only when it saw four RSpec processes, each with a different test database open and a Chromium of its own
- ::V5:: The parallel command exits non-zero when one example in one process fails, watched with a deliberately failing example that is not committed
- ::V6:: `bin/ci` passes three times in a row, and "Tests: System" takes at most half the baseline taken on the same CPUs in each

These gates run on a machine doing nothing else heavy. They cannot show that the suite stays green or as fast beside another heavy job, where the measurements above say it does worse.

## Open questions

None.

## Settled

- ::Q1:: What runs the processes, and how many? The `parallel_tests` gem, with four processes.
