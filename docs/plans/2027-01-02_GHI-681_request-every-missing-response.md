> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: request every missing response at once (#681)

## Approach

The bulk request keeps its route, its controller and its sheet. What changes is whom it asks: everybody active on the list who owes an answer, instead of those who are unanswered and were never asked. The offer, the sheet's count and the send already read one private set in `app/models/event.rb`, so widening that set moves all three together.

### Whom the request reaches

`Event#active_members_unrequested_registrations` becomes `#active_members_unsettled_registrations`: `Registration::UNSETTLED_ANSWERS` on an active member, whatever `answer_requested_at` holds. `Event#anyone_left_to_request?`, `#left_to_request_count` and `#request_all_responses` keep their names, which stay true.

`Registration#request_response` asks `response_due?`, the one rule for who owes an answer, and that the member is active. So it accepts a `maybe` and a member already asked, and writes `answer_requested_at` each time. The answer itself is never written, so a `maybe` stays one.

`Registration#request_response_again` stays for the row, whose controller tries it first and words its notice by it; merging the two is #730. Until then a row's endpoint can ask a `maybe`, which no paper plane offers.

### What else the wider rule reaches

`Event#fill_list` reserves and then calls the same bulk request, for the new event form and the empty roster. On the lists those two are offered for, nobody has answered or been asked, so they ask the same members as today. An empty roster's page left open while somebody else fills the list now asks the members on it again when its sheet is confirmed, where it used to skip those already asked. The press says it emails every active member, so that is left as it is.

### The button and its sheet

`app/views/events/_list_filling.html.erb` takes the new label and both of the sheet's sentences, which name who is asked: "Every active member on the list who is unanswered or said maybe gets an email asking for their response.", and with the switch off "Every active member on the list who is unanswered or said maybe has the event on their To do. Nobody gets an email." The switch stays until #731.

The label measures 227px, less than the empty list's 284px one, which the row's 36rem breakpoint is set by, so the breakpoint stays. On a 320px phone the new label fits one line of the 256px row, where the old one wrapped onto two.

### Proof

- **`spec/models/registration_spec.rb`** proves that one request reaches a `maybe` and a member already asked, moves the time and leaves the answer (AC3, AC4), and reaches no yes or no (AC5).
- **`spec/models/event_spec.rb`** proves the same across a list, with the count and the offer (AC1, AC2, AC3, AC4, AC5).
- **`spec/requests/events_spec.rb`** proves who is offered the button and what its sheet says (AC1, AC2), and **`spec/requests/events/response_requests_spec.rb`** the press's emails, notice and redirect (AC3).
- **`spec/system/event_detail_spec.rb`** proves that the press opens the sheet and sends nothing (AC2), that confirming lands back on the event (AC3), that closing sends nothing (AC6), and the layout (AC7).

Examples that state the old rule, such as a `maybe` left unasked or no offer once everybody was asked, are rewritten to the new one.

## Steps

- ::S1:: Widen the set in `app/models/event.rb` and the guard in `app/models/registration.rb`, with the model specs and `spec/requests/events/response_requests_spec.rb`.
- ::S2:: Give the roster's button its label and its sheet's words in `app/views/events/_list_filling.html.erb`, and the label to `app/helpers/styleguides_helper.rb` and the styleguide's button samples, with the request and system specs.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-02_GHI-681_request-every-missing-response.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2027-01-02_GHI-681_request-every-missing-response.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb spec/models/registration_spec.rb spec/requests/events_spec.rb spec/requests/events spec/requests/registrations` passes. Every new or rewritten example is seen failing, on the `app/` of `main` or, where it passes there, on a mutation of the finished code: the active member clause dropped from the set and from the guard, and then `UNSETTLED_ANSWERS` widened to every answer (AC5); `open_to_answers?` taken out of `Event#anyone_left_to_request?` and `may_fill` off `anyone_to_request` in the partial, for the examples that say the button is not offered (AC1)
- ::V4:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes. The renamed examples are seen failing on the `app/` of `main`, the desktop layout ones also with the row's breakpoint raised to 40rem, and the phone ones with it lowered to 20rem (AC7)
- ::V5:: `! git grep -n "every reserved spot" -- app spec` exits 0. It is seen exiting 1 before S2
- ::V6:: `mise exec -- bin/ci` passes, browser suite included
- ::V7:: `mise exec -- bin/rspec spec/styleguide` passes, run after V6, which compiles the stylesheet it needs and never runs it

No gate sees how the sheet's new sentences read, nor whether asking a `maybe` again feels right to the member who gets the email. AC1, AC2 and AC7 change a screen, so screenshots follow the review round.

## Open questions

None.

## Settled

None yet.
