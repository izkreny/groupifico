> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rename the registration status to answer (#727)

## Approach

One migration renames the column with `rename_column`, and everything that reads or writes it follows in the same commit, because the column, the enum, the form parameter and the specs cannot be green apart. The enum keeps its five values, their integers and its default: #729 changes those. The import file's key moves in a commit of its own, and so do the documents.

### What is renamed

- **The enum** becomes `enum :answer`, so `Registration.statuses` becomes `Registration.answers`, which holds all five values beside `Registration::ANSWERS`, which holds the three a member gives. #729 is what brings the two together, so no name is invented for the meantime.
- **The form parameter** becomes `registration[answer]`, in `RegistrationsController` and in the buttons of `events/_response` and `events/_roster`.
- **The helpers that only ever read a registration** are renamed with it: `registration_status_label` becomes `registration_answer_label`, and `status_ink` with `STATUS_INKS` becomes `answer_ink` with `ANSWER_INKS`.
- **`IconsHelper#status_icon`** reads `record.status` for events and registrations alike. It stays for events, and the roster and the events list row call a new `answer_icon(registration)` beside it.
- **`Event::Filter::STATUSES`** maps the filter's own picks onto stored values, and that class already has an `ANSWERS`, so it becomes `STORED_ANSWERS`.
- **Two queries hold both meanings**: in `Member::Statuses#remove_registrations_from_the_start_date` and in `Event.awaiting_answer_from` the event's `status` stays and the registration's moves.

### What keeps the name `status`

- **`Event::ROSTER_ORDERS`' `status`** is the value of a permanent cookie and of a URL parameter rather than the column. Renaming it would put every browser that remembers the order back on the name order, which is a change in behaviour. Only the column `Event#roster` sorts by moves.
- **The import file's `format`** stays `1`. A file in the old shape is refused by name without a new version, since the schema requires `answer` and allows no other key.
- **Plans and decision records** already on `main` describe the code of their day.

### What a member could notice

A posted value the enum does not know is refused with "Answer is not included in the list" where it said "Status is not included in the list". No button posts one.

## Specs

- **`spec/models/registration_spec.rb`** proves AC1 through its enum example, which reads the column's type from the database. No example asserts that `status` is gone.
- **`spec/requests/registrations_spec.rb`** proves that the answer saves, and the button examples in `spec/requests/events_spec.rb` and `spec/requests/groups_spec.rb` prove that each screen posts `registration[answer]`, which together are AC2. The system specs press those buttons in a browser.
- **`spec/models/group/import_spec.rb`** proves that the value is imported from `answer`, and `spec/models/group/import_file_spec.rb` gains the one new example, that a registration carrying `status` is refused, for AC3.
- Every other spec changes only where it names the column, and the event's and the member's `status` on the same line stay.

## Steps

- ::S1:: Add `db/migrate/20270101120000_rename_registration_status_to_answer.rb` (new), run it so `db/schema.rb` and the annotations follow, and rename the enum, the form parameter and every reader in `app/` and `db/seeds`, with their specs.
- ::S2:: Move the import file's key to `answer` in `config/schemas/group_import.json`, `Group::Import` and `spec/fixtures/files/group_import.json`, with the specs for AC3.
- ::S3:: Name the column `answer` in `docs/AUTHORIZATION.md` and in the entity diagram of `README.md`.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-727_rename-status-to-answer.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2027-01-01_GHI-727_rename-status-to-answer.md docs/AUTHORIZATION.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models spec/requests spec/helpers spec/policies` passes. The new AC3 example is seen failing against the `config/schemas/group_import.json` of `main`, which accepts the file, and the button examples are seen failing with the parameter in `events/_response` put back to `status`.
- ::V4:: The leftover check below exits 0. It is seen exiting 1 on `main`.
- ::V5:: `git diff --exit-code -I'version: ' -I't\.integer "(status|answer)", null: false$' origin/main -- db/schema.rb` exits 0, so the table SQLite rebuilds for a rename lost no index and no foreign key. It is seen exiting 1 with an index line of the table deleted.
- ::V6:: `mise exec -- bin/rspec --dry-run` counts exactly one example more than it does on `main`, compared with `test`, so no example was dropped on the way
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

No gate covers the deploy. The new container migrates when it boots, while the old one still serves, so for that moment the old code asks for a column that is gone and any screen that reads registrations fails, and going back to the previous image needs the migration rolled back first. A page left open across the deploy still posts `registration[status]`, which is refused as a bad request until the page is reloaded.

No criterion changes what a screen shows, so no screenshots are owed.

### The leftover check

```bash
! git grep -nP 'status"?:? *(=> *)?(%[iw]\[ *|[:"])(reserved|response_requested|yes|maybe|no)\b|Registration\.statuses|registration\[status\]|\bregistration(\.reload)?\.status\b|status_ink|STATUS_INKS|registration_status_label' -- app db/seeds.rb db/seeds spec config
```

No event or member status shares a value with a registration, which is what lets the check tell them apart.

## Open questions

None.

## Settled

None yet.
