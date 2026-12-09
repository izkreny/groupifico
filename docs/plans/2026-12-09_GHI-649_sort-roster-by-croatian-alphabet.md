> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: sort the event roster by the croatian alphabet (#649)

## Approach

`Event#roster` in `app/models/event.rb` stops sorting loaded registrations in Ruby and asks SQL for the order instead, from `registrations.preloaded.joins(:member)` (N1):

- By name, `merge(Member.alphabetically)`, which orders by `members.sort_key` and then `members.id`, the order the members list uses since #614.
- By status, `in_order_of(:status, statuses, filter: false)` ahead of that name order, where `statuses` stays the list the method builds today, the answers and then the two unanswered statuses reversed (N2). `filter: false` so a status added later still lists, last, rather than dropping off the roster.
- Descending, `reverse_order`, which reverses every ordering term, the status `CASE` included, so the whole list turns round (AC3).

It ends in `.to_a`, so both readers, `app/views/events/_roster.html.erb` and `app/views/events/_list_fields.html.erb`, keep getting an Array and the partial's `any?` costs no second query. The event form's list follows the same order as a result, which it should. The comment above the method loses its "sorted after loading" paragraph, which becomes false.

## Steps

- ::S1:: Order `Event#roster` in SQL as above, checking `.to_sql` once for table-qualified `status` and `id` and the enum's integers in the `CASE`; in `spec/models/event_spec.rb` add examples for AC1, AC2 and AC3 on Croatian names, each tagged `GHI-649 AC{n}` in a `WHY:` comment; one `feat:` commit

Every new example is built so the pre-fix byte order gets it wrong: AC1's sets hold Čačić and Ćurić beside Cvitan, Đurić beside Dukić and Džaja, and Ljubić beside Lukić; AC2's statuses each hold names created out of order with a diacritic among them; AC3's status order covers two statuses with two members in one of them, so a reversal of the statuses alone fails it.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-09_GHI-649_sort-roster-by-croatian-alphabet.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-09_GHI-649_sort-roster-by-croatian-alphabet.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb` passes, every new AC1, AC2 and AC3 example watched failing against the pre-fix `sort_by` on `full_name.downcase`, and the AC3 status-order example again on `reverse_order` applied before the name order is merged
- ::V4:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see a database whose members have no key yet, which lists the roster in id order within each status until `bin/rails members:rekey` runs there; production re-keys on boot since #614. Whether the order reads right on real names stays the owner's call.

## Open questions

None.

## Settled

None yet.
