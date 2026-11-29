> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: show and edit a member's status history (#477)

## Approach

The member page gains a **Status history** section below the contact card, drawn for the columns that may change a status (AC2): one entry per status change, newest first, each with its status, its period ("Since 14 Sep 2026" for the current one, "1 Jun – 13 Sep 2026" for a closed one) and "by" the updater's short name (AC1), the name linking to the updater's member page; a change whose updater was deleted draws no "by" at all. On a phone the section is a vertical timeline, daisyUI's `timeline-vertical timeline-compact`, the current change's dot filled; from the `sm` breakpoint up it is a table shaped like the event roster's in `app/views/events/_roster.html.erb`, with Status, From, To and Last written by columns. A period's end is derived while drawing, the day before the next newer change starts, so nothing new is stored, per ADR 0008. A `+` in the section's header opens a pushed **New status change** page, and a pencil on each entry, the only control an entry carries, opens a pushed **Edit status change** page whose button row leads with Remove and its confirm sheet, the same shape as the event and member edit screens, per Q1.

### Two drawings of one list

The timeline and the table are both rendered and one is hidden per breakpoint, the way `layouts/_dock` and `layouts/_header` already swap the navigation, because five columns do not fit a 390px screen and a timeline wastes a desktop's width. It is the first list in the app drawn twice, so the entries come from one preloaded collection walked by both, and the request examples read the table's rows rather than counting matches across both drawings.

### Why pushed pages

Every refusal the issue names (AC4, AC5, AC7, AC11) arrives from the server, and a pushed page shows one the way every form here already does: `render :edit` with the field's message and `shared/errors`' summary. A bottom sheet would need its form re-rendered in place or a fallback page, which the add-member dialog already pays for. Mobbin's profile histories (Upwork, LinkedIn, Handshake) put a `+` in the section header and Delete inside the edit form, and Carbon keeps two row actions inline rather than in a `⋯` menu.

### The history's writes

The rules live on the model, in `Member::StatusChange` and the `Member::Statuses` concern it already pairs with, and the controller only calls them:

- **Adding** a change dated on or after the latest change's day is a change of the current status, so it goes through `Member#change_status`, which already folds a same-day change into that day's row and runs the transition's callbacks: today the registration cleanup on leaving `active`, and #322's email once it lands (AC5, AC9). Adding one further back writes the row directly, or updates the status of a row already on that day, and fires nothing (AC3, AC5, AC8). The invitation's change of a member who has since joined is edited and removed like any other, per Q3, so a newcomer who sang before they were let into the app can have the invitation removed and their first `active` change moved back.
- **Editing** a change refuses a date that is not strictly between its neighbours' or that is after today, naming both bounds in the message (AC4, AC5), and records the acting member as its updater (AC10). Editing the latest row's status goes through `change_status` with that row's day, so the existing `find_the_days_change` path updates the row instead of adding one and the transition's callbacks run (AC9).
- **Removing** the member's only change is refused (AC7), and so is removing the join row while it is the latest, since no transition leads back into `invited`. Removing the latest change otherwise moves the current status back to the change before it through `change_status`, and removing any other change fires nothing (AC8, AC9).
- **After every write** two neighbours sharing a status merge into the earlier one (AC6), which `fold_into_the_days_change` already does for a same-day fold and the history's writes reuse.
- **Every write runs in one transaction with `Member`'s own save**, so the active-owner validation refuses it and nothing changes (AC11).

### Who may do what

A new `Member::StatusChangePolicy` holds the history's rules, each `membership.can_manage?(:members)`: `index?`, a read asked by the member page for the section, so a paused members administrator still sees it, and `create?`, `edit?`, `update?` and `destroy?` as writes (AC2, AC12). `docs/AUTHORIZATION.md` gains its row, per N1. The controller finds the member through `MemberPolicy`'s scope, so a member who may not see an invited member gets the same `404` on that member's history routes as on the member page. An invited member, one who has not joined yet, has their history drawn with no `+` and no pencil and every write on it refused, because the document already refuses every status write on an invited member.

### The member edit form loses its status

Per Q2 the history becomes the one place a status changes, so the member edit form drops its status and start date, and with them `MembersController#update_with_status`, the two permitted keys and `app/javascript/controllers/disable_hidden_controller.js` (delete), whose only user is that field. AC9's "the same transition as changing it on the member form" then reads as the transition `change_status` fires, which the history's writes reuse. The owner's edit page keeps the roles, Save and Remove. An administrator's or members administrator's edit page draws the member's name and Remove alone, with no form and no Save, since a Save with nothing to save is a dead form. The specs that cover the removed field go with it, per the rule that a removed feature loses its tests.

### What the mockups settled

The mockups carry three facts every option shares. The date field states both bounds in its hint, before any error. Removing a middle change says which periods merge. Removing the latest change says the member's status goes back and, when it leaves `active`, that their places on events that have not ended are taken off. No screen says the member is emailed until #322 sends one. Those three facts follow the GOV.UK date-error wording ("must be between … and …") and NN/g's rule that a confirmation names its consequence. The only change's edit page draws no Remove, rather than a disabled one.

## Steps

