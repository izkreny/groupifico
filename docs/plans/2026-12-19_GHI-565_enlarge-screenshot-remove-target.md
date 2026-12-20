> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: enlarge the screenshot remove target (#565)

## Approach

The ✕ stays a visible 32 px circle in the thumbnail's top-right corner, and its tap area grows to 44 by 44 CSS px through an invisible `after:absolute after:-inset-1.5` on the button; a press on the rest of the thumbnail stays inert, and removing still takes one press with no confirmation. That is the pattern the research settled for AC1: no Mobbin screen and no design system removes on a whole-thumbnail press, all keep a corner ✕ apart from the image's body, and the 44 px size is Apple's default hit target and WCAG 2.2's 2.5.5, where Mobbin cannot show hit areas at all. The owner's centred ✕ over the whole thumbnail is weighed there and not taken, because nothing seen does it in one press, and the one near precedent, WhatsApp's trash over a thumbnail, guards it behind a selecting press first.

The tile clips its content with `overflow-hidden`, which clips hit testing too, so a 44 px area centred on the button where it sits today, 4 px in from the corner, would lose its top and right 2 px. The button moves to `top-1.5 right-1.5`, 6 px in, so the area runs exactly to the tile's top and right edges and nothing of it is clipped.

AC2's 24 px floor already holds on `main`, where the button is 32 px; the issue's complaint is comfort on a phone, which is what the 44 px area answers.

## Steps

- ::S1:: In `app/views/feedbacks/new.html.erb`, the template's remove button moves to `top-1.5 right-1.5` and takes `after:absolute after:-inset-1.5`, with a `WHY:` comment saying why its tap area is 44 px and why the button sits 6 px in
- ::S2:: In `spec/system/feedback_spec.rb`, on a phone, each corner of the remove target's 44 px square, 1 px inside it, lands on the remove button, and a press just inside the thumbnail's top-right corner, outside the visible circle, removes the screenshot, each headed `# WHY: GHI-565 AC2.`
- ::S3:: In `spec/system/feedback_spec.rb`, on a phone, a press on the middle of a thumbnail keeps the screenshot, headed `# WHY: GHI-565 AC1.`
- ::S4:: Post one comment on the pull request settling the pattern for AC1, citing the Mobbin screens and the design-system sources it rests on

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-19_GHI-565_enlarge-screenshot-remove-target.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-19_GHI-565_enlarge-screenshot-remove-target.md` exits 0
- ::V3:: `bin/rspec spec/system/feedback_spec.rb` passes after `bin/rails tailwindcss:build`, with S2's examples seen failing on `main`'s view, where the corners fall outside the 32 px button, and S3's example seen failing on the tap area mutated to `after:-inset-12`, after a stylesheet rebuild so the mutated class paints
- ::V4:: `bin/rubocop spec/system/feedback_spec.rb` and `node_modules/.bin/herb-lint --ignore-disable-comments app/views/feedbacks/new.html.erb` exit 0
- ::V5:: `bin/ci` passes, browser suite included, which is AC3

The gates cannot see how the larger target feels under a thumb on a real phone, nor whether a press meant for the image's corner now removes it too often; both are the owner's to judge.

## Open questions

None.

## Settled

- ::Q1:: Which size and ✕ position should the thumbnails take, after the owner asked for 90px tiles and compared the positions on a canvas? Decided in the terminal on 2026-12-19: option C5, so each picked screenshot and the Add screenshot tile grow to 90 by 90 CSS px with 20px between them, and the ✕ becomes a 24px circle whose centre sits 4px in from the top-right corner along each edge, its press still a 44px square. That square reaches 18px past the tile, inside the 20px gap, covers 8% of the picture and stops 19px short of its middle; the issue's title and criteria were rescoped to match.
- ::Q2:: What colour should the ✕ take, after the owner found its resting face nearly the page's colour in the light theme? Decided in the terminal on 2026-12-20: the theme's primary face with its primary-content glyph, a near-white ✕ on brown in light and a dark ✕ on salmon in dark, each standing 3:1 apart from the page and its glyph 3:1 from the face; the issue gained AC6 for it.
