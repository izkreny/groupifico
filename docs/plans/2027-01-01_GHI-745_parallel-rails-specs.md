> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: run the rails specs in parallel (#745)

Issue #745 holds the acceptance criteria.

## What the measurements show

All of them were taken on `main`'s code at aed5741, on the same eight CPUs, with nothing else heavy running.

- **One process takes 47.1 s, four take 21.2 s and 22.2 s.** That is inside AC3's half, 23.6 s, with little to spare.
- **The example count is the same**, 2,246 either way, with the exclude pattern from N1.
- **The four processes do not finish together.** Files are shared out by size, and the shortest process ran its examples in 14 s against 20 s for the longest.
- **The specs leave no rows behind.** After a run in one process and two in four, every table in all four test databases was empty, so the browser suite can start from the same databases without a second reset.

## Approach

- **One preparation step serves both suites.** "Tests: Databases" runs `bin/rails db:test:prepare` once per process, in the place of "Tests: Reset database", so it still comes after the seeds step and still clears the seeds from `storage/test.sqlite3`. "Tests: System databases" goes.
- **"Tests: Rails" runs `parallel_rspec` over `spec`**, with `spec/system` and `spec/styleguide` excluded on the command line, because `parallel_rspec` never reads the pattern in `.rspec`.
- **Both steps share the number in `config/ci.rb`**, which moves above the first step that reads it.
- **Every sentence that says only the browser suite runs in parallel changes**, the two comments N5 does not name included: the one above `parallel_tests` in the `Gemfile` and the one above the test database in `config/database.yml`.
- **The rule that a spec shares no file, port or directory with another process now holds for every spec**, so it moves in `.agents/testing.md` from the browser suite's conventions to *Determinism*.

## Left out

- **Sharing files out by recorded time.** It could even out the four processes, but it needs a timing log that someone keeps current. It is the first thing to try if AC3 is missed.
- **The `test` job on GitHub**, per N4.

## Steps

- ::S1:: `build:` run "Tests: Rails" in four processes from `config/ci.rb`, with one step that prepares every process's database before it, and correct the comments in `Gemfile` and `config/database.yml`
- ::S2:: `docs:` say in `.agents/testing.md` and `.agents/gh-solo.md` that `bin/ci` runs both suites in four processes, and how to run the specs that way by hand
- ::S3:: post the step's times in one process and in four on the pull request

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-745_parallel-rails-specs.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore 'scripts/capture.mjs' docs/plans/2027-01-01_GHI-745_parallel-rails-specs.md .agents/testing.md .agents/gh-solo.md` exits 0
- ::V3:: A script that compares example ids exits 0 only when the "Tests: Rails" command from `config/ci.rb` picks the same set a bare `bin/rspec` does, watched failing with the exclude pattern dropped
- ::V4:: A script that watches a "Tests: Rails" run exits 0 only when it saw four RSpec processes, each with a different test database open, watched failing on a bare `bin/rspec`
- ::V5:: "Tests: Rails" passes after the seeds and database steps, watched failing when the database step is skipped and the seeds are still there
- ::V6:: Three runs of the step in four processes, alternated with three of `bin/rspec` on the same CPUs, each take at most half the median of the three in one process
- ::V7:: `bin/ci` passes

A miss on V6 stops the work for the owner to decide, and is not run again in the hope of a better number. The scripts are not committed, and none of these gates shows how the step does beside another heavy job.

## Open questions

None.

## Settled

- ::Q1:: How many processes? Four, the number #672 settled, shared by both steps.
- ::Q2:: Should the `test` job on GitHub run in parallel too? Yes, the owner decided on 2027-01-01, against N4 and the *Left out* entry for it. The job prepares four databases and runs the same command as "Tests: Rails". It is dropped again if it saves less than 30 s.