- ::S1:: Route `resources :status_changes, only: %i[ new create edit update destroy ]` under `resources :members`, in `scope module: :members`, beside the invitation's resource in `config/routes.rb`
- ::S2:: Add `app/policies/member/status_change_policy.rb` (new) with the read rule and the four write rules per *Who may do what*, an invited member's writes refused, and `spec/policies/member/status_change_policy_spec.rb` (new) covering each column of the new row and the paused and invited cases, headed `# WHY: GHI-477 AC2.` and `# WHY: GHI-477 AC12.`
- ::S3:: Add the history's writes to `app/models/member/status_change.rb` and `app/models/member/statuses.rb` per *The history's writes*, with examples in `spec/models/member/status_change_spec.rb` and `spec/models/member_spec.rb` for each of AC3 to AC11, each headed `# WHY: GHI-477 AC{n}.`, a transition and its absence both asserted through the member's registration count, since no email is sent yet
- ::S4:: Add `app/controllers/members/status_changes_controller.rb` (new), its views `app/views/members/status_changes/new.html.erb` (new), `app/views/members/status_changes/edit.html.erb` (new) and `app/views/members/status_changes/_form.html.erb` (new), the edit view's Remove and confirm sheet through `shared/confirm_trigger` and `shared/confirm_sheet` and drawn only where the change may be removed, which leaves out the only change and the join row while it is the latest, and `spec/requests/members/status_changes_spec.rb` (new) covering every action signed in and out, the refusals rendering their messages, a request sent by a member who may not change a status refused, and an invited member's routes answering `404` to a member who may not see them, headed with the criteria each proves
- ::S5:: Draw the Status history section in `app/views/members/show.html.erb` as the timeline below `sm` and the roster-shaped table from `sm` up, per *Two drawings of one list*, with the period and updater labels in `app/helpers/members_helper.rb` and the changes and their updaters' profiles preloaded in `MembersController#show`; add examples to `spec/requests/members_spec.rb` under each column's `GET /groups/:group_id/members/:id` context for the table's rows, their order, their periods and "by" with its link to the updater's page, a deleted updater's change drawing no "by", and for the section's absence for a plain member and an events administrator, headed `# WHY: GHI-477 AC1.` and `# WHY: GHI-477 AC2.`
- ::S6:: Extend `spec/system/member_detail_spec.rb` with the timeline painting at 390 wide and the table at 1280 wide, each with the other hidden, and the pencil landing on the edit page, and add `spec/system/member_status_change_spec.rb` (new) walking an add, an edit refused and corrected, and a remove through its confirm sheet, each screen asserted `be_accessible`
- ::S7:: Add the history's row to the Members table in `docs/AUTHORIZATION.md`, marked for `owner`, `administrator` and `members_administrator`, per N1 and N2
- ::S8:: Remove the status and start date from `app/views/members/_form.html.erb`, `update_with_status` and the `:status` and `:status_starts_on` keys from `app/controllers/members_controller.rb`, and `app/javascript/controllers/disable_hidden_controller.js` (delete), together with the examples in `spec/requests/members_spec.rb` and `spec/system/member_edit_page_spec.rb` that cover them, per *The member edit form loses its status*
- ::S9:: Draw the edit page in `app/views/members/edit.html.erb` as the member's name and Remove alone for a member `manage_roles?` refuses, and add an example under the administrator's and the members administrator's `GET /groups/:group_id/members/:id/edit` contexts in `spec/requests/members_spec.rb` finding Remove and no form posting to the member

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-28_GHI-477_show-and-edit-a-members-status-history.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-28_GHI-477_show-and-edit-a-members-status-history.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/member/status_change_spec.rb spec/models/member_spec.rb` passes, with each S3 example seen failing on the write it covers left out of the model: the neighbour bounds, the future-date refusal, the same-day fold, the merge, the only-change refusal, the transition on the latest row, the updater assignment and the transaction around the owner check; AC8's examples seen failing on a past-row write routed through `change_status`, watched on the registration count
- ::V4:: `mise exec -- bin/rspec spec/policies/member/status_change_policy_spec.rb` passes, with its examples seen failing on every rule returning `true`
- ::V5:: `mise exec -- bin/rspec spec/requests/members/status_changes_spec.rb spec/requests/members_spec.rb` passes, with S4's refusals seen failing on the controller skipping `authorize!`, and S5's examples seen failing on the section drawn for every member and on the rows in oldest-first order, and S9's on the pre-fix edit page, which draws the form for every column
- ::V6:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb spec/system/member_status_change_spec.rb spec/system/member_edit_page_spec.rb` passes, with S6's examples seen failing on the section's markup removed from `app/views/members/show.html.erb` and on the timeline's breakpoint class dropped, so it shows at 1280 wide
- ::V7:: `mise exec -- bin/rubocop` exits 0 on every changed Ruby file, and `node_modules/.bin/herb-lint --ignore-disable-comments` exits 0 on every changed view
- ::V8:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the confirm sheets' wording reads right for a choir's members administrator, or how the section sits against the Manages list on a phone; both are the owner's to judge on screen.

## Open questions

None.

## Settled

- ::Q1:: Where should the history live and how is it edited? On the member page, as a timeline on phones and a table shaped like the event roster's on desktop, with a pencil as each entry's only control and adding and editing on pushed pages, Remove on the edit page; settled by the owner in the session on 2026-11-28.
- ::Q3:: Can the invitation's row be touched? Yes: every change of a member who has joined, the invitation's included, is edited and removed under the same rules as any other, so a newcomer's first `active` change can be moved back before the day they were let into the app. Merging two neighbouring changes into one new status is a later milestone's issue; settled by the owner in the session on 2026-11-28.
- ::Q2:: Does the member edit form keep its status and start date? No: this branch removes both, so a status changes only through the history, and an administrator's or members administrator's edit page draws the member's name and Remove alone until the roles get a form of their own in a later milestone's issue; settled by the owner in the session on 2026-11-28.
- ::Q4:: How is the person who last wrote a change labelled? "Updated by", as the phone line "Updated by Ana H." and as the desktop column's header, naming the `updater` ADR 0008 defines; settled by the owner in the session after the review round, in place of the "by" and "Last written by" drawn above.
