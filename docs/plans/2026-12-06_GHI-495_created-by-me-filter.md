> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: add a Created by me filter to the events list (#495)

## Approach

`Event::Filter` gains a second Miscellaneous pick beside `managed`, built the same way on the creator: `MISCELLANEOUS` gets `"created" => "Created by me"`, after "Managed by me" because the event screen names the manager first, and the filter takes a `created:` parameter, offers it through `created_offered?` (`member.created_events.exists?`), keeps only the sheet's `"1"` and only when offered, narrows by `where(creator: member)`, and carries it in `#chips` and `#params_with`. Since `narrowed?`, `counts` and the tabs all read `chips` and `narrow`, the chip, the funnel, the tabs' counts and the sheet's "Show N events" follow without further change, per N2.

The sheet's Miscellaneous fieldset in `app/views/events/_filter_fields.html.erb` draws when either pick is offered and draws each offered pick, so a member who created events but manages none sees "Created by me" alone. N3 needs no code: `created_events` is the foreign key, so a creator who has left still owns their events, and every event has one.

AC5 is already covered by the two "passes axe with the filter sheet open" examples in `spec/system/events_list_spec.rb`, whose owner created the event they list, so the sheet they open carries the new pick; the step adds an assertion there that the pick is on screen, so the axe run provably includes it.

## Steps

- ::S1:: Add the pick, as one `feat:` commit: `MISCELLANEOUS`, `.from`, `.new`, `created?`, `created_offered?`, `narrow`, `chips` and `params_with` in `app/models/event/filter.rb` with their WHY comments following; the fieldset's condition and the new pick in `app/views/events/_filter_fields.html.erb`; model examples in `spec/models/event/filter_spec.rb` beside each managed one (dropped when not offered, kept when offered, a value other than "1" dropped, narrowing to the member's own events on a tab other than Upcoming combined with a category, managed and an answer, the chip's parameters, `narrowed?`, and the tabs' counts); the request example in `spec/requests/events_spec.rb` that offers the Miscellaneous group rewritten to cover neither, created only, managed only and both; and the sheet axe examples in `spec/system/events_list_spec.rb` asserting "Created by me" is in the open sheet. Every spec helper creates its events with `creator: member`, so each event that must not match, and the managed-only member's event, is created explicitly by another member, and each new example's WHY comment cites the `#495` criterion it proves

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-495_created-by-me-filter.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-495_created-by-me-filter.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event/filter_spec.rb spec/requests/events_spec.rb` passes, each new example seen red on a mutation of the new code, since on the pre-fix code a model example only raises on the unknown `created:` keyword: the narrowing and combining examples with the `where(creator: member)` line dropped from `narrow`, the chip and `narrowed?` examples with the created entry dropped from `chips`, the chip example's parameters with `created` dropped from `params_with`, the counts example with both, the dropped-when-not-offered example on `@created = created.to_s == "1"`, the value-other-than-"1" example on `@created = created_offered? && created.present?`, the kept-when-offered example on `created_offered?` returning false; the request example's created-only and not-offered cases on the pre-fix view, then on the fieldset drawing "Created by me" unconditionally
- ::V4:: `mise exec -- bin/rspec spec/system/events_list_spec.rb` passes after `bin/rails tailwindcss:build`, the sheet examples' new assertion seen red on the pre-fix view
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

How the second pick sits in the sheet beside the first, in both themes, is a judgement for the screenshots rather than a gate.

## Open questions

None.

## Settled

- ::Q1:: Which Miscellaneous pick leads for a member offered both? Settled by the owner on 2026-12-07, after the review round: "Created by me" comes first, in the sheet and among the chips, reversing the event screen's order this plan's Approach followed.
