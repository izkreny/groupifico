> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: give emails larger text and buttons (#600)

## Approach

The mailer layout's empty `<style>` block gets `body { font-size: 16px; }` (N1), and a new `MailerHelper#mail_button_to(name, url)` draws the main link of each email as an `<a>` carrying its background colour, text colour, padding, rounded corners, `display: inline-block` and `text-decoration: none` inline (N2). The colours are the light organic theme's primary pair as literal hex, `#8c491a` on `#f9f4ed`, because mail clients do not read the stylesheet's custom properties; the helper's WHY comment says so. `ApplicationMailer` declares `helper MailerHelper`, since a mailer reaches only the helpers it names, as `RegistrationMailer`'s `helper EventsHelper` shows.

Each HTML template moves its link into a paragraph of its own, drawn by the helper, and the sentences that followed it inline become their own paragraph, losing the trailing period after the link; no words change (N4). The response-requested email's link has the URL as its words today, so its button takes the words the text part already puts before the colon, "Answer on the event's page" (Q1). Its text part puts the URL on its own line under those words, the one text-part change, so all four match AC4 (Q2).

## Steps

- ::S1:: `app/views/layouts/mailer.html.erb`: the `<style>` block holds `body { font-size: 16px; }`
- ::S2:: `app/helpers/mailer_helper.rb` (new): `mail_button_to(name, url)` returning `link_to` with the button's inline styles; `app/mailers/application_mailer.rb` declares `helper MailerHelper`
- ::S3:: The HTML templates of `sign_in_mailer/link`, `sign_up_mailer/link`, `member_mailer/invitation` and `registration_mailer/response_requested` draw their main link with `mail_button_to` in a paragraph of its own, words unchanged except Q1's
- ::S4:: `app/views/registration_mailer/response_requested.text.erb`: the URL moves to the line under "Answer on the event's page:"
- ::S5:: Each of the four mailer specs under `spec/mailers/` gains three examples, each with a `WHY: GHI-600 AC{n}` comment: AC1, the HTML part sets `body { font-size: 16px; }`; AC2 and AC3, the main link found by its words and href carries `background-color`, `color`, `padding` and `border-radius` in its `style`, and the HTML part holds no `<img>`; AC4, the text part shows the words, a colon and the URL on the next line

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-600_email-text-and-buttons.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-600_email-text-and-buttons.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/mailers` passes; the AC1 and AC2 examples first seen red against the pre-change templates and layout, the response-requested AC4 example seen red against the pre-change text part, the other three AC4 examples seen red with each text template's URL joined onto its words' line, and the AC3 facet seen red with an `image_tag` added to the helper's link
- ::V4:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see how a real mail client draws the button: Outlook for Windows desktop shows it as coloured link text (N3), and a client's dark mode may recolour it. AC5 is the owner's look, on headless shots of the four rendered HTML parts posted with the PR's screenshots, since nothing in the app shows a mail.

## Open questions

None.

## Settled

- ::Q1:: Which words should the response-requested email's button carry until #601 renames it "Answer"? Decided: "Answer on the event's page", the words its text part puts before the colon.
- ::Q2:: Should the response-requested text part put its URL on the line under the words, as AC4 asks, against the Overview's "stay as they are"? Decided: yes.
- ::Q3:: Rescoped after the review round, on the owner's word: every button is centred, and the response-requested email joins the event's name and its date with "on" in both parts, both bold in the HTML part; the issue carries both as AC6 and AC7.
- ::Q4:: On the owner's word after the screenshots, the invitation's button reads "Sign in to join" in both parts, in place of "Sign in to answer"; #601 adds the group name.
