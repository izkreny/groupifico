> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: import a group and its members (#478)

## Approach

`Group::Import` in `app/models/group/import.rb` (new), shaped after `Member::Import`, takes the file's text and answers `save`, `errors` and `group`. It checks the file with `Group::ImportFile` first and writes nothing when that refuses (AC13). `groups:import` in `lib/tasks/groups.rake` reads the file on standard input, prints each error and aborts, or prints what it imported. It takes no group argument, because it creates the group (N1).

### Which check lives where

`Group::ImportFile` already promises that the importer and `groups:check` refuse the same files for the same reasons, so every refusal a file can earn on its own goes there, after the schema passes, as one more string in `errors` phrased like json_schemer's: ``value at `/members/2/status_history/1/starts_on` is after today``. Those are AC5's three (a history date after today, two history rows of one member on one day, one email on two members compared after `User`'s strip and downcase) and AC6's (no member holding `owner` whose latest status, after merging, is `active`). A `group.address` key that names no entry in `addresses` is refused there too, at `/group/address`, so the group's address never resolves to nil. The one check that reads the database, a group of that name already existing (AC9), stays in `Group::Import`. The shared fixture's owner ends `paused`, which AC6 now refuses, so the fixture gains a later `active` row.

### Writing a member's history

Each member's rows are sorted by date, since a file may list them out of order (N5), and consecutive rows with one status are merged into the earliest (AC4). The `state_machines-audit_trail` gem writes a member's first change from `after_create`, dated `status_starts_on` and made by `status_updater`. So each member is created with the first merged row's status, date and updater, which makes the gem's row the first row of the file rather than a change dated the import day (AC1, AC2). The later rows are created as `Member::StatusChange` records, and the member's status is set to the last row's with `update_column`, which skips `group_keeps_an_active_owner` and fires no event (AC3, AC7, N2, N4).

### Who made the changes

The updater is the file's first member, in file order, who holds `owner` and ends `active` (AC8). That member is created before every other, as their own updater, the way `Group#add_owner` makes a new group's owner, so every later member can name them.

### The group, the users and their profiles

The group is created with the file's name, type, description and the address its `group.address` key names (AC9). This issue writes no other address and no event: #572 adds addresses, events and registrations, and until then the file's `events` are read by the schema check only. A member's email finds or builds the user through `Member#email=`. The profile's blank fields are filled from the file, which fills every field of a new user's profile and only the blank ones of an existing account's (AC10), and it is saved without the `:setup` context, so a member with only an email is imported and `ProfileSetup` sends them to the profile form at sign-in (AC11, N3). Roles are built as `Role` rows on the member (AC12).

### All or nothing

Everything is written in one transaction. A model refusal inside it, such as a mobile already held by another account or an email `User` refuses that the schema passed, is collected as ``value at `/members/3` <the model's messages>``, every member is tried so one run reports them all, and the transaction is rolled back if any refused, leaving no group, member or new user (AC13). ADR 0008's sentence that the history import replaces the first changes is rewritten to say the import writes each history once, and its updater paragraph gains the file's first active owner (N6).

## Steps

- ::S1:: Extend `Group::ImportFile` with the file-only checks above, run only once the schema passes, and add the later `active` row to `spec/fixtures/files/group_import.json`
- ::S2:: Add `Group::Import` in `app/models/group/import.rb` (new): the existing-group refusal, the group and its address, the updater first, then each member with user, profile, roles and history, inside one transaction that rolls back on any refusal
- ::S3:: Add `groups:import` to `lib/tasks/groups.rake`, with a `desc` naming the production command as `members:import` does
- ::S4:: Update `docs/adr/2026-11-18_member-status-changes_0008.md` per N6
- ::S5:: Add the examples to `spec/models/group/import_file_spec.rb`: a history date after today, two rows of one member on one day, one email on two members differing only in case, each naming its pointer (`GHI-478 AC5`); a file whose only owner ends `paused` (`GHI-478 AC6`); a `group.address` key with no address
- ::S6:: Add `spec/models/group/import_spec.rb` (new) with made-up fixtures (N5): a member's rows become their history, the first row's date the day they joined (`GHI-478 AC1`); no change dated the import day (`GHI-478 AC2`); the status is the latest row's, for a history listed out of date order (`GHI-478 AC3`); consecutive same-status rows merge into the earliest (`GHI-478 AC4`); no job or mail enqueued and no status event fired (`GHI-478 AC7`); every change's updater is the file's first active owner, listed after a member they update, and a sole owner's past inactive spell imports (`GHI-478 AC8`); the group's name, type, description and address, and a refusal of an existing name (`GHI-478 AC9`); a new user gets the file's profile and an existing account keeps its filled fields (`GHI-478 AC10`); a member with only an email is imported (`GHI-478 AC11`); roles match the file (`GHI-478 AC12`); a schema failure writes nothing, and a model refusal on a later member leaves no group, member or new user, naming the member's pointer (`GHI-478 AC13`)
- ::S7:: Add `spec/requests/groups/import_spec.rb` (new): a member imported with only an email who signs in is sent to the profile form (`GHI-478 AC11`)
- ::S8:: Add `spec/tasks/groups_import_spec.rb` (new): a valid file prints what was imported; a refused file prints each error, aborts and writes nothing

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-01_GHI-478_import-a-group-and-its-members.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-01_GHI-478_import-a-group-and-its-members.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/group/import_file_spec.rb` passes, each new refusal seen failing with its one check removed from `Group::ImportFile`, and the email example seen failing with the comparison made on the raw strings
- ::V4:: `mise exec -- bin/rspec spec/models/group/import_spec.rb spec/requests/groups/import_spec.rb spec/tasks/groups_import_spec.rb` passes, each example seen failing on its mutation: AC1 and AC2 with the member created at today's date; AC3 with the final `update_column` removed; AC4 with the merge removed; AC7 with the last row written through `change_status`; AC8 with the updater taken as the first member in file order; AC9 with the existing-name check removed; AC10 with every profile field overwritten; AC11 with the profile saved in `:setup`; AC12 with the roles dropped; AC13 with the rollback removed; the task examples on a task that prints nothing
- ::V5:: `mise exec -- bin/rubocop app/models/group lib/tasks/groups.rake spec/models/group spec/requests/groups spec/tasks` exits 0
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the real group's file imports cleanly, which the local test import after #572 shows.

## Open questions

None.

## Settled

None yet.
