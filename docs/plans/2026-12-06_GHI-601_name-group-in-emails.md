> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rewrite emails to name their group (#601)

## Approach

`SignInMailer#link` works out `{group names}` once and uses it in the subject and in both parts' button words. First it looks for a group in `return_to`. It parses the value as a URI and runs its path through `Rails.application.routes.recognize_path`. The join page, `join_requests#new`, gives the group whose join link the query string's `token` names, through `JoinLink.find_by_token`. An invitation, `groups/invitations#show`, gives the group its `group_id` names. Any other path, an unroutable one or a malformed URI gives nothing, and the mail still goes out (N1).

If `return_to` gives no group, the mailer lists the person's `active` memberships through a new `Member.longest_first` scope. It orders by the earliest `starts_on` among each member's `active` status changes, with the member id breaking a tie (N2). It deliberately does not use `User#current_memberships`, which includes paused members. The names are joined by a private method in the mailer: one name alone, two with " and ", three or more as the first two followed by ", ..." (N3). With no group from either source, the brand name stands in (AC4).

The other three emails only get new wording. The sign-up subject reads "Finish starting {group name}". The invitation's subject and button name the group, and its opening sentence goes. The response-requested button reads "Answer", and its sign-in sentence is replaced (N5). Each text part's first line is the button's words and a colon, with the bare URL on the next line (AC8).

## Decisions

- **The brand comes from the mailer's own host: `Brand.new(default_url_options[:host]).name`.** Every sign-in mail is sent through `deliver_later`, and a job has no request, so `Current.brand` always answers "Groupifico" there, under a From that says "Chorifico". The mailer's host is `chorifico.com` in production, which matches both the From and the links. Passing the request's host into `deliver_later` is #221's work and would change every `have_enqueued_mail(SignInMailer, :link).with(...)` example. Test and development run on `example.com` and `localhost`, so there the fallback reads "Groupifico".
- **The "presents one brand" example is restated, not deleted.** It sets the mailer's host to `chorifico.com`, so it still proves that the sender and the copy name one brand under the production configuration.
- **An invitation path only gives a group the recipient holds a membership in, of any status.** `return_to` comes from a public form, so a bare id lookup would let anyone put any group's name into someone else's email. The join page's token is already a secret, so it needs no extra scoping.

## Steps

- ::S1:: `app/models/member/statuses.rb`: a `longest_first` scope ordering members by the earliest `starts_on` of their `active` status changes, then by id; `spec/models/member_spec.rb` proves the order, a member re-activated after a pause keeping their first start, and the tie-break
- ::S2:: `app/mailers/sign_in_mailer.rb`: `@group_names` from the group `return_to` gives, otherwise the person's active groups `longest_first`, otherwise `Brand.new(default_url_options[:host]).name`; the subject reads "Your sign-in link for #{@group_names}"
- ::S3:: `app/views/sign_in_mailer/link.html.erb` and `app/views/sign_in_mailer/link.text.erb`: the button and the text part's first line read "Sign in to {group names}"
- ::S4:: `spec/mailers/sign_in_mailer_spec.rb`, each new example carrying a `WHY: GHI-601 AC{n}` comment: subject and button wording (AC1, AC8); the join page token's group, the invitation's group for a member of it, and no group from an invitation path the recipient has no membership in (AC2); one, two and three active groups, longest first, with paused, inactive and invited memberships left out (AC3); the brand fallback (AC4); a non-group path, an unroutable path and a malformed value each falling through without raising (N1); the GHI-600 button and text-part examples and the restated "presents one brand" example take the new words
- ::S5:: `spec/lib/mailpace_delivery_spec.rb`: the example that builds a real `SignInMailer.link` gives its user an active membership and expects "Sign in to {that group}" in place of "Sign in to Chorifico"
- ::S6:: `app/mailers/sign_up_mailer.rb`: the subject reads "Finish starting #{group_name}"; `spec/mailers/sign_up_mailer_spec.rb` asserts the subject, and the GHI-600 button example also carries the `WHY: GHI-601 AC5` comment
- ::S7:: `app/mailers/member_mailer.rb` and `app/views/member_mailer/invitation.*`: the subject reads "Invitation to join #{@group.name}", the button and the text part's first line read "Sign in to join {group name}", and the "You are invited to join" sentence is gone from both parts; `spec/mailers/member_mailer_spec.rb` asserts the subject, the button, that sentence's absence, and the paragraph after it still being there (AC6, AC8)
- ::S8:: `app/views/registration_mailer/response_requested.*`: the button and the text part's first line read "Answer", and the sign-in sentence is AC7's; `spec/mailers/registration_mailer_spec.rb` asserts both, and its GHI-600 button and text-part examples take the new words (AC7, AC8)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-601_name-group-in-emails.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-601_name-group-in-emails.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/member_spec.rb` passes, the `longest_first` examples first seen red with the scope ordering by `members.id` alone
- ::V4:: `mise exec -- bin/rspec spec/mailers spec/lib/mailpace_delivery_spec.rb` passes. Each new or changed wording example is first seen red against the pre-change mailers and templates. The AC2 and AC3 examples are seen red with `return_to` ignored and with the active groups unordered. The out-of-membership invitation example is seen red with the lookup unscoped. The fall-through examples are seen red with the rescue removed. The sign-up button example already passes, so it is seen red with its template's button reverting to "Finish starting your group"
- ::V5:: `capped -p mise exec -- bin/ci` passes, browser suite included

The gates cannot see how a mail client lays out a long subject or a long button. A three-group sign-in button such as "Sign in to Riverside Choir, Jazz Band, ..." may wrap on a phone, and that is the owner's look, on the PR's screenshots of the rendered HTML parts.

## Open questions

None.

## Settled

None yet.
