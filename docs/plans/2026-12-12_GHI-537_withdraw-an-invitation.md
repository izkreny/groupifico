> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: let whoever invites withdraw an invitation (#537)

## Approach

Withdrawing is the `destroy` of the invitation resource that resending already `create`s: `DELETE /groups/:group_id/members/:member_id/invitation`, in `Members::InvitationsController`. It destroys the invited `Member` row, as the invitee's own Decline does, and leaves the `User` in place (AC3). With the row gone, the invitee's join page, Join and Decline all answer the `404` a user with no membership gets (AC2).

Per N1 the rule is its own, `MemberPolicy#withdraw?`, answered by `record.invited? && membership.can_manage?(:members)`. The invited check sits in the rule, so the member page's control and the action read one answer. It joins `ApplicationPolicy::WRITE_RULES`, so a paused member of the three columns is refused. `conceal_invited_members!` lets it through beside `manage_roles?`. Every other column keeps the `404` concealment, which is AC4. The action authorizes the invited member itself rather than `Member.new(group:)`, unlike resend, because AC4 asks for the refusal a pending member's own writes get. `destroy?` on an invited member stays refused, so Remove and its copy stay with joined and inactive members.

On the member page an invited member's bin is asked of `withdraw?` instead of `destroy?`. It opens the existing `shared/confirm_sheet`, worded for an invitation: "Withdraw this invitation?", naming the address and saying it can be invited again, with Withdraw and Keep invitation. The page placement and wording follow Lyft, Rivian and Instacart on Mobbin, which cancel an invite from the pending person's own page behind a confirmation. The save lands on the Invited tab with a notice.

## Steps

- ::S1:: `feat:` `MemberPolicy#withdraw?` and its exemption in `conceal_invited_members!`, `withdraw?` in `ApplicationPolicy::WRITE_RULES`; `spec/policies/member_policy_spec.rb` cells under "an invited member": succeeds for an owner, an administrator and a members administrator, fails with the `404` for an events administrator and a member holding no role, fails for a paused owner, and fails for an owner on an active member (AC1, AC4)
- ::S2:: `feat:` `config/routes.rb` gives the member's invitation `destroy`, and `Members::InvitationsController#destroy` finds the member with `preloaded`, authorizes `withdraw?`, destroys and redirects to the Invited tab; `spec/requests/members/invitations_spec.rb` covers signed out, a non-member, each of the three columns, an events administrator and a member holding no role (`404`), a paused owner, and a joined member, plus the invitee's join page answering `404` afterwards and the same address invited again onto the same user (AC1 to AC4)
- ::S3:: `feat:` `app/views/members/show.html.erb` draws the bin for an invited member asked of `withdraw?`, opening a confirm sheet with the invitation's wording; `spec/requests/members_spec.rb` examples on `GET` show: an owner gets "Withdraw invitation to {name}" and no Remove, and a paused owner gets neither (AC1, AC5)
- ::S4:: `test:` `spec/system/member_detail_spec.rb`: an owner withdraws through the bin's sheet and lands on the Invited tab without the invitee, the sheet painted and accessible (AC5)
- ::S5:: `docs:` `docs/AUTHORIZATION.md` gets a Members table row for withdrawing, for the three columns, and the invited and inactive paragraphs name withdrawing in place of the refusal waiting on #537; the comments that point at #537 follow, in `app/policies/member_policy.rb`, `app/models/member/statuses.rb`, `spec/models/member_spec.rb`, `spec/requests/members_spec.rb`, the route's `WHY:` and `Members::InvitationsController`'s header (AC6)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-12_GHI-537_withdraw-an-invitation.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-12_GHI-537_withdraw-an-invitation.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/policies/member_policy_spec.rb` passes; the succeeding `withdraw?` cells were watched failing before the rule existed, the `404` cells, which pass pre-fix, were watched failing with `conceal_invited_members!` returning early for `withdraw?`, the paused cell with `withdraw?` left out of `WRITE_RULES`, and the active-member cell with `record.invited?` cut from the rule
- ::V4:: `mise exec -- bin/rspec spec/requests/members/invitations_spec.rb spec/requests/members_spec.rb` passes; the withdrawing examples and the S3 show examples were watched failing on the pre-fix code, and the `404` and paused examples, which pass pre-fix because no route exists, were watched failing under the V3 mutations
- ::V5:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb` passes; the withdraw example was watched failing before the bin was drawn for an invited member
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

AC6 is prose, checked by reading `docs/AUTHORIZATION.md` against the criterion. No gate sees whether the sheet's wording reads well on a phone; the screenshots after the review round show it.

## Open questions

None.

## Settled

None yet.
