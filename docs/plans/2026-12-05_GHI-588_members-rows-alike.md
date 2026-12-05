> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: draw every members tab's rows alike (#588)

## Approach

The row in `app/views/members/_member.html.erb` drops `text-muted unless member.active?` and the header comment's sentence on the dim, keeping its point that a row carries no status tag because the open tab names it (N1). The styleguide's member rows draw the same partial, so they follow with no edit (N2).

One more site rests on the dim: `app/views/members/_resend_invitation.html.erb` sets `text-base-content` on the Send again dialog's box, with a WHY saying the dialog would otherwise inherit an invited row's dim. With the dim gone that WHY is false, so the class and its comment go too, and the dialog takes the page's own ink like every other dialog.

In `spec/system/members_list_spec.rb` the dim's specs go per N3: the header comment stops naming a dimmed row, the two "paused row dimmed and still readable" examples keep their paint and accessibility checks under titles without "dimmed", and the Send again example drops its WHY comment's dim clause and its "dialog itself undimmed" colour assertion. No example asserts the dim is gone. AC1 and AC2 are `READ`, so no criterion test is owed; both are checked headless in both themes before the handoff, and shown on the PR's screenshots.

## Steps

- ::S1:: Drop the dim from `app/views/members/_member.html.erb` and its header comment, drop `text-base-content` and its WHY from the dialog box in `app/views/members/_resend_invitation.html.erb`, and trim `spec/system/members_list_spec.rb` per N3, in one commit

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-588_members-rows-alike.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-588_members-rows-alike.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/members_list_spec.rb spec/requests/members_spec.rb` passes after `bin/rails tailwindcss:build`
- ::V4:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the member rows through the partial
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see the colour itself, since nothing asserts the dim's absence: whether a paused or invited row now reads like an active one, and the Send again dialog keeps full ink, is checked headless and is the owner's look on the screenshots.

## Open questions

None.

## Settled

None yet.
