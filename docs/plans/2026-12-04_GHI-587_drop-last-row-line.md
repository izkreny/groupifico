> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: drop the line under a filtered list's last row (#587)

## Approach

`app/views/shared/_filter_list.html.erb` wraps the events and members lists, and the styleguide's copies of their rows, in a daisyUI `list` with five arbitrary variants that draw an `::after` border under the last `.list-row`. daisyUI's `list` already draws no divider under its last row, so the partial goes back to a plain `<ul class="list">` and its WHY comment goes with the line it explained (N1). The roster's and the status history's last-row lines are drawn in their own partials and stay untouched (N2).

The one spec of the line, "draws the rows' divider under the last row too" in `spec/system/events_list_spec.rb`, goes with it, and no spec asserts the line is gone (N3). AC1 and AC2 are `READ`, so no criterion test is owed; the line's absence is checked headless in both themes before the handoff, and shown on the PR's screenshots.

## Steps

- ::S1:: Drop the closing border's variants and the WHY comment from `app/views/shared/_filter_list.html.erb`, and delete the example "draws the rows' divider under the last row too" with its WHY comment from `spec/system/events_list_spec.rb`, in one commit

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-04_GHI-587_drop-last-row-line.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-04_GHI-587_drop-last-row-line.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/events_list_spec.rb spec/system/members_list_spec.rb` passes after `bin/rails tailwindcss:build`
- ::V4:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws both lists' rows through the partial
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see the line itself, since nothing asserts its absence: whether both lists now end clean under their last row is the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
