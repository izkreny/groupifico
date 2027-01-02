> 🤖 Written by AI --- read/modified by izkreny! 🤓

# 0012. Registration answers

## Status

Accepted, 2026-12-21. Replaces, for `Registration`, the plan ADR 0008 makes under "The pattern carries over to `Event` and `Registration`", and ADR 0008's `## Amendments` points here.

Records what #715 decided about what a registration holds. The owner settled each question on #716 after research on Mobbin and the web and an inventory of every reader of the column; the questions and their answers, Q1 to Q17, are under `## Settled` in `docs/plans/2026-12-20_GHI-715_evaluate-registration-statuses.md`.

## Context

A registration is one member's place on one event. Its `status` column holds five values in one integer enum: `reserved` and `response_requested`, which whoever fills the event writes, and `yes`, `maybe` and `no`, which are the member's own answer. Two questions share one column, and the screens disagree about them. The group home's hero card and the event screen ask a member whose place is `reserved` whether they are coming, while the events list row and To do ask only a member whose status is `response_requested`. A `maybe` cannot be asked again, because a request moves only a `reserved` place. `updated_at` stands in for the time a response was requested, which holds only while nothing else writes the row. And once an event has ended, the same column records whether the member went (#159).

The established models keep the two questions apart:

- **iCalendar puts the answer and the ask on one attendee as two parameters.** [RFC 5545](https://www.rfc-editor.org/rfc/rfc5545) gives `PARTSTAT` the values `NEEDS-ACTION`, `ACCEPTED`, `DECLINED`, `TENTATIVE` and `DELEGATED` for an event, and says "Default is NEEDS-ACTION". `RSVP` is separate: §3.2.17's Description reads "The parameter identifies the expectation of a reply from the calendar user specified by the property value" and "This parameter is used by the "Organizer" to request a participation status reply from an "Attendee"", and its default is `FALSE`.
- **Every product read names "no answer yet" as a value of its own:** Google Calendar's `needsAction` ([events](https://developers.google.com/workspace/calendar/api/v3/reference/events)), Microsoft Graph's `notResponded` ([responseStatus](https://learn.microsoft.com/en-us/graph/api/resources/responsestatus?view=graph-rest-1.0)), Meetup's `HAVENT`, Spond's "Unanswered" ([features in events](https://help.spond.com/app/en/articles/129730-features-in-events)), and a null status in TeamSnap's SDK ([availabilities](https://github.com/teamsnap/teamsnap-javascript-sdk/blob/main/src/collections/availabilities.coffee)).
- **On Mobbin, every app that keeps a list of whom it asked shows "not answered" as a state of its own**, under no shared name: "Not responded" in WhatsApp, "Pending" in GroupMe, "No Response" in Givingli, "awaiting" in Google Calendar, "Invited" in Partiful and Luma. Luma keeps the invitation as a record apart from the guest's status ([Invite Stats](https://mobbin.com/screens/7c478164-aefb-47e3-a6dd-195d0a7c12b6)), and Partiful's automatic reminders reach invited guests and, in one variant, maybe guests before a deadline ([flow](https://mobbin.com/flows/bf3c7669-cbbf-4e90-b2ff-2e100a24f782)).
- **A re-request does not reset an answer in iTIP**: [RFC 5546](https://www.rfc-editor.org/rfc/rfc5546) §3.2.2.7 asks attendees for "their current status" again. [RFC 6638](https://www.rfc-editor.org/rfc/rfc6638) §3.2.8 requires the reset to `NEEDS-ACTION` on a reschedule, and lets a server allow the organizer to reset it at any other time, such as to re-invite attendees.

## Decision

### The column holds the member's answer, and is named for it

`registrations.status` becomes `registrations.answer`, an integer enum written out as `{ unanswered: 0, yes: 2, maybe: 3, no: 4 }`, not null, with `unanswered` as its default. `reserved` goes: a registration existing already holds the member's place.

`unanswered` is a value rather than an empty column, because a comparison such as `answer != 'yes'` silently leaves out null rows. It is not `not_answered`, because Rails would generate `not_not_answered` as its negative scope, and it claims nothing about anyone having asked, which "no reply" and "not answered yet" both do. It is the word on screen too, and the events filter's `not_answered` key follows it.

The integers are written out, as `Member`'s status is, so `yes`, `maybe` and `no` keep the values they are stored under today and `reserved`, already 0, becomes `unanswered` without a write.

### Nobody sets an answer back to `unanswered`

`unanswered` is the starting value only. Once anyone has chosen `yes`, `maybe` or `no`, the answer moves between those three, a manager's correction (#530) included.

### Being on the list is being asked

A registration means its member may answer, so every screen that shows them the event asks them: the group home's hero card, the event screen, the events list row and To do. A member owes an answer while it is `unanswered` or `maybe`, until it is a yes or a no, because a yes or a no is the answer the app is after. `maybe` stays a value of its own, since somebody chose it.

One rule decides who owes an answer, where `Registration#response_due?`, `Event.awaiting_answer_from` and `events/_response` each decide it their own way today.

### A request is an email, stamped with its time

`answer_requested_at`, a nullable time, records when the last request went, and empty means none has. A request emails the member and sets the time. It may go to any active member on the list whose answer is `unanswered` or `maybe`, as often as needed, on an event still open to answers: Send again is the same action, and the bulk request reaches everyone who has not said yes or no.

The time is what the roster's request dialog and the "Asked 3 days ago" line of #382 read, which `updated_at` stops carrying once an answer can overwrite the row.

#642's request without email goes. Its point was putting the event on To do, which being on the list now does, so the request sheets lose their switch and the alert that copies the To do link.

### What the screens draw

The tally on the hero card, the event screen and the To do row draws `unanswered` as `question-mark-circle` in the page's ink, beside the coloured `yes`, `maybe` and `no`. The unconfirmed event status moves to `exclamation-circle`, since an unconfirmed event is waiting on somebody to confirm it, and so one glyph never carries two meanings on one card. The options were compared on a design canvas.

A roster row with no answer buttons draws its answer's icon, `unanswered` as the tally's `question-mark-circle`, so no row is left blank. A row with the buttons draws no icon for `unanswered`, since no lit button says it, and the paper plane stands wherever a request can be sent. The plane is muted while `answer_requested_at` is empty and tinted in info once a request has gone. Every press asks for confirmation first, the first request included, because each one sends an email, and the dialog of a tinted plane says when the last one went.

### After the event, the answer is whether they went

Once an event has ended, the same column says whether the member went, with only yes or no offered, as #159 shipped it. There is no attendance record of its own. Until #480's history lands, an answer corrected after the event overwrites what was said before it.

### A history, without a state machine

#480 keeps a row per answer change, with who made it and when, and no state machine: `yes`, `maybe` and `no` may follow one another freely, and the two rules, nobody setting an answer back to `unanswered` and an event still open to answers, stay validations. When somebody was asked and how an answer moved are left to that history and to notifications (#147). ADR 0008's plan for `Event` stands.

### Existing rows and the import file

The migration rewrites only `response_requested` rows, each to `unanswered` with `answer_requested_at` taken from its `updated_at`. No `yes`, `maybe` or `no` row is touched.

A group import file takes the new format only: an `answer` key holding `unanswered`, `yes`, `maybe` or `no`. An older file is converted before it is imported again. The form parameter is renamed with the column.

## Alternatives considered

**An `answered_at` time**, so that an asked `maybe` owes an answer only while the request is newer than the answer, as Microsoft Graph's `time` and JSCalendar's `scheduleUpdated` ([RFC 8984](https://www.rfc-editor.org/rfc/rfc8984)) record one. Not taken: a `maybe` is meant to be chased until it is a yes or a no, and the history and notifications will answer the rest.

**Resetting the answer to `unanswered` on a new request**, as a CalDAV server must after a reschedule. Not taken: the tally would lose the maybe until it came back.

**Prompting only a member somebody has asked.** Not taken: a place on the list is the invitation, and a request is only the email.

**An `answer_requested` flag instead of a time.** Not taken: it costs the same column and loses the time two screens show.

**Keeping the name `status`.** Not taken: the column holds nothing but the answer, and `registration.status` beside `member.status` reads as one thing.

**Renumbering the enum densely, or storing strings.** Not taken: the first rewrites every real answer, and the second breaks with every other enum in the application.

**Reading the old import format as well.** Not taken: the file the import was built for has already been imported, and the import's own spec fixtures move to the new format with it.

**An attendance record apart from the answer**, as Meetup and Luma keep. Not taken for now: the history keeps what was said before the event, which is what a separate record would add.

## Consequences

**`docs/AUTHORIZATION.md` and the README describe the old column**, and change with it. `RegistrationPolicy#manage_answers?` guarded writing `reserved` and `response_requested`; with neither left and nobody writing `unanswered`, whether it keeps a job is the implementing issue's to establish against that file's tables. Requesting a response stays the registering row, `RegistrationPolicy#create?`.

**A paused or inactive member's cleanup reads `unanswered`** where it reads `reserved` and `response_requested` today, in `Member::Statuses`.

**The confirmation before a first request is new behaviour**, since the plain plane sends on one press today.

**Until #480 lands, nothing records when an answer changed or who changed it**, and the tinted plane's time is the only trace of a request.
