> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: save an answer after a long press (#562)

## Cause

N2's guess is half right. Chrome on Android never sends a `click` after a long press, whatever the page does: once a touch is held past the long-press timeout, Chromium's gesture provider (`ui/events/gesture_detection/gesture_provider.cc`, `OnLongPress`) sets `ignore_single_tap_`, so the release becomes a long tap rather than a tap. Blink's `GestureManager` builds a `click` only from a tap, and on the long press it dispatches `contextmenu` instead. Text selection is not the cause: daisyUI's `.btn` already sets `user-select: none`, so the label never gets selected and no menu draws, but the click is still lost. Neither `preventDefault()` on `contextmenu` nor any CSS brings it back, and `-webkit-touch-callout` is iOS-only.

N3 found nothing to copy: none of the `basecamp_*` apps handles a long press on a button, and their only related rules are `-webkit-touch-callout: none` and `user-select: none` on icons inside buttons, which do not restore a click. Turbo listens for `click` and `submit` only. React Aria's `usePress` is the one library seen handling it, by clicking the element itself after the press ends.

Headless Chromium on Linux does not reproduce the bug: a held touch sent through `Input.dispatchTouchEvent` still clicks and fires no `contextmenu`, because the Android gesture path is not emulated there. So the specs dispatch Android's event sequence themselves, as traced in Chromium's source.

## Approach

`app/javascript/controllers/long_press_controller.js` (new) submits a button's form when a touch long press turns into `contextmenu`. On `pointerdown` it records whether the pointer is a touch. On `contextmenu` after a touch, it calls `preventDefault()` and `this.element.form.requestSubmit(this.element)`, so Turbo submits the answer exactly as a tap would. A mouse right-click or the keyboard's context-menu key has no touch `pointerdown` before it, so it leaves the menu alone and submits nothing. Like `app/javascript/controllers/form_controller.js`, it knows no answer and no screen, so it is named after the gesture.

It keys on `contextmenu` because that is the event Chromium's source confirms. Whether `pointerup` still arrives after a suppressed long press, rather than `pointercancel`, is not confirmed, so a save on lift is left to Q1. The answer is therefore saved while the finger is still down, about half a second in, rather than when it lifts.

`app/views/events/_response.html.erb` attaches it to each answer `button_to`, which covers the event screen, the group home's next-up card and the events list, since all three render that partial. The "shadowed fill" a long press leaves is #563's and stays out of this diff.

## Steps

- ::S1:: `fix:` add `app/javascript/controllers/long_press_controller.js` (new) and attach it to the answer buttons in `app/views/events/_response.html.erb`; add `long_press` to `spec/support/pointer_helper.rb`, dispatching Android's sequence on a button (a touch `pointerdown`, a cancelable `contextmenu`, then `pointerup`), and in `spec/system/event_detail_spec.rb` the examples that a long press saves the answer, that a quick touch tap saves it exactly once, and that a right-click saves nothing and leaves the menu alone
- ::S2:: `test:` the long-press example on the group home's next-up card in `spec/system/group_home_spec.rb` and on an events list row in `spec/system/events_list_spec.rb`, each staying on its screen as their tap examples do (AC1)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-15_GHI-562_save-answer-after-long-press.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-15_GHI-562_save-answer-after-long-press.md` exits 0
- ::V3:: AC1: the three long-press examples, `bin/rspec spec/system/event_detail_spec.rb spec/system/group_home_spec.rb spec/system/events_list_spec.rb -e "long press"`, pass, after each was watched failing on the pre-fix view, with no controller on the buttons
- ::V4:: the right-click example in `spec/system/event_detail_spec.rb` passes, after it was watched failing with the touch check removed from `app/javascript/controllers/long_press_controller.js` (new)
- ::V5:: the quick-tap example in `spec/system/event_detail_spec.rb` passes, after it was watched failing with `app/javascript/controllers/long_press_controller.js` (new) submitting on every touch `pointerdown`
- ::V6:: AC2: `bin/ci` passes, browser suite included

These gates test a model of Android's event sequence, built from Chromium's source, not a phone. AC1 is settled only by holding each screen's answer button on Chrome on Android, which is the owner's check.

## Open questions

- ::Q1:: When should a long press save the answer? 1. When the long press registers, about half a second in, before the finger lifts, as planned, because that event is confirmed; a thumb resting still on a button for that long also saves it. 2. When the finger lifts, on `pointerup` after the suppressed long press, which only a phone can confirm arrives rather than `pointercancel`; it would also let a finger slid off the button cancel the press.

## Settled

None yet.
