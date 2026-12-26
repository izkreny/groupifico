> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: clamp member names to two lines (#523)

## Approach

Both screens draw the member's full name through `trimmed` in `app/helpers/trim_helper.rb` with `lines: 2`, which clamps it with `line-clamp-2` and titles it with the full name (AC1, AC3, AC4). The rule that file states, that a value trims only where its whole is a tap away, is met by the member's screen, which draws the name whole.

The members list already links its name, stretched over the row with `after:absolute after:inset-0`. That link becomes the clamped element itself, as the next-up card's event name in `app/views/events/_next_up.html.erb` already is: the `::after` takes `list-row` as its containing block, so the clamp's `overflow: hidden` does not clip the overlay.

The roster's name cell in `app/views/events/_roster.html.erb` becomes a link to the member's screen where `allowed_to?(:show?, member)` holds (AC2), and stays plain text, clamped all the same, where it does not. That second case is an inactive member read by someone who may not oversee the list, whose screen `MemberPolicy`'s `conceal_inactive_members!` closes; `EventsHelper#event_credits` already settles it that way for a manager who has left. Only the name links, never the whole row, because a roster row also holds the answer and request buttons (N6).

The clamped element keeps `wrap-anywhere`, so a name with no space or hyphen breaks inside its two lines instead of running past the column (AC7). The policy reads each member's group, so `Event#roster` preloads it, since development and test raise on a per-row load under `strict_loading_mode = :n_plus_one_only`. Nothing changes what either list sorts by, so the order stays (AC5).

### What a spec can see

Whether a name is clamped is geometry rather than markup, so the system specs read it with `clamped_lines` from `spec/support/viewport_helper.rb`, which answers the number of lines shown when the text is cut and `nil` when it is not. On `main` a long name wraps past two lines uncut, so it answers `nil` there. Which names link, and what each carries in its `title`, is the request specs' to assert.

## Steps

- ::S1:: In `app/models/event.rb`, `Event#roster` preloads each registration's member's group beside the profile it already loads, for the policy the roster asks of each row
- ::S2:: In `app/views/events/_roster.html.erb`, the name cell draws `trimmed` with `lines: 2` and `wrap-anywhere`, as a link to `group_member_path` where `allowed_to?(:show?, registration.member)` holds and as a span where it does not, with a `WHY:` comment on the clamp and on the unlinked case
- ::S3:: In `app/views/members/_member.html.erb`, the name's `link_to` becomes `trimmed` with `lines: 2`, keeping its classes and its `load_more_target` data, with the `WHY:` comment on the stretched link extended to say the clamp keeps the overlay
- ::S4:: In `spec/requests/events_spec.rb`, an active member's roster name links to their screen and carries their full name as its `title`, headed `# WHY: GHI-523 AC1, AC2 and AC4.`; and an inactive member's roster name is unlinked for a member who may not oversee the list and linked for an owner, headed `# WHY: GHI-523 AC2.`
- ::S5:: In `spec/requests/members_spec.rb`, each row's name link carries the member's full name as its `title`, headed `# WHY: GHI-523 AC3 and AC4.`
- ::S6:: In `spec/system/event_detail_spec.rb`, the #368 example for a long one-word name on a phone also asserts the name clamped at two lines, its `WHY:` line naming `GHI-523 AC4 and AC7`; and a new example clamps a long multi-word name at two lines on a phone, keeps the row's pills inside the card and has no accessibility violations, headed `# WHY: GHI-523 AC4.`
- ::S7:: In `spec/system/members_list_spec.rb`, the two #368 examples for a long one-word and a long multi-word name on a phone also assert the name clamped at two lines, their `WHY:` lines naming `GHI-523 AC3, AC4 and AC7` and `GHI-523 AC3 and AC4`
- ::S8:: `lists the members on the Active tab in Croatian alphabetical order` in `spec/requests/members_spec.rb` and `draws the same rows in roster order as status icons, with nothing to press` in `spec/requests/events_spec.rb` each carry a `WHY:` line naming `GHI-523 AC5`, since both read the names in order off the drawn page

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-20_GHI-523_short-name-roster-members.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-20_GHI-523_short-name-roster-members.md` exits 0
- ::V3:: `bin/rspec spec/requests/events_spec.rb spec/requests/members_spec.rb spec/models/event_spec.rb` passes, with S4's and S5's new examples seen failing on `main`'s views, where the roster name is no link and neither name carries a `title`
- ::V4:: `bin/rspec spec/system/event_detail_spec.rb spec/system/members_list_spec.rb` passes after `bin/rails tailwindcss:build`, with S6's and S7's clamp assertions seen failing on `main`'s views, where `clamped_lines` answers `nil`, and the one-word examples seen failing again on the branch with `wrap-anywhere` removed from the clamped name, after a stylesheet rebuild
- ::V5:: `bin/rubocop app spec` and `node_modules/.bin/herb-lint --ignore-disable-comments app/views/events/_roster.html.erb app/views/members/_member.html.erb` exit 0
- ::V6:: `bin/ci` passes, browser suite included, which is AC6

The gates cannot see whether two lines and an ellipsis read well beside the roster's pills and the members list's role badges on a real phone, nor whether the roster name's link styling sits well in the table; both are the owner's to judge on the screenshots.

## Open questions

None.

## Settled

None yet.
