> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: space the header's buttons from the group name (#585)

## Approach

`app/assets/tailwind/application.css` gains `--spacing-title-icon`, 10px, the header title → glyph distance the back chevron already keeps through the navbar's `gap-2.5`, and `--spacing-title-control` replaces `--spacing-label-control` as `title-icon` less `control-inset`, 4px, the pattern `text-icon` and `text-control` follow (N3). Both names are the same width as the pair they sit beside, so neither aligned block shifts.

In `app/views/layouts/_header.html.erb` the switcher's `summary` takes `gap-title-control`, the pencil without a switcher pulls back to `title-control` from the name, and the pencil with a switcher pulls back to `controls` from the chevron's circle (N4). N4's "arbitrary value" is read as the `1rem` glyph distance: it goes, while the `0.625rem` that cancels the navbar's `gap-2.5` stays in both pencil margins, since the navbar gap is not a token. The pencil's WHY comment is rewritten as one line saying what the margins now land on.

The criteria are about circles, so their examples in `spec/system/group_shell_spec.rb` measure the button boxes rather than the glyphs: AC1, AC2 and AC3 rewrite the three examples that measure today's gaps, and AC4 adds gap assertions to the two trimmed-name examples with a switcher plus a one-group trimmed example. A trimmed name is measured from its `h1` box, because a `Range` over clipped text reaches past the ellipsis, and `gap_between` (new in `spec/support/viewport_helper.rb`) measures box to box. AC5 is `READ`.

## Steps

- ::S1:: Add `--spacing-title-icon` and replace `--spacing-label-control` with `--spacing-title-control` in `app/assets/tailwind/application.css`
- ::S2:: Space the switcher's `summary` and both pencil margins from those tokens and `controls` in `app/views/layouts/_header.html.erb`, rewriting the pencil's WHY comment
- ::S3:: Add `gap_between` to `spec/support/viewport_helper.rb`, and in `spec/system/group_shell_spec.rb` repoint the name → chevron example at the chevron's circle (AC2), rewrite the chevron → pencil example to the circles' 8px (AC3) and the name → pencil example to the circle's 4px (AC1), add the gaps to both two-group trimmed-name examples and add a one-group trimmed example (AC4), each carrying a `WHY: GHI-585 AC{n}` comment
- ::S4:: S1 to S3 land in one commit, since the specs change with the spacing they prove

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-585_header-button-gaps.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-585_header-button-gaps.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/group_shell_spec.rb` passes after `bin/rails tailwindcss:build`, every new or rewritten example first watched failing with the S3 specs against `main`'s `app/views/layouts/_header.html.erb` and `app/assets/tailwind/application.css`, which answer 2, 2 and 4 where AC1, AC2 and AC3 ask 4, 4 and 8
- ::V4:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the header with and without the switcher
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether 4px reads as belonging to the name on a real screen, nor AC5's token naming: those are the owner's look, on the screenshots and in the diff.

## Open questions

None.

## Settled

None yet.
