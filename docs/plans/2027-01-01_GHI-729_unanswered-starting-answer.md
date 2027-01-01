> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: make unanswered the starting answer (#729)

## Approach

The enum loses `reserved` and `response_requested`, gains `unanswered`, and everything that told those two apart reads something else: `answer_requested_at` where the question is whether a request has gone, and the answer itself everywhere else. Code, migration and specs move in one commit, because none of them is green without the others. The documents follow in their own.

### Who owes an answer

One list, `Registration::UNSETTLED_ANSWERS` (`unanswered` and `maybe`), and one rule on top of it, `Registration#response_due?`: the answer is unsettled and the event is still open to answers. `Event.awaiting_answer_from` is the same rule across a list, built from the same constant, and `spec/models/event_spec.rb` already holds the two against each other. The clock leaves the rule, since an ended event and one ahead now ask the same members.

`events/_row` and `events/_response` read `response_due?`. The row also asks the policy before it puts the question, because a paused member's `maybe` would otherwise lose its icon to a question they may not answer.

### A member who has said yes or no

AC4 stops asking them, and `docs/AUTHORIZATION.md` still gives every member the changing of their own answer, which a member holding no role can only do on the hero card and the event screen. So the row stays there and stops being a question: the buttons stay, with the given answer lit, and the words before them state it, as "You’re coming" or "You’re not coming", and "You went" or "You didn’t go" once the event has ended. GroupMe keeps its two buttons with the chosen one lit in the same way ([screen](https://mobbin.com/screens/b699aec3-92c9-4579-af4e-820156a72176)), and Luma states "You're Going" ([screen](https://mobbin.com/screens/ef73f813-15ff-482a-b856-0c324bb96b65)). Q1 puts this to the owner.

### Nobody sets an answer to `unanswered`

A validation on `Registration`, on update, refuses an `unanswered` somebody assigned, read through `answer_came_from_user?`, which is true after any assignment and false on a loaded or saved row, rather than through a change, so posting it onto a row that is already `unanswered` is refused too. That is AC5 for every poster at once, and it leaves `RegistrationPolicy#manage_answers?` without a job (N2): it only ever decided who may write `reserved` and `response_requested`, while *Change another member's answer* is `update?`. The rule goes, with its entry in `ApplicationPolicy::WRITE_RULES`, its question in `RegistrationsController`, `Registration.answer?` and its paragraph in `docs/AUTHORIZATION.md`.

### Requests until #730, #731 and #681

`#request_response` stamps an `unanswered` member never asked, `#request_response_again` one already asked, and neither writes the answer. The roster draws the plain plane or the tinted one by `answer_requested_at` (N3), so the Send again dialog always has a time to state and its sentence for a missing one goes. The buttons and sheets keep their words, "reserved spot" included, since those issues rewrite them.

### What the screens draw

- **The tally** draws `yes`, `maybe`, `no`, then `unanswered` as `question-mark-circle` in the page's ink. The unconfirmed event status draws that glyph too until #728, which owns its move to `exclamation-circle`, so the two share it on an unconfirmed event's card between the merges.
- **A roster row** draws no icon for `unanswered`. The planes keep their own hover titles.
- **An events list row** that puts no question, on a closed event or for a paused member, keeps an icon for whatever the answer is, so an `unanswered` one draws the tally's glyph there.
- **The bookmark and the paper plane** stay in `IconsHelper::ICONS` as the glyphs of the buttons that reserve and request.

### The migration

`UPDATE registrations SET answer = 0 WHERE answer = 1`, in stored integers so a later enum cannot change what it does. #726's migration already filled `answer_requested_at` from `updated_at`, so this one leaves the time alone: a row that has none was imported or posted without any request going, and reads as never asked. Going down puts the rows that carry a time back to `response_requested`.

## Specs

- **`spec/models/registration_spec.rb`** proves AC1, AC5's rule for a changed and an unchanged row, and who owes an answer.
- **`spec/models/event_spec.rb`** proves that the list rule agrees with the row rule on events ahead, ongoing, ended and closed, and the tally's order.
- **`spec/requests/events_spec.rb`** and **`spec/requests/groups_spec.rb`** prove AC3, AC4, AC6 and AC7 on the four screens, a paused member's row included.
- **`spec/requests/registrations_spec.rb`** proves AC5 over HTTP for a member, an events administrator and the event's manager.
- **`spec/models/event/filter_spec.rb`** proves AC8, **`spec/models/group/import_file_spec.rb`** AC9, and **`spec/models/member_spec.rb`** AC10.
- **`spec/system/event_detail_spec.rb`** proves that the `unanswered` tag paints in the page's ink, and the axe checks on the same screens cover the new states.
- Examples whose only subject was telling `reserved` from `response_requested`, or `manage_answers?`, go with what they covered. The migration gets no committed spec, for the reason #726's plan gives: a later change to the column breaks it. V4 proves AC2 by script.

## Steps

- ::S1:: Add `db/migrate/20270101150000_make_unanswered_the_starting_answer.rb` (new), rewrite the enum, the one rule for who owes an answer, the refusal of `unanswered` and the request methods in `app/models`, drop `manage_answers?` and `Registration.answer?`, and move the screens, helpers, icons, filter, import schema and seeds with them, with every spec.
- ::S2:: Describe answers as ADR 0012 does in `docs/AUTHORIZATION.md` and `README.md`.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-729_unanswered-starting-answer.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2027-01-01_GHI-729_unanswered-starting-answer.md docs/AUTHORIZATION.md README.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models spec/requests spec/helpers spec/policies spec/mailers` passes. Each new or rewritten example is seen failing on a mutation of the finished code: `maybe` taken out of `UNSETTLED_ANSWERS` (AC3), the statement swapped back for the question in `events/_response` (AC4), the refusal's validation removed and then narrowed to a changed answer (AC5), the `unanswered` ink, glyph or order changed (AC6), the roster icon's `answered?` guard removed (AC7), the filter's key put back (AC8), the schema's old enum restored (AC9), the cleanup's `unanswered` half removed (AC10), and the row's policy question removed (the paused member)
- ::V4:: `mise exec -- bin/rails runner -e test <script>` exits 0 with the script under *The migration check*. It is seen exiting 1 with the `UPDATE` removed from `up`, and again with its `WHERE` removed
- ::V5:: The leftover check below exits 0. It is seen exiting 1 with one `"response_requested" => "text-info"` put back into `EventsHelper::ANSWER_INKS`
- ::V6:: `mise exec -- bin/ci` passes, browser suite included
- ::V7:: `mise exec -- bin/rspec spec/styleguide` passes, run after V6, which compiles the stylesheet it needs and never runs it

No gate covers the deploy. The new container migrates while the old one still serves, and a response requested through the old code in that moment stores a 1, which the new enum reads as nil and the events list cannot draw; running the migration's `UPDATE` again mends such a row. AC3, AC4, AC6, AC7 and AC8 change screens, so screenshots are owed after the review round, and `bin/pr-screenshots` refuses a branch whose `db/schema.rb` differs from its merge base, as this one's version line does, so they need another way.

### The migration check

```ruby
ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Migration.verbose = false
connection = ActiveRecord::Base.connection
connection.create_table(:registrations) { |t| t.integer :answer, null: false; t.datetime :answer_requested_at }
[ [ 0, nil ], [ 1, "2026-02-02 09:00:00" ], [ 1, nil ], [ 2, "2026-02-03 09:00:00" ], [ 3, nil ], [ 4, nil ] ].each do |answer, at|
  connection.execute("INSERT INTO registrations (answer, answer_requested_at) VALUES (#{answer}, #{connection.quote(at)})")
end

require Rails.root.join("db/migrate/20270101150000_make_unanswered_the_starting_answer")
read = -> { connection.select_rows("SELECT answer, answer_requested_at FROM registrations ORDER BY id") }

MakeUnansweredTheStartingAnswer.new.migrate(:up)
up = read.call
MakeUnansweredTheStartingAnswer.new.migrate(:down)
down = read.call

times = [ nil, "2026-02-02 09:00:00", nil, "2026-02-03 09:00:00", nil, nil ]
ok = up == [ 0, 0, 0, 2, 3, 4 ].zip(times) && down == [ 0, 1, 0, 2, 3, 4 ].zip(times)
abort "up #{up.inspect}, down #{down.inspect}" unless ok
```

### The leftover check

```bash
! git grep -nP '\b(reserved|response_requested|not_answered)\b|manage_answers|Registration\.answer\?|no reply|Not answered' -- app db/seeds.rb db/seeds spec config docs/AUTHORIZATION.md README.md | grep -vP 'icon :(reserved|response_requested)|_helper\.rb:\d+: +(reserved|response_requested): "|RegistrationMailer|\.response_requested\(|#response_requested\b|def response_requested|reserved spot|spots? reserved|reserved gutter'
```

What it lets through is the mailer's method, the two glyphs kept for the buttons, those buttons' own words, and a scrollbar's gutter in the stylesheet.

## Open questions

- ::Q1:: What do the group home's hero card and the event screen show a member who has said yes or no? 1. The answer buttons with their answer lit, after a statement such as "You’re coming" instead of the question, which this plan builds and recommends, since those screens are a plain member's only way to change an answer. 2. No row at all, which needs another way to change it.

## Settled

None yet.
