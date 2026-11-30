> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: check a group import file (#571)

## Approach

The group import file is described once, as a JSON Schema (draft 2020-12) at `config/schemas/group_import.json` (new), a data file beside the app's other configuration rather than Ruby, so the same file can be read by any JSON Schema tool. `Group::ImportFile` in `app/models/group/import_file.rb` (new), shaped after `Member::Import`, takes the file's text, parses it and checks it against the schema with the `json_schemer` gem, and answers `valid?` and `errors`, each error a `Data` of its JSON pointer and message. A file that does not parse yields one error carrying the parser's message, which names the line (AC4). #478's importer will call the same class before writing anything, so the check lives in the model and the rake task only prints it.

`groups:check` in `lib/tasks/groups.rake` (new) reads the file on standard input, the way `members:import` does, prints "Valid." and exits `0` (AC2), or prints one line per error and aborts non-zero (AC3). It writes nothing.

The schema follows #571's N1 field by field. Every object sets `additionalProperties: false`, so a misspelt optional key such as `frist_name` fails the check rather than being dropped silently by the importer, since only `email` is required of a member (AC5). Enums are written out in the schema; history statuses are `active`, `paused` and `inactive` only, because no history starts or moves into `invited`. `format: date-time` holds event times to RFC 3339, which requires an offset (AC7), and json_schemer asserts formats by default. Lengths match the models (N4): `Event`'s description validates at 25,000 though its column allows 100,000.

### Why the enum examples compare against the models

AC6 defines a valid value as one "the app knows", and the app's knowledge is the models' enums and `Role::NAMES`. So the examples that guard drift compare the schema's lists with those, which is the specification here rather than a value computed by the code under test; a hand-written list in the spec would be a third copy that drifts with neither.

## Steps

- ::S1:: Add the gem, its own commit: `mise exec -- bundle add json_schemer` in the default group, since the check runs in production, then read the `Gemfile.lock` diff to confirm only `json_schemer` and its runtime dependencies (`hana`, `regexp_parser`, `simpleidn`, `bigdecimal`) moved
- ::S2:: Add `config/schemas/group_import.json` (new) and `app/models/group/import_file.rb` (new) with `valid?` and `errors`
- ::S3:: Add `lib/tasks/groups.rake` (new) with `groups:check`
- ::S4:: Add `spec/models/group/import_file_spec.rb` (new) with a valid minimal file shared by `let`, and examples: the schema validates against the 2020-12 metaschema; a `format` other than `1` fails (`GHI-571 AC1`); a member with only `email` and one history row is valid (`GHI-571 AC5`); a history status `invited`, an unknown event status, category and registration status, and a role outside `Role::NAMES` each fail, and the schema's lists equal `Event.statuses`, `Event.categories`, `Registration.statuses`, `Group.group_types` and `Role::NAMES` (`GHI-571 AC6`); an event `starts_at` without an offset fails and one with an offset passes (`GHI-571 AC7`); a file with two errors yields both, with their pointers (`GHI-571 AC3`); text that does not parse yields one error naming its line (`GHI-571 AC4`); an unknown key on a member fails (`GHI-571 N1`); a group name of 251 characters fails (`GHI-571 N4`)
- ::S5:: Add `spec/tasks/groups_check_spec.rb` (new): a valid file prints "Valid." and changes no record count (`GHI-571 AC2`); a file with two errors prints both lines with their pointers and raises `SystemExit` (`GHI-571 AC3`); text that does not parse prints the parser's line and raises `SystemExit` (`GHI-571 AC4`)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-30_GHI-571_check-a-group-import-file.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-30_GHI-571_check-a-group-import-file.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/group/import_file_spec.rb spec/tasks/groups_check_spec.rb` passes, each rejection example seen failing with its one rule removed from the schema: `format`'s `const` (AC1), the history status `enum` (AC6), `format: date-time` on `starts_at` (AC7), the member's `additionalProperties: false` (N1), the group name's `maxLength` (N4); the AC5 example seen failing with `first_name` added to the member's `required`; the AC3 examples with `errors` cut to its first entry; the AC4 examples with the parse error's message replaced by a fixed string; the metaschema example with `required` written as a string; the AC2 example on the task printing nothing
- ::V4:: `mise exec -- bin/rubocop app/models/group lib/tasks/groups.rake spec/models/group spec/tasks` exits 0
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the error lines read clearly to someone fixing a file by hand, which is the owner's to judge on a real file.

## Open questions

None.

## Settled

None yet.
