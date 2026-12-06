> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: name who asked in response emails (#602)

## Approach

`RegistrationMailer.response_requested` takes the asking member as a second argument, so the job carries the member's global id and no column is needed (N1). The mailer resolves the name once: the asker's full name, else the event's manager's (`events.manager_id`, the `manager` column `docs/AUTHORIZATION.md` describes, which is what AC3 calls the Events manager), else the group's name (AC3, AC4). Both templates open with that name where they open with `@group.name` today, and the subject keeps the group (AC5).

`Registration#request_response` and `#request_response_again` take `by:` and hand it to the mailer, and `Event#request_all_responses` and `Event#fill_list` take `by:` and hand it to each registration. It defaults to nil, which is the path with no person behind it that AC3 and AC4 describe (N2); every controller passes `Current.member`.

The callers are `Registrations::ResponseRequestsController` (a roster row's paper plane and Send again, AC1 and AC2), `Events::ResponseRequestsController` (Request all, AC1), `Events::ListFillingsController` (the empty roster's Request all, AC1) and `EventsController#create` (the form's request option, AC1). `ListFillingsController` is not named in N1, but it reaches the same email through `fill_list`, so AC1 covers it.

## Steps

- ::S1:: Give `RegistrationMailer.response_requested` its asker argument and the name fallback, open both `app/views/registration_mailer/response_requested.html.erb` and `.text.erb` with the resolved name, and have `Registration#request_response`, `#request_response_again`, `Event#request_all_responses` and `Event#fill_list` take `by:` and pass it on; add the AC1, AC3, AC4 and AC5 examples to `spec/mailers/registration_mailer_spec.rb`, update the existing examples there to the new signature, and turn the `.with(registration)` assertions in `spec/models/registration_spec.rb` and `spec/models/event_spec.rb` into ones that pass `by:` and expect the member with the registration; one `feat:` commit
- ::S2:: Pass `Current.member` from `Registrations::ResponseRequestsController`, `Events::ResponseRequestsController`, `Events::ListFillingsController` and `EventsController#create`, with one example per path asserting the mail is enqueued with the signed-in member: a roster row and Send again in `spec/requests/registrations/response_requests_spec.rb` (AC1, AC2), Request all in `spec/requests/events/response_requests_spec.rb`, the empty roster's Request all in `spec/requests/events/list_fillings_spec.rb`, and the form's request option in `spec/requests/events_spec.rb` (AC1); one `feat:` commit

Every example that proves a criterion carries a `GHI-602 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-602_name-asker-in-emails.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-602_name-asker-in-emails.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/mailers/registration_mailer_spec.rb` passes, the AC1 and AC3 examples watched failing against the pre-fix mailer, which takes no asker and names the group; the AC4 example watched failing on the mutation that drops the group fallback, and the AC5 example on the mutation that puts the resolved name in the subject
- ::V4:: `mise exec -- bin/rspec spec/models/registration_spec.rb spec/models/event_spec.rb` passes, the updated `by:` examples watched failing against the pre-fix models, which take no `by:`
- ::V5:: `mise exec -- bin/rspec spec/requests/registrations/response_requests_spec.rb spec/requests/events/response_requests_spec.rb spec/requests/events/list_fillings_spec.rb spec/requests/events_spec.rb` passes, each new example watched failing against the pre-fix controller of its path, which enqueues the mail without the member
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see how the email reads in a real mail client; the mailer spec builds the message from records it was handed, so the job's own load of the member by global id is covered only by `Member.find` loading one record alone, which strict loading never raises on.

## Open questions

- ::Q1:: AC1 writes the sentence as "{event name}, {event date and time}", while #600's AC7 joins the two with "on", with both bold in the HTML part, and a spec holds it. The asker is what this issue changes, so the plan keeps "on" and changes only the sentence's opening name; say if the comma is meant to replace it.

## Settled

None yet.
