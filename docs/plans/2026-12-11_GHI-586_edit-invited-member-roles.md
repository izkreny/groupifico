> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: edit an invited member's roles and status (#586)

## Approach

Two pre-checks stop the writes today. `MemberPolicy#conceal_invited_members!` refuses every write rule to the three columns that see an invited member. This branch exempts `manage_roles?` from that refusal and leaves `create?` and `destroy?` refused, since removal is #537. `Member::StatusChangePolicy#conceal_invited_members!` stops refusing writes altogether. Both keep the `404` for every other column, which is AC5.

The model has no route out of `invited` except Join: the state machine's `join` reaches `active`, but nothing reaches `paused` or `inactive`. `pause` and `deactivate` take `invited` as a source. A manager's `active` is still the `join` event, which makes no assumption about who fired it: `change_status` records the updater it is given. The `Member::StatusChange` guards already cover the rest: nothing is made invited, and an invited member's only change cannot be removed.

The warning is one partial, `app/views/members/_unconfirmed_address.html.erb` (new), drawn through `shared/alert` with kind `warning` at the top of the Edit roles page and the New status change page. It renders only for `member.invited?` together with a nil `user.first_signed_in_at`. Requiring both matters because an imported active member may never have signed in either, and AC4 says no joined member sees it.

AC6 is read literally. Today a member who now belongs and opens `/groups/:group_id/invitation` gets the join page's "You are already in this group." with an Open button. `Groups::InvitationsController#show` redirects an active or paused member to `group_path` instead. An inactive one cannot land on the group, which answers them `404`, so they keep the page's "You left this group." The join link's own page, `JoinRequestsController#new`, is untouched.

## Steps

- ::S1:: `feat:` `Member::Statuses`: `pause` and `deactivate` transition from `invited` too; model examples in `spec/models/member_spec.rb` for invited to paused and to inactive, and one in `spec/models/member/status_change_spec.rb` for a change added on the invitation's own day, which takes over that day's `invited` row (AC2)
- ::S2:: `feat:` `MemberPolicy#conceal_invited_members!` lets `manage_roles?` through for the columns that see an invited member, and `Member::StatusChangePolicy#conceal_invited_members!` refuses them no write; `spec/policies/member_policy_spec.rb` and `spec/policies/member/status_change_policy_spec.rb` flip the refusals they held and add the `manage_roles?` cells; the request examples in `spec/requests/members/roles_spec.rb` and `spec/requests/members/status_changes_spec.rb` that asserted the refusal now assert the save, and the `404` examples for the other columns stay (AC1, AC2, AC5)
- ::S3:: `feat:` `app/views/members/_unconfirmed_address.html.erb` (new), rendered by `app/views/members/roles/edit.html.erb` and `app/views/members/status_changes/new.html.erb`; request examples in both request specs for an invited member who never signed in, one who has, and an active member who never signed in (AC3, AC4)
- ::S4:: `feat:` `Groups::InvitationsController#show` redirects an active or paused member to the group; `spec/requests/groups/invitations_spec.rb`'s active-member example becomes that redirect, with a paused one beside it (AC6)
- ::S5:: `test:` `spec/system/member_roles_page_spec.rb` and `spec/system/member_status_change_spec.rb`: the owner saves an invited member's roles and a members administrator moves one to active, each page showing the warning painted and accessible
- ::S6:: `docs:` `docs/AUTHORIZATION.md`: the invited paragraph says the refusal covers neither roles nor status, only removal until #537, and why the warning stands in for a refusal until #673; the inviting and inactive paragraphs drop what this falsifies; the stale comments in both policies, `app/controllers/members_controller.rb`, `app/views/members/_form.html.erb`, `app/views/members/_status_history.html.erb` and `app/views/members/_roles_tab.html.erb` follow (AC7)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-11_GHI-586_edit-invited-member-roles.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-11_GHI-586_edit-invited-member-roles.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/member_spec.rb spec/models/member/status_change_spec.rb` passes; the new invited-to-paused and invited-to-inactive examples were watched failing on the pre-fix state machine
- ::V4:: `mise exec -- bin/rspec spec/policies/member_policy_spec.rb spec/policies/member/status_change_policy_spec.rb spec/requests/members/roles_spec.rb spec/requests/members/status_changes_spec.rb` passes; the flipped examples were watched failing on the pre-fix pre-checks, and the AC5 `404` examples, which pass pre-fix, were watched failing with `conceal_invited_members!` returning early in both policies
- ::V5:: the AC3 warning examples were watched failing before the partial existed; the AC4 examples, which pass pre-fix, were watched failing with the partial's condition cut to `!member.user.first_signed_in_at?`
- ::V6:: `mise exec -- bin/rspec spec/requests/groups/invitations_spec.rb` passes; the redirect examples were watched failing on the pre-fix `show`
- ::V7:: `mise exec -- bin/rspec spec/system/member_roles_page_spec.rb spec/system/member_status_change_spec.rb` passes
- ::V8:: `mise exec -- bin/ci` passes, browser suite included (AC8)

AC7 is prose, checked by reading `docs/AUTHORIZATION.md` against the criterion. No gate sees whether the warning's wording reads well on a phone; the screenshots comment after the review round shows it.

## Open questions

None.

## Settled

- ::Q1:: Should an invitee a manager moved to active or paused be redirected from their invitation to the group, as AC6 first read? No: every way in keeps a step the person clicks, so they land on the join page's "You are already in this group." with Open, as on `main`, and AC6 on #586 now says so.
- ::Q2:: RF1, whether a manager may deactivate an invitee: no, the state machine refuses invited to inactive and neither status form offers it, since an invitee who never joined has nothing to leave.
- ::Q3:: RF2, whether the warning outlives a move out of invited: no, it stays keyed on an invited member who has never signed in, and #673 refuses the move that would end it early.
- ::Q4:: RF3, which pages warn: every page that changes an invited member who has never signed in, Edit roles, New status change and the edit page of the invitation's own change, and AC2 and AC3 on #586 now say so.
- ::Q5:: The warning's wording, "confirmed" or "verified": verified, as "{full name} has never signed in, so email address {email} is not verified yet.", since products name this state of an address verified, and its partial is named for it.
