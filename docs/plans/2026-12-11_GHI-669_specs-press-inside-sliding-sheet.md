> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: fix specs that press inside a sliding sheet (#669)

## Approach

A sheet slides or scales in after `showModal()`, and a press sent mid-slide lands on whatever is under the pointer at that moment, so the press is lost. #663 waited inside two openers. This branch puts the wait in one opener every spec uses: `PointerHelper#open_sheet` in `spec/support/pointer_helper.rb` runs the block that opens the sheet, finds a `dialog[open]`, then waits on `PointerHelper::STILL`, which waits out every finite animation on the page. That covers the `.modal`'s own fade, the `.modal-box`'s slide and a confirm opened inside another sheet, so no selector has to pick the box. #663's copies wait on the box alone, and they go.

Seen red before any change: run 14 of the four `send_again_to` examples failed with `expected to find css "#notice" but there were no matches`, N4's signature.

`STILL` waits with `Promise.all`, which never resolves when an animation is cancelled, such as a sheet a Turbo morph closes mid-slide, so the example would die at the 2s async timeout. With every sheet in the suite now routed through it, it moves to `Promise.allSettled`, which resolves once each animation has finished or been cancelled.

The openers came from a sweep of `spec/system/`, `spec/styleguide/` and `spec/support/`. Each step below names the openers it changes, and the pull request body repeats them, per AC2. An example that opens a sheet and only reads it does not race and is left alone, unless it shares an opener or a `before` block with an example that presses. The Escape-only and backdrop-only examples share those, so they wait too.

## Steps

- ::S1:: `test:` `PointerHelper::STILL` waits with `Promise.allSettled` instead of `Promise.all`, so a cancelled animation ends the wait rather than hanging it
- ::S2:: `test:` add `PointerHelper#open_sheet`; `open_request_all` in `spec/system/event_detail_spec.rb`, and `open_request_sheet_on_a_new_event` and `open_request_sheet_on_a_copy` in `spec/system/event_form_spec.rb`, open their sheets through it; `wait_out_the_sheet` and `open_request_all`'s inline copy are deleted (AC3)
- ::S3:: `test:` `spec/system/event_detail_spec.rb` opens through `open_sheet`: `send_again_to`, `open_carlas_request`, `open_request_from_all`, and the inline "Request response from all active members" press in "requests a response from every active member of an empty list from the confirm sheet and lands back on the event"
- ::S4:: `test:` `spec/system/event_form_spec.rb` opens through `open_sheet`: the inline "Create copy" and "Create event" presses in the two "once the request's sheet is confirmed" examples, the inline "Create copy" in "draws a refused save's errors with the request's sheet closed", and the delete confirm's trigger in "lands on the events list once Delete is confirmed"
- ::S5:: `test:` `spec/system/account_deletion_spec.rb` opens through `open_sheet`: the `before` block of each of its two contexts and the inline opener in the last example; `spec/system/confirm_sheet_spec.rb`: its context's `before` block
- ::S6:: `test:` `spec/system/member_edit_page_spec.rb` and `spec/system/member_status_change_spec.rb` open the Remove sheet through `open_sheet`
- ::S7:: `test:` `spec/system/members_list_spec.rb` opens through `open_sheet`: the resend invitation press, `open_add_member`, and the five Regenerate link and Delete link confirms opened inside the Add member sheet
- ::S8:: `test:` `pick_in_sheet` in `spec/support/filter_sheet_helper.rb` and the inline "Filter events" opener in `spec/system/events_list_spec.rb` open through `open_sheet`
- ::S9:: `docs:` `.agents/testing.md`, under *Determinism*: a press inside a sheet or dialog goes through `open_sheet`, because a press sent while the sheet is still sliding in is lost (AC4)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-11_GHI-669_specs-press-inside-sliding-sheet.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-11_GHI-669_specs-press-inside-sliding-sheet.md` exits 0
- ::V3:: AC1: `bash -c 'for run in $(seq 30); do mise exec -- bin/rspec spec/system/event_detail_spec.rb -e "s info on a phone" -e "s notice on a phone" || exit 1; done'` exits 0, the four examples and no others; the same loop was watched failing on the pre-fix `send_again_to` at run 14
- ::V4:: AC2: with `transition-duration: 1s !important` added to `.modal` and `.modal-box` in `app/assets/tailwind/application.css` and the stylesheet rebuilt, `mise exec -- bin/rspec` over the eight spec files S2 to S8 touch passes, after the same run was watched failing on the pre-fix openers; the mutation is reverted and never committed
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

V4 slows every sheet down so that an opener the sweep missed is likely to show up red. A press that happens to land inside a slowed box can still pass, though, so the opener list in the pull request is the record AC2 is checked against.

## Open questions

None.

## Settled

None yet.
