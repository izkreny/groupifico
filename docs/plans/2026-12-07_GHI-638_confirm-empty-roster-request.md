> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: confirm before an empty roster requests responses (#638)

## Approach

The empty roster's "Request response from all active members" in `app/views/events/_list_filling.html.erb` moves behind a sheet built exactly as the same partial builds #612's "Request response for every reserved spot" (N1): the button stays a `button_to` posting to `group_event_list_filling_path`, wrapped with its dialog in `shared/confirm_scope`, and the sheet's primary submits that same form by its id. `Events::ListFillingsController`, its route and `Event#fill_list` stay as they are, so AC3's redirect and "N responses requested." notice are unchanged by construction, and with JavaScript off the button posts on the first press, as #612's does.

The count is `Event#left_to_reserve_count`, which #613 added (N2): it counts `unregistered_active_members`, and on a list as empty as `empty_list_to_request?` demands that is every active member, the set `fill_list` reserves and then asks. No model code changes; the partial reads it only inside its `empty_list_to_request` branch.

The copy is #612's and #613's, so no new design question opens: the title "Ask 2 members for a response?", Close as the secondary and "Send 2 requests" as the primary, each count pluralized, over the body "Every active member gets a reserved spot and an email asking for their response." The sheet is drawn inline beside #612's, keyed on `dom_id(event, :request_from_all)` so its ids never collide with `:request_all`, rather than extracted into a shared partial: the issue asks for a copy, and a refactor of the two sheets would be a separate change.

## Steps

- ::S1:: Put the button behind the sheet in `app/views/events/_list_filling.html.erb`, and update the sentences the change makes false: the partial's WHY on `button_to` making the forms or one confirm scope the row's children, the WHY over #612's sheet if it reads as the only one, and the WHY on `Event#left_to_reserve_count` in `app/models/event.rb`, which names the new event form as its only reader; add the AC2 example to `spec/requests/events_spec.rb`, on an empty list in a group with two active members besides the owner, a paused member and an inactive one, so the sheet says "Ask 3 members for a response?" and "Send 3 requests"; one `fix:` commit
- ::S2:: In `spec/system/event_detail_spec.rb`, turn "requests a response from every active member of an empty list and lands back on the event" into the AC3 example (press, then "Send 2 requests" in the sheet, landing on the event with "2 responses requested."), and add AC1 (the press opens the sheet with "Ask 2 members for a response?", no Turbo submission recorded, `be_accessible` with it open) and AC4 (Close, Escape and the backdrop each close it with nothing sent), through a helper beside `open_request_all`; keep every GHI-604 empty list layout example green unchanged; one `fix:` commit

Every example that proves a criterion carries a `GHI-638 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-07_GHI-638_confirm-empty-roster-request.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-07_GHI-638_confirm-empty-roster-request.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes, the AC2 example watched failing against the pre-fix partial, which draws no sheet, and on the mutation counting `group.members` whatever their status (the paused and the inactive member)
- ::V4:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, the AC1, AC3 and AC4 examples watched failing against the pre-fix partial, whose press posts at once and opens no sheet, and every GHI-604 empty list layout example passing unchanged
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide renders the roster
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the body sentence reads right to a member about to email the whole group, nor how the sheet sits on a phone and a desktop: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
