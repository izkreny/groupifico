> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: import a group's events (#572)

## Approach

`Group::Import` in `app/models/group/import.rb` gains three stages after the members it already writes: the file's addresses, its events, and each event's registrations, all inside the transaction it already opens (AC6). The schema already describes all three (#571), so `config/schemas/group_import.json` does not change.

### Which check lives where

Every refusal a file earns on its own goes into `Group::ImportFile`, after the schema passes, as one more string phrased like json_schemer's, so `groups:check` refuses the same files the importer does (AC5):

- an event `address` key naming no entry in `addresses`;
- a `creator`, `manager` or registration `member` email naming no member of the file;
- an `ends_at` that is not after its `starts_at`, compared as parsed instants with the model's own rule, so equal times are refused too;
- two registrations of one member on one event.

Emails are compared after `User`'s normalisation, as `repeated_emails` already does, so `Ana@example.com` finds `ana@example.com`, and two spellings of one member on one event are refused with a pointer instead of reaching the unique index.

### Addresses

Each address is created once, keyed by its `key`, and the group and every event naming that key point at the same record (AC1). `group_address` therefore reads from that map instead of building its own `Address`, and the addresses are created before the group. A model refusal is collected as ``value at `/addresses/n` is refused: ...``.

### Events

Events are written only once every member has saved, so a refused member does not turn into a creator that is not there. Each event is built on the group with its category, status, name, description, start, end, address, creator and manager, the last two found by normalised email among the members just imported (AC2). Inactive members are valid there, since the final status is set with `update_column` and the event's `validates_associated :manager` runs against that member as saved (N3). Times are assigned as the file gives them, with their UTC offset, so Rails stores the instant and `config.time_zone` only shows it (AC4, N2). A model refusal is collected as ``value at `/events/n` is refused: ...``, every event is tried, and the transaction rolls back if any refused, leaving no group behind (AC6).

### Registrations

A saved event's registrations are inserted with `insert_all!` through its `registrations` association, which sets `event_id`, casts the status to the enum and fills the timestamps. This skips `Registration#event_must_be_open_to_answers` and `answer_must_be_one_the_event_takes`, which refuse an answer on a concluded or canceled event and a `maybe` on an ended one; neither applies to history (AC3, N1). An event with no registrations inserts nothing. Nothing in this path calls `request_response` or any mailer, so the import sends no email and no notification (AC7). The class comment on `Group::Import` is updated to name the events.

## Steps

- ::S1:: Extend `Group::ImportFile` with the event refusals above, normalising emails the one way the importer's lookup does
- ::S2:: In `Group::Import`, create the addresses first as one record per key and point the group at its key's record
- ::S3:: In `Group::Import`, after the members and only when they all saved, create each event with its creator and manager found by normalised email, then insert its registrations with `insert_all!`, collecting refusals by pointer inside the one transaction
- ::S4:: Add the examples to `spec/models/group/import_file_spec.rb`: an unknown event address key, an unknown creator, manager and registration member, an event whose `ends_at` equals its `starts_at`, and one member registered twice on one event in two spellings, each naming its pointer (`GHI-572 AC5`)
- ::S5:: Add the examples to `spec/models/group/import_spec.rb` with made-up fixtures (N4): the group and an event naming one key share one address, and every address in the file is created (`GHI-572 AC1`); an event's fields, creator and manager, with an inactive member as manager and creator (`GHI-572 AC2`); a `yes` on a canceled event and a `maybe` on a concluded one are written (`GHI-572 AC3`); one `+01:00` event and one `+02:00` event across the March change both keep their local hour (`GHI-572 AC4`); an event the model refuses, a whitespace-only name, leaves no group, member or address and names `/events/n` (`GHI-572 AC6`); a `response_requested` registration of an active member on an unconfirmed future event enqueues no job (`GHI-572 AC7`)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-01_GHI-572_import-a-groups-events.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-01_GHI-572_import-a-groups-events.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/group/import_file_spec.rb` passes, each new refusal seen failing with its one check removed from `Group::ImportFile`, and the two-spellings example seen failing with the comparison made on the raw strings
- ::V4:: `mise exec -- bin/rspec spec/models/group/import_spec.rb spec/tasks/groups_import_spec.rb` passes, each new example seen failing on its mutation: AC1 with an `Address` built per use; AC2 with the manager dropped; AC3 with registrations created through `create!`; AC4 with the offset replaced by `Z`; AC6 with the events written after the transaction block; AC7 with the registration written through `request_response`
- ::V5:: `mise exec -- bin/rubocop app/models/group spec/models/group` exits 0
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the real group's file imports cleanly, which the local test import after this issue shows.

## Open questions

None.

## Settled

None yet.
