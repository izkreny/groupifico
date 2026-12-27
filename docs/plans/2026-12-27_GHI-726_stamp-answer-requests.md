> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: stamp when an answer was requested (#726)

## Approach

`registrations` gains a nullable `answer_requested_at`. `Registration#request_response` writes it in the same update that moves the status, and `#request_response_again` touches it where it touches `updated_at` alone today. The roster row, the bulk request and the new event form all reach the first method, so no other request path changes. A request with the email switched off is stamped too, because AC1 names every request and #731 is what removes that switch.

`EventsHelper` reads the new column in place of `updated_at`. N1 calls that helper `answer_requested_at`, while the code names it `response_requested_at`. It keeps its name here, since no criterion asks for a rename.

### A requested row with no time

`time_ago_in_words` raises on nil, and a row can be `response_requested` without any request having gone:

- `Group::Import` inserts the status from the file.
- `RegistrationsController#update` lets a manager post the status, though no screen offers it.

The Send again dialog then says "No request has gone out yet.", which is what ADR 0012 has an empty column mean. Stamping those rows instead would record a request nobody sent. The case ends with #729, where the tinted plane is read from the column itself.

The seeds create requested rows directly too. They stamp them, so the sample data and the styleguide show the dialog's usual sentence.

### The migration

The backfill is SQL inside `up_only`, as `db/migrate/20261001120000_add_first_signed_in_at_to_users.rb` does it, with the status written as its stored integer because #727 and #729 rename and rewrite the enum. It gets no committed spec for the same reason: a spec that inserts a `status` breaks as soon as #727 lands. V4 proves it by script instead.

## Specs

- **`spec/models/registration_spec.rb`** proves AC1 for a single request, with and without the email, and AC2. The two examples that read `updated_at` move to the new column.
- **`spec/models/event_spec.rb`** proves AC1 for the bulk request and for the new event form's list filling, and that a row the bulk request leaves alone keeps an empty time.
- **`spec/requests/events_spec.rb`** proves AC3 on the rendered dialog, by touching the row a day after its request, and proves the sentence for a row with no time.

## Steps

- ::S1:: Add `db/migrate/20261227120000_add_answer_requested_at_to_registrations.rb` (new) with the column and its backfill, and run `mise exec -- bin/rails db:migrate` so `db/schema.rb` and the annotations follow. Add the column to the entity diagram in `README.md`.
- ::S2:: Stamp the time in `Registration#request_response` and `#request_response_again`, with the model specs for AC1 and AC2.
- ::S3:: Read the time in `app/helpers/events_helper.rb` and `app/views/events/_request_again.html.erb`, with its sentence for an empty one, stamp the requested rows in `db/seeds.rb`, and add the request specs for AC3.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-27_GHI-726_stamp-answer-requests.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-27_GHI-726_stamp-answer-requests.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/registration_spec.rb spec/models/event_spec.rb spec/requests/events_spec.rb` passes. With the column in place, the AC1 and AC2 examples are seen failing against the `app/` of `main`, and so is the AC3 example, which there states the later write's day. The bulk request's unasked row is seen failing with every row of the event stamped, the refused resend's unmoved time with the guard dropped from `request_response_again`, and the empty time's sentence with the partial's condition removed.
- ::V4:: `mise exec -- bin/rails runner -e test <script>` exits 0 with the script under *The backfill check*. It is seen exiting 1 with the `UPDATE` removed from the migration and again with its `WHERE` removed.
- ::V5:: `capped -p mise exec -- bin/ci` passes, browser suite included, on whichever group `capped status` names free

No gate runs the backfill on production's rows. `bin/pr-screenshots` refuses a branch whose `db/schema.rb` differs from its merge base, as this one's does, so the screenshots after the review round need another way.

### The backfill check

```ruby
ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Migration.verbose = false
connection = ActiveRecord::Base.connection
connection.create_table(:registrations) { |t| t.integer :status, null: false; t.timestamps }
(0..4).each { |status| connection.execute("INSERT INTO registrations (status, created_at, updated_at) VALUES (#{status}, '2026-01-01 09:00:00', '2026-02-0#{status + 1} 09:00:00')") }

require Rails.root.join("db/migrate/20261227120000_add_answer_requested_at_to_registrations")
AddAnswerRequestedAtToRegistrations.new.migrate(:up)

found = connection.select_rows("SELECT status, answer_requested_at FROM registrations ORDER BY status")
expected = [ [ 0, nil ], [ 1, "2026-02-02 09:00:00" ], [ 2, nil ], [ 3, nil ], [ 4, nil ] ]
abort "found #{found.inspect}" unless found == expected
```

## Open questions

None.

## Settled

None yet.
