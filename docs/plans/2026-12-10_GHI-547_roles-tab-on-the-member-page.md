> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: a Roles tab on the member page (#547)

## Approach

The roles become the member page's first tab. `member_tabs` in `app/helpers/members_helper.rb` gains a `roles` key ahead of the others, in the order Roles, Status history, Created, Manages, and draws it whatever its count, so the page opens on it for every reader and the owner has somewhere to grant a first role (AC1). Its panel, `app/views/members/_roles_tab.html.erb` (new), is one `table` at every width: on a phone it reads as a list, its heading row hidden, each description stacked under its role's name and a line between rows only; from `sm` up it is the Status history tab's table, with Role and Description columns and every line kept. A member `MemberPolicy#manage_roles?` refuses gets the rows of the roles held and nothing else, or "{full name} holds no roles." (AC2, AC3). The owner gets all four rows, each with a `toggle toggle-success` switch in a column with no heading, inside one form ending in Save roles, and the `role-implications` controller greys the roles a switched-on role implies, as the roles fieldset does today (AC4).

Each description is one sentence, replacing `role_hint`'s phrase: "Manages everything, including the group itself and members' roles." for the owner, "Manages members and events." for the administrator, and "Manages the group's {module}." derived for each module role, so a further module role in `Role::NAMES` gets its sentence with no change here, as `role_tag` and `role_hint` are derived today.

The save is `app/controllers/members/roles_controller.rb` (new), `update` alone, routed as `resource :roles, only: :update, module: :members`. It asks `manage_roles?` directly, so a post from anyone the rule refuses is refused whatever it carries (AC7), and returns to the member page, which opens on Roles, with "Roles were successfully updated." (AC5). The role-name swap that keeps a held row, the `Role::UnknownName` refusal and the last-owner refusal move with it from `MembersController#update` (AC6); the last-owner rescue is shared with `MembersController#destroy` through `app/controllers/concerns/ownerless_group_refusal.rb` (new), and the nested-member lookup through `app/controllers/concerns/member_scoped.rb` (new), which `Members::StatusChangesController` takes in place of its own `set_member`.

The member edit page goes, its last field gone (AC8): `MembersController#edit` and `#update`, their routes, `app/views/members/edit.html.erb` (delete), the roles fieldset in `app/views/members/_form.html.erb`, the name row's pencil, the member list rows' pencils, and `MemberPolicy#edit?` and `#update?`. Remove moves to the foot of the member page as a `shared/confirm_sheet` drawn for `MemberPolicy#destroy?`. The role badges leave the member page's name row, which keeps the status badge alone, and stay on the member list (N5). The member list's `manages` flag, which also draws an invited row's Send again, asks `MemberPolicy#create?` in place of the retired `edit?`, the *Add a person* row `docs/AUTHORIZATION.md` names as resending's rule.

#658 built a separate roles page and was closed unmerged; this branch starts from `main` and carries over what survives of it as listed above, with its flaky request-sheet spec fix (N7).

## Steps

- ::S1:: Add `Members::RolesController#update`, its route, the `MemberScoped` and `OwnerlessGroupRefusal` concerns, and switch `Members::StatusChangesController` and `MembersController` to them; request examples in `spec/requests/members/roles_spec.rb` (new) for AC5 (grant and revoke, back to the member page with the notice), AC6 (revoking the last active owner's owner role, alone and beside a grant in one post, refused with "A group must always have an owner." and nothing changed) and AC7 (the save refused for the administrator, the members administrator, the events administrator, a plain member and a paused owner, a `404` for an invited member to every column but the three that oversee and a refusal for those, and the owner let in on an inactive member); one `feat:` commit
- ::S2:: Draw the Roles tab: `roles` first in `member_tabs` and always drawn, the tab order Roles, Status history, Created, Manages, `role_description` replacing `role_hint`, `app/views/members/_roles_tab.html.erb` (new) with the member's rows, the empty sentence and the owner's switch form, and the role badges off the name row; request examples in `spec/requests/members_spec.rb` for AC1 (the tab order, Roles (N) counting held roles, the page opening on Roles, Roles (0) drawn), AC2 (a plain member sees the held roles with their descriptions, no other role and no switch), AC3 (the empty sentence) and AC4 (the owner's four switches, on for the held roles, and Save roles, and no switch for any other column); one `feat:` commit
- ::S3:: Retire the member edit page and move Remove to the member page's foot, per the approach; switch `manages` to `create?` in `app/views/members/index.html.erb` and `app/views/styleguides/show.html.erb`; rewrite the roles prose in `docs/AUTHORIZATION.md`, `app/policies/member_policy.rb`, `app/policies/application_policy.rb`, `app/models/role.rb` and `MembersController#create`'s comment; request and policy examples in `spec/requests/members_spec.rb` and `spec/policies/member_policy_spec.rb` for AC8 (the edit route gone, a `PATCH` to the member answering 404, Remove drawn for the three `destroy?` columns and for no other); one `feat:` commit
- ::S4:: System examples: `spec/system/member_edit_page_spec.rb` (delete) gives way to examples in `spec/system/member_detail_spec.rb` for the owner's switches greying the implied roles, saving from the tab, the phone list's lines between rows only and the desktop table's columns, `be_accessible` as the owner and as a plain member, and Remove's sheet removing the member; trim the list-pencil reads in `spec/system/members_list_spec.rb`; one `test:` commit
- ::S5:: Carry over #658's fix to `spec/system/event_detail_spec.rb`: `open_request_all` waits for the request sheet's animations to finish before any example presses its switch; one `test:` commit

Every example that proves a criterion carries a `GHI-547 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-547_roles-tab-on-the-member-page.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-547_roles-tab-on-the-member-page.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/members/roles_spec.rb spec/requests/members_spec.rb spec/policies/member_policy_spec.rb spec/requests/members/status_changes_spec.rb` passes, the AC1 to AC6 and AC8 examples watched failing against the pre-fix code, which has no roles route, no Roles tab and no Remove on the member page; every AC7 example on the mutation that drops `authorize!` from `Members::RolesController#update`; the AC4 no-switch examples on the mutation that draws the switches for everyone; and the no-removal examples on the mutation that draws Remove for everyone
- ::V4:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb spec/system/members_list_spec.rb` passes after `bin/rails tailwindcss:build`, the switch-greying, tab-save and Remove-sheet examples watched failing against the pre-fix member page
- ::V5:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb:855 spec/system/event_detail_spec.rb:812` passes six runs in six with S5's wait, and was watched failing on the pre-fix helper
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the member rows and the invitation form
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the Roles tab looks right as a list on a phone and a table on a desktop, as the owner and as a member who may not edit: that is AC9, the owner's read of the screenshots.

## Open questions

None.

## Settled

None yet.
