> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: write each alert kind's class name whole (#721)

## Approach

A new `AlertsHelper` holds a frozen map from each alert kind to its class name, written whole, and `app/views/shared/_alert.html.erb` reads it through `alert_class(kind)`. This is the shape `MembersHelper::STATUS_BADGE_CLASSES` and `TrimHelper::LINE_LIMITS` already have, per N1. The map is read with `fetch`, so a kind it does not name raises instead of drawing an uncoloured alert. It covers success, info, warning and error, per N2.

## What the compile shows

Compiling `app/assets/tailwind/application.css` from `main` with folders left out of Tailwind's sources finds more than the issue states:

- Without `spec/`, the info and warning rules are gone, as the issue says.
- Without `docs/` as well, the success and error rules go too. The only thing spelling them out is old plans in `docs/plans/`.

So the check for AC1 leaves out both folders. With `spec/` alone left out, a plan that happens to name a class would keep the check green. Taking `docs/` out of Tailwind's sources for good is not this branch's work: #722 owns what Tailwind scans.

## The specs

- **AC1** gets `spec/assets/tailwind_spec.rb` (new). It compiles the real stylesheet with `spec/` and `docs/` left out and expects a rule for each kind. It takes about a quarter of a second and runs in the `test` job on GitHub, where the browser suite does not.
- **AC2** gets a light and a dark example for each kind, in the files that already cover the two screens: `spec/system/feedback_spec.rb` for the info alert and `spec/system/member_status_change_spec.rb` for the warning one. Each asserts the computed text colour against the theme's own value. The `paint` matcher cannot tell here, since a soft alert with no kind still tints its background.

## Steps

- ::S1:: Add `spec/assets/tailwind_spec.rb` (new) and the browser examples, and watch each fail on the partial as it is.
- ::S2:: Add `app/helpers/alerts_helper.rb` (new) and read it in `app/views/shared/_alert.html.erb`, in one commit with the specs.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-26_GHI-721_whole-alert-class-names.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-26_GHI-721_whole-alert-class-names.md` exits 0
- ::V3:: `bin/rspec spec/assets/tailwind_spec.rb` passes (AC1). It is seen to fail on the pre-fix partial, naming every kind.
- ::V4:: `bin/rspec spec/system/feedback_spec.rb spec/system/member_status_change_spec.rb` passes against a stylesheet compiled with `spec/` and `docs/` left out (AC2). Its new examples, info and warning in light and dark, are seen to fail on the pre-fix partial against a stylesheet compiled the same way.
- ::V5:: `capped -p bin/ci` passes, browser suite included, on whichever group `capped status` names free

`bin/ci` builds its stylesheet with `spec/` in Tailwind's sources until #722 lands, so the browser examples cannot fail there for this bug. Until then the AC1 spec is the standing guard. No gate builds the Docker image, so the demo host's alerts are proved only by its next deploy.

## Open questions

None.

## Settled

None yet.
