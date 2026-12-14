> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: fix specs that measure the page before it settles (#678)

## Approach

A layout measure read straight after `visit` can land before the page is settled: the `@font-face` rules in `app/assets/tailwind/application.css` swap, so text first lays out in the wider fallback face, and `eagerLoadControllersFrom` connects each Stimulus controller as its module import resolves, so `app/javascript/controllers/scroll_to_controller.js` may not have centred the open tab yet. #669 settled presses inside sheets with one wait every caller uses; this branch does the same for measuring.

`SettleHelper#settle` in `spec/support/settle_helper.rb` (new) waits, inside one `evaluate_async_script`, for: the fonts the laid-out page asked for (`document.fonts.ready`, after a forced layout so the page has requested them), every `data-controller` identifier on the page connected (`Stimulus.getControllerForElementAndIdentifier`), two animation frames so what a `connect` changed has laid out, and `PointerHelper::STILL` for finite animations. It runs under the browser's own timeout, as `open_sheet` does, and on its deadline it fails naming what never settled, the pending fonts and the unconnected identifiers, rather than with a bare script timeout. `SettleHelper#measure(script, *arguments)` settles, then returns `page.evaluate_script(script, *arguments)`.

Every layout read goes through it: the measuring methods of `ViewportHelper` call `measure`, which covers each of their callers at once, and each inline `page.evaluate_script` or `evaluate_async_script` in `spec/system/` and `spec/styleguide/` that reads geometry (`getBoundingClientRect`, `getClientRects`, `offset*`, `client*`, `scroll*`) becomes a `measure` call, or gains a `settle` before it where the read is async. The hand-rolled waits that read a toggle's `getAnimations()` before measuring, in `spec/system/event_detail_spec.rb` and `spec/system/member_roles_page_spec.rb`, give way to `settle`. The font-loading assertions in `spec/system/group_shell_spec.rb` and `FontHelper#font_fallbacks` are what those examples test, not waits, and stay.

`spec/system/settle_helper_spec.rb` (new) is the wait's control, in the line of `spec/system/paint_matcher_spec.rb`: it holds a request through the driver's network interception, a font file in one example and the `scroll-to` controller's module in the other, and asserts that `settle` fails naming it while it is held and passes once it is released. Holding rather than delaying keeps it free of `sleep`; the held example runs under a short deadline so it does not sit out the browser's timeout, and each example first checks its request really was held, since a file cached by an earlier example would never reach the interception.

The members list example's order is established before any spec changes (S1): `scroll-to` can connect and centre the tab while the fallback face is still drawn, and the face swapping afterwards changes every tab's width. If the last tab is cut off once the page has settled, the defect is the controller's, no spec wait can fix it, and it re-centres once `document.fonts.ready` resolves.

The member detail example also fails on Faker, folded in from #653, so its member gets a literal name that fits a phone's line, in the shape #511 used. The rest of the Faker sweep (AC7) and the sweep for other pre-settle actions (AC5) are recorded in the pull request's steps, each spec named.

## Steps

- ::S1:: establish the members list order: with the `.woff2` requests held until after `scroll-to` connects, read whether the last tab is whole once they are released and the page has settled; whole means no app change, cut means a `fix:` commit in `app/javascript/controllers/scroll_to_controller.js` that re-centres once `document.fonts.ready` resolves
- ::S2:: `test:` add `SettleHelper` with `settle` and `measure` in `spec/support/settle_helper.rb` (new), and its control `spec/system/settle_helper_spec.rb` (new), watched failing with the font wait and with the controller wait each removed (AC3)
- ::S3:: `test:` the measuring methods of `spec/support/viewport_helper.rb` read through `measure` (AC2)
- ::S4:: `test:` the two examples the issue's Overview names measure through `measure`, and the member detail example's member gets a literal name that fits 390px (AC6)
- ::S5:: `test:` every other inline layout read in `spec/system/` and `spec/styleguide/` reads through `measure` or `settle`, the hand-rolled toggle waits in `spec/system/event_detail_spec.rb` and `spec/system/member_roles_page_spec.rb` included; each example changed is named in the pull request (AC2, AC3)
- ::S6:: `test:` scan every system spec for anything else acting on the page before it settles, a press, a read or a scroll racing a font, an animation or a connecting controller, and route each one found through `settle`; the list scanned and the list changed go in the pull request (AC5)
- ::S7:: `test:` every other spec whose assertion measures, reads or locates by Faker-drawn text (names, group names, event names, addresses) states that text as a literal; each one named in the pull request (AC7)
- ::S8:: `docs:` `.agents/testing.md`, under *Determinism*: a layout read goes through `measure`, or `settle` first, because a read straight after `visit` can measure the fallback face or a row a controller has not yet moved (AC4)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-13_GHI-678_specs-measure-before-settle.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-13_GHI-678_specs-measure-before-settle.md` exits 0
- ::V3:: `bin/rspec spec/system/settle_helper_spec.rb` passes, after it was watched failing with `document.fonts.ready` removed from the wait and, separately, with the controller check removed
- ::V4:: AC6: `bin/rspec spec/system/member_detail_spec.rb -e "spaces the name, Joined and badges rows"` passes, after it was watched failing with the member named `Wendolyn Anderson` and, with the literal name in place, with the Joined row's spacing class changed in the view
- ::V5:: AC2: with `Application.start()` in `app/javascript/controllers/application.js` deferred by a second and the `.woff2` responses held for a second through a throwaway hook in `spec/support/`, `bin/rspec` over every spec file S3 to S6 touch passes, after the same run was watched failing on the pre-fix specs; both mutations are reverted and never committed
- ::V6:: AC7: with every Faker-drawn name, group name, event name and address in `spec/factories/` replaced by a long value carrying an apostrophe, `bin/rspec spec/system` and the non-system specs pass, after the same run was watched failing on the pre-fix specs; the mutation is reverted and never committed
- ::V7:: AC1: with a full `bin/rspec spec/system` looping beside it on its own database (`DATABASE_URL=sqlite3:storage/test_beside.sqlite3`, prepared with `bin/rails db:test:prepare`) until it ends, `bash -c 'for run in $(seq 30); do bin/rspec spec/system/member_detail_spec.rb spec/system/members_list_spec.rb -e "spaces the name, Joined and badges rows" -e "shows the open tab whole on a phone" || exit 1; done'` exits 0, the two examples and no others; the same loop is first run on the pre-fix specs and its outcome recorded
- ::V8:: `bin/ci` passes, browser suite included

The two flakes are load-dependent, so the pre-fix run in V7 may pass all 30; the deterministic seen-red evidence is V3, V5 and V6. A read the sweeps missed passes V5 when it lands after the held fonts arrive anyway, so the lists in the pull request remain the record AC2, AC5 and AC7 are checked against.

## Open questions

None.

## Settled

None yet.
