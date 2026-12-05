> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rewrite sign-in, sign-up and join copy (#598)

## Approach

Each criterion is a string swap at the site N1 names, with the copies of a changed label that N1 does not list following it: "Send invite" also sits in `app/views/styleguides/show.html.erb` and in two icon descriptions in `app/helpers/styleguides_helper.rb`, and the "Ask to join" button is named by `docs/AUTHORIZATION.md` and a comment in `config/routes.rb`. Only the signed-in non-member's button becomes "Join the {group name}" (AC9); the invited member's "Join {group name}" stays, and AC6 keeps the WHY above it, which is about the buttons rather than the removed line.

AC10's one locale entry (N2) names the field everywhere `UserProfile` reports it, so the member import's refusal reasons read "Mobile can't be blank" too; that is the point of N2, and the import specs change with it. "Send invitation" still fits the new member page's 320px row at `fits_at: 18`, measured headless against `spec/system/member_new_page_spec.rb`, so AC5 changes no layout.

AC12 is the one change in behaviour: "Invite the others" becomes a `link` to `group_members_path(group)`, the full stop outside it, and the #208 comment goes (N3). It gets a new request example on the link's target. The flashes (AC1, AC4, AC11) each get a hand-written literal in an example that already makes their request, since comparing a flash to its own constant stays green whatever the words say. Every other changed literal in a spec goes red on the pre-change code by itself; AC6's removed line loses its `include` and gains no absence assertion.

## Steps

- ::S1:: AC1 to AC4: `LINK_SENT` in `app/controllers/sessions_controller.rb`, the full stop in `app/views/sign_ins/show.html.erb` and `app/views/sign_up_confirmations/show.html.erb`, the "Email" label in `app/views/sign_ups/new.html.erb` and `app/views/join_requests/new.html.erb`, `INVALID_LINK` in `app/controllers/sign_up_confirmations_controller.rb`; literals in `spec/requests/sessions_spec.rb` and `spec/requests/sign_up_confirmations_spec.rb`, the `fill_in` labels in `spec/system/authentication_spec.rb`, `spec/system/join_page_spec.rb` and `spec/system/sign_up_spec.rb`
- ::S2:: AC6 to AC9: the join page's invited line and non-member button in `app/views/join_requests/new.html.erb`, the two dialog bodies in `app/views/groups/_join_link.html.erb`, the button's name in `docs/AUTHORIZATION.md` and `config/routes.rb`; `spec/requests/join_requests_spec.rb`, `spec/requests/groups/invitations_spec.rb` and `spec/system/join_page_spec.rb` follow
- ::S3:: AC5: title, heading and submit in `app/views/members/new.html.erb`, the styleguide's copy in `app/views/styleguides/show.html.erb` and `app/helpers/styleguides_helper.rb`; `spec/requests/members_spec.rb` and `spec/system/member_new_page_spec.rb` follow
- ::S4:: AC10 and AC11: `activerecord.attributes.user_profile.mobile_phone` in `config/locales/en.yml` and the notice in `app/controllers/user_profiles_controller.rb`; `spec/requests/user_profiles_spec.rb` gains the notice literal, and it, `spec/system/me_spec.rb`, `spec/models/member/import_spec.rb` and `spec/models/group/import_spec.rb` read "Mobile"
- ::S5:: AC12: the link in `app/views/groups/show.html.erb`, its comment dropped, and the solo-member example in `spec/requests/groups_spec.rb` asserting the link's text and target

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-598_sign-in-sign-up-join-copy.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-598_sign-in-sign-up-join-copy.md docs/AUTHORIZATION.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/sessions_spec.rb spec/requests/sign_up_confirmations_spec.rb spec/requests/join_requests_spec.rb spec/requests/groups/invitations_spec.rb spec/requests/members_spec.rb spec/requests/user_profiles_spec.rb spec/requests/groups_spec.rb spec/models/member/import_spec.rb spec/models/group/import_spec.rb` passes, each changed literal and the AC12 link example first seen red against the pre-change app code
- ::V4:: `mise exec -- bin/rspec spec/system/authentication_spec.rb spec/system/join_page_spec.rb spec/system/sign_up_spec.rb spec/system/member_new_page_spec.rb spec/system/me_spec.rb spec/system/group_home_spec.rb` passes after `bin/rails tailwindcss:build`
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the new member form
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see the static copy no spec reads, AC2, AC7 and AC8, nor whether the new wording reads well; those are the owner's look on the PR's screenshots.

## Open questions

None.

## Settled

- ::Q1:: Should the mobile field read "Mobile", as AC10 first asked? No: settled in the session as "Mobile number" everywhere the field is named, since bare "Mobile" is ambiguous and "Mobile number" is what apps that want a mobile ask for. AC10 on #598 was rewritten to match.
