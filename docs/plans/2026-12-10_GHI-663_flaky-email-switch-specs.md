> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: fix the flaky email switch sheet specs (#663)

## Approach

On a phone the request sheet slides up, and a switch pressed mid-slide is missed. Only `request_without_email` and `create_without_email` wait the slide out, so every other example that presses "Ask them by email" right after opening the sheet races it. The wait moves into the openers, so no caller can skip it.

The roster half is ae07114 as it stands (N1): `open_request_all` in `spec/system/event_detail_spec.rb` waits out the open sheet's animations, and `request_without_email` drops its own copy. The form half does the same in `spec/system/event_form_spec.rb` (N2): `open_request_sheet_on_a_new_event` and `open_request_sheet_on_a_copy` end on the same wait through one private helper, and `create_without_email` drops its copy. Specs only; no app code changes.

## Steps

- ::S1:: `git cherry-pick ae07114`, the roster half, keeping its `test:` commit as it is
- ::S2:: In `spec/system/event_form_spec.rb`, one private helper holding ae07114's sheet wait, called at the end of `open_request_sheet_on_a_new_event` and `open_request_sheet_on_a_copy`; `create_without_email` drops its own copy and its WHY keeps only the label reason; one `test:` commit

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-663_flaky-email-switch-specs.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-663_flaky-email-switch-specs.md` exits 0
- ::V3:: AC1: `bash -c 'for run in $(seq 30); do mise exec -- bin/rspec spec/system/event_detail_spec.rb -e "keeps the request sheet" || exit 1; done'` exits 0, the same loop watched failing at least once on the pre-fix `open_request_all`, which presses the switch mid-slide
- ::V4:: AC2: `mise exec -- bin/rspec spec/system/event_detail_spec.rb -e "keeps the request sheet"` watched failing with `invisible` swapped for `hidden` on the primary button's two label spans in `app/views/events/_request_dialog.html.erb`, so the button's width and the row's wrapping change as the switch flips; the mutation is reverted and never committed
- ::V5:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb spec/system/event_form_spec.rb` passes
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

AC3 is a read of the openers rather than a gate: every example that presses the switch opens its sheet through `open_request_all`, `open_request_sheet_on_a_new_event` or `open_request_sheet_on_a_copy`. A wider phone race on the form's sheets is not run 30 times, since only the roster's example was seen failing.

## Open questions

None.

## Settled

None yet.
