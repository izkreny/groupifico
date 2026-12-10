> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: edit roles from the member page (#547)

## Approach

The roles get a controller of their own, `app/controllers/members/roles_controller.rb` (new), routed as `resource :roles, only: %i[ edit update ], module: :members` under `resources :members`, the way `Members::StatusChangesController` took the status history. Both actions authorize `MemberPolicy#manage_roles?` directly, so the rule stops being a second question asked only when the posted set differs: a member it refuses gets the refusal on the form and on its save alike (AC6), and the invited and inactive pre-checks answer as they do for every other `MemberPolicy` write. The role-name swap, the `Role::UnknownName` refusal and the last-owner refusal move with the save; the last-owner rescue stays on `MembersController` too, for `destroy`, shared through one controller concern per `.agents/rails-style.md`'s shared-concerns rule.

The form is `app/views/members/roles/edit.html.erb` (new), carrying the Roles fieldset that `app/views/members/_form.html.erb` draws today, `role-implications` controller included, and nothing else; Save returns to the member page (AC3). The member page draws a Roles section below the contact card and above the tabs, a `Roles` heading with the owner's pencil in its own column and the member's role badges under it, or "No roles" when they hold none, so the owner can grant a first role (AC1, AC2). The badges leave the name row, which keeps the status badge alone.

What remains of the member edit page (N2), decided here:

1. Nothing remains: Remove moves onto the member page, as a `shared/confirm_sheet` trigger at the page's foot drawn for `MemberPolicy#destroy?`, and `MembersController#edit` and `#update`, their routes, `app/views/members/edit.html.erb` (delete), the name row's pencil, the member list rows' pencils, and `MemberPolicy#edit?` and `#update?` go with it. Mobbin's member detail screens put the removal on the detail screen itself: [Expensify](https://mobbin.com/screens/dcbe8790-d877-4df3-9bc0-6372233de5f1), [Shangri-La Circle](https://mobbin.com/screens/61fe0dc5-d5a0-4d6a-a7f2-5f07f30cdf06), [Freeform](https://mobbin.com/screens/4f76efa6-bc26-4c1b-825a-67d8836416ce).
2. Rejected: keeping the edit page with Remove alone, because the member page would then carry two pencils, one of which opens a page that edits nothing.

The member list's `manages` flag, which also draws an invited row's Send again, asks `MemberPolicy#create?` instead of the retired `edit?`, the *Add a person* row `docs/AUTHORIZATION.md` already names as resending's rule; the styleguide's `manages` follows. `docs/AUTHORIZATION.md`'s prose moves with the code: the roles are granted on the roles form, and `manage_roles?` is an action rule rather than a second question. The capability rows stay as they are (N1).

## Steps

- ::S1:: Add `Members::RolesController`, its route, `app/views/members/roles/edit.html.erb` (new) with the Roles fieldset, and the shared last-owner rescue concern, which `MembersController` includes in place of its own; request examples in `spec/requests/members/roles_spec.rb` (new) for AC2's form (the roles fieldset alone), AC3 (grant and revoke, back to the member page), AC4 (revoking the last active owner's owner role, alone and beside a grant in one post, is refused with "A group must always have an owner." and changes nothing) and AC6 (the form and its save refused for the administrator, the members administrator, the events administrator, a plain member and a paused owner, a `404` for an invited member to every column but the three that oversee and a refusal for those, and the owner let in on an inactive member); one `feat:` commit
- ::S2:: Draw the Roles section on `app/views/members/show.html.erb` with the owner's pencil, and take the role badges off the name row; request examples in `spec/requests/members_spec.rb` for AC1 (the section, its badges and "No roles", seen by a plain member) and AC2 (the pencil to the roles form for the owner, and for no other column); one `feat:` commit
- ::S3:: Move Remove onto the member page and retire `MembersController#edit` and `#update`, their routes, `app/views/members/edit.html.erb` (delete), the Roles fieldset in `app/views/members/_form.html.erb`, both pencils, and `MemberPolicy#edit?` and `#update?` with their examples in `spec/policies/member_policy_spec.rb` and `spec/requests/members_spec.rb`; switch `manages` to `create?` in `app/views/members/index.html.erb` and `app/views/styleguides/show.html.erb`; rewrite the roles prose in `docs/AUTHORIZATION.md`, `app/policies/member_policy.rb` and `MembersController#create`'s comment; request examples in `spec/requests/members_spec.rb` for AC5 (an owner's `PATCH` to the member carrying roles changes none) and for the Remove trigger on the member page, drawn for the three `destroy?` columns and for no other; one `feat:` commit
- ::S4:: Move `spec/system/member_edit_page_spec.rb` (delete) to `spec/system/member_roles_page_spec.rb` (new), visiting the roles form, keeping its role-implication examples and adding `be_accessible`; in `spec/system/member_detail_spec.rb` the Roles section and Remove painting, `be_accessible` as the owner, and Remove's sheet removing the member; trim the list-pencil reads in `spec/system/members_list_spec.rb`; one `test:` commit

Every example that proves a criterion carries a `GHI-547 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-547_edit-roles-from-the-member-page.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-547_edit-roles-from-the-member-page.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/members/roles_spec.rb spec/requests/members_spec.rb spec/policies/member_policy_spec.rb` passes, the AC1, AC3, AC4 and AC5 examples, AC2's owner-pencil example and the member-page Remove examples watched failing against the pre-fix code, which has no roles route, no Roles section and no Remove on the member page and saves roles through the member's own `PATCH`; the AC4 examples also on the mutation that drops `OwnerlessGroupRefusal` from `Members::RolesController`; every AC6 example on the mutation that drops `authorize!` from both roles actions; AC2's no-pencil examples on the mutation that draws the Roles pencil for everyone; and the no-removal examples on the mutation that draws Remove for everyone
- ::V4:: `mise exec -- bin/rspec spec/system/member_roles_page_spec.rb spec/system/member_detail_spec.rb spec/system/members_list_spec.rb` passes after `bin/rails tailwindcss:build`, the Remove-sheet example watched failing against the pre-fix member page
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the member rows and the invitation form
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the Roles section and the Remove button sit right on a phone and a desktop beside the tabs: that is the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
