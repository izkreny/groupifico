> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: trim the record preloads to what each action reads (#610)

Issue #610 holds the acceptance criteria. ADR 0007 (`docs/adr/2026-10-08_strict-loading_0007.md`) holds why records are preloaded at all, and names this trim under *Consequences*.

## What each action reads, measured

Both finders were run without any preload, with the strict-loading violation action switched to `:log` and every violation recorded against the action that raised it, across `spec/requests` and `spec/system` (1671 examples). The reads that would have raised:

| Action | Reads off the found record |
| --- | --- |
| `events#show` | `address`, `registrations`, `creator`, `manager` |
| `events#duplicate` | `address`, `manager` |
| `events#edit` | `address` |
| `events#update` | `address`, on the refused save that draws the form again |
| `events#destroy` | `registrations`, read by `dependent: :destroy` |
| `members#show` | `user`, `profile`, `roles` |
| `members#destroy` | `roles`, read by `Member#ensure_the_group_keeps_an_owner` before the cascade |

`group` never raised on any action: a record found through `@group.events` or `@group.members` arrives with its group already set as the inverse, so preloading it fetches what the record already holds.

The log sees one level only. A record a lazy read loads is not marked, so `creator.profile` and `manager.profile` cannot show up in it; S2 reads the views for those and keeps `creator: :profile` and `manager: :profile` wherever the page draws the name.

## Approach

**A destroy preloads its own cascade, on the model.** `Event` gains the prepended `before_destroy :preload_what_destroying_reads` that `Member` already has, preloading `registrations`, and `Member`'s adds `roles`, which its owner guard reads. This is the shape ADR 0007 decided under *A destroy cascade preloads before it runs*, and it leaves both destroy finders reading nothing. It is a behaviour-preserving `refactor:` commit on its own, since the finders still preload everything while it lands.

**Each finder preloads per action, from a list beside it in the controller.** `EventsController::PRELOADS` and `MembersController::PRELOADS` map each action `set_event` and `set_member` serve to what its response reads, per the table above, with `destroy` mapped to nothing; the finder becomes `@group.events.includes(PRELOADS.fetch(action_name.to_sym)).find(...)`. `fetch` rather than a default, so an action added to the `before_action` without a line here raises in the first spec that reaches it instead of silently preloading nothing.

**Not a named scope per action on the model.** Each would have one caller, and what an action reads is a fact about its view, which the controller pairs it with. The `preloaded` scopes stay as they are, since lists, helpers, `addresses#show` and the styleguide still read them, and so do `EventScoped#set_event` and `MemberScoped#set_member`, which #610 does not name. The 37signals applications offer no precedent either way: Fizzy, Campfire and Writebook find one record with a bare `find` and keep their preload scopes for lists, which works there because none of them runs strict loading.

**AC1 is proved by the SQL a request sends.** Strict loading complains about a missing preload, never an unused one, so a green suite proves AC2 alone. Request examples capture `sql.active_record` around each request, as the `to_do` example in `spec/requests/events_spec.rb` already does, and assert that the preload statement of each association the action does not read is absent. A preload is told apart by its own shape: `WHERE "addresses"."id" = ?` with no `LIMIT`, `WHERE "registrations"."event_id" = ?`, and `WHERE "groups"."id" = ?` with no `LIMIT`, which `set_group`'s own `find` always carries.

**The docs follow the decision.** ADR 0007 says every display load goes through the `preloaded` scopes, and the *Lazy loading* fix rule in `.agents/testing.md` says the same; both stop being true for these two finders. ADR 0007 gets an entry under a new `## Amendments` heading, in the shape ADR 0003 uses, and the testing rule names the per-action list beside the scopes.

## Steps

- ::S1:: `refactor:` `Event#preload_what_destroying_reads` (private) preloads `registrations` in a prepended `before_destroy`, with a `WHY:` comment matching `Member`'s, and `Member#preload_what_destroying_reads` preloads `roles` beside `registrations`. Nothing else changes; `spec/requests/events_spec.rb`, `spec/requests/members_spec.rb`, `spec/models/event_spec.rb` and `spec/models/member_spec.rb` pass unchanged.
- ::S2:: `refactor:` `EventsController::PRELOADS` and `MembersController::PRELOADS` per the measured table, with `creator: :profile` and `manager: :profile` kept wherever a view draws the name, read from `app/views/events/` and `app/views/members/`; both finders preload through them. Request examples in `spec/requests/events_spec.rb` and `spec/requests/members_spec.rb`, each carrying `GHI-610 AC1`, assert per action that no preload is sent for an association it does not read:
  - `events#show` sends no `groups` preload;
  - `events#edit` and `events#update` send no `registrations`, `members` or `groups` preload;
  - `events#duplicate` sends no `registrations` or `groups` preload;
  - `events#destroy` sends no `addresses`, `members` or `groups` preload;
  - `members#show` and `members#destroy` send no `groups` preload, and `members#destroy` no `users` or `user_profiles` preload.
- ::S3:: `docs:` ADR 0007 gains `## Amendments` with a #610 entry saying the two finders preload per action and why, and the fix rule under *Lazy loading* in `.agents/testing.md` names `PRELOADS` beside the `preloaded` scopes.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-16_GHI-610_trim-record-preloads.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-16_GHI-610_trim-record-preloads.md docs/adr/2026-10-08_strict-loading_0007.md .agents/testing.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/requests/members_spec.rb spec/models/event_spec.rb spec/models/member_spec.rb` passes. Each `GHI-610 AC1` example is watched failing on the pre-fix finders, which preload everything; `events#show`'s is watched failing with `:group` added back to its list. The destroy examples that delete an event with registrations and a member with roles are watched failing after S2 with S1's preload removed, which is AC2 for the cascade.
- ::V4:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb spec/system/event_form_spec.rb spec/system/member_detail_spec.rb spec/system/events_list_spec.rb spec/system/members_list_spec.rb` passes, which is AC2 for every screen the trimmed finders draw
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see a read no spec reaches: a branch of a view that no example renders would raise in development and cost one query in production. The measurement covered every request and system spec, and the `RecordNotUnique` rescue in `EventsController#update` reads only `address`, which `update` preloads.

## Open questions

None.

## Settled

None yet.
