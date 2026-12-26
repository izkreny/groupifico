> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: say when an invited member was invited (#675)

Issue #675 holds the acceptance criteria.

## Where the date comes from

`MembersHelper#member_joined_on` formats `Member#created_at`, and `app/views/members/show.html.erb` prints it after a literal "Joined". Every member has a status history from the day they enter the group: an invitation writes its `invited` change dated that day, a link joiner or a factory member its first change dated that day, and `Group::Import` dates the first change from the file's first row. So the earliest `starts_on` of a member's changes is the invitation day for an invitee and the start of their history for everyone else, which is the one date both labels read.

## Approach

**`Member#started_on` reads the earliest change**, as `status_changes.minimum(:starts_on)`: one aggregate query, which strict loading does not police, and nothing the show action's `PRELOADS` needs to carry. It lives on the model because it is a fact about the member's history, beside `longest_first`, which already reads the first change rather than `created_at`.

**`MembersHelper#member_since` replaces `member_joined_on`** and returns the whole line's text, "Invited 3 Dec 2026" while the member is invited and "Joined 14 Mar 2024" otherwise, formatted with `Member::StatusChange::DATE_FORMAT`, so `JOINED_FORMAT` goes. The view prints it in place of the literal "Joined" and the old call, keeping the icon and the row as they are.

**The specs that dated a member through `created_at` date them through `status_starts_on` instead**: the GHI-594 header example in `spec/requests/members_spec.rb`, whose "Joined 14 Mar 2024" otherwise reads today, and the GHI-478 comment in `spec/models/group/import_spec.rb`, which says the page reads `created_at`. The import itself still sets `created_at` and is left alone.

## Steps

- ::S1:: `feat:` `Member#started_on`, `MembersHelper#member_since` in place of `member_joined_on` and `JOINED_FORMAT`, and the header line in `app/views/members/show.html.erb` printing it. The GHI-594 header example moves from `created_at:` to `status_starts_on:`, and the GHI-478 comment in `spec/models/group/import_spec.rb` names the first change instead of `created_at`. New examples in `spec/requests/members_spec.rb`, each naming its criterion:
  - `GHI-675 AC1`: an invited member whose invitation is dated 3 Dec 2026 reads "Invited 3 Dec 2026" on their page;
  - `GHI-675 AC2`: a paused member and an inactive one each read "Joined" with their first change's date;
  - `GHI-675 AC3`: an active member created on one day, whose first change starts on another, reads "Joined" with the change's date.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-19_GHI-675_invited-on-date.md` exits 0
- ::V2:: `bin/rspec spec/requests/members_spec.rb spec/models/group/import_spec.rb` passes. The `GHI-675 AC1` and `GHI-675 AC3` examples are watched failing on the pre-fix code, which prints "Joined" with `created_at`. The `GHI-675 AC2` example passes pre-fix, so it is watched failing with `member_since` mutated to say "Invited" for every status.
- ::V3:: `bin/rspec spec/system/member_detail_spec.rb` passes, the header's row spacing and type sizes included
- ::V4:: `bin/rubocop` and `node_modules/.bin/herb-lint --ignore-disable-comments` pass
- ::V5:: `bin/ci` passes, browser suite included

The gates cannot judge how the header reads; the screenshot comment after the review shows it.

## Open questions

None.

## Settled

- Does a manager's move of an invitee to active fold into the invitation's change too, keeping its date? Yes: it fires the same `join`, and the date stays the invitation's; a manager who wants another day edits that change afterwards.
