> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: keep outline buttons outlined on hover (#646)

## Approach

One unlayered rule pair for `.btn-outline` in `app/assets/tailwind/application.css`, beside the icon button's hover and press rules (N2): the hover inside `@media (hover: hover)`, as daisyUI's own and the icon button's are, and the press after it and outside it, so a mouse press, which matches both, lands on 12% rather than 8%. Each state sets only daisyUI's variables, so the unlayered `.btn:focus-visible` rule further down keeps its primary edge: `--btn-bg` takes the tint, `--btn-border` takes back the rest value `.btn-outline` gives it, and `color` takes back the rest expression too, because daisyUI's hover and press both set `color: var(--btn-fg)`, which is the content colour of a coloured outline and would vanish on a face that stays nearly clear.

The tint is the button's own ink mixed with transparent, `color-mix(in oklab, var(--btn-color, var(--color-base-content)) 8%, #0000)` and 12% pressed, rather than mixed into a named ground, because the app's outline buttons sit on three grounds: the roster's base-200 card, the To do alert's soft info face, and the styleguide's base-100 twins. For every outline button the app draws, which has no colour of its own, that ink is `base-content`, exactly as AC1 and AC2 ask. The one coloured outline, the styleguide's "Not used yet" `btn-outline btn-primary`, takes its own primary instead, because measured by hand on its base-100 ground a `base-content` tint leaves its label at 4.11:1 pressed in dark, under AC4's 4.5:1, while its own primary at 12% holds 4.83:1 in light and 4.77:1 in dark; this is Material 3's outlined button, whose state layer is its label's colour.

No view changes. The press rule keeps daisyUI's own 0.2s fade, since an outline button's tint is faint enough that the icon button's instant press, there for a link that opens its page before the fade shows, buys nothing here.

## Steps

- ::S1:: Add the `.btn-outline` hover and press rules with their WHY comment to `app/assets/tailwind/application.css`, after the icon button's rules and before the radius rules; add to `spec/system/event_detail_spec.rb`, under `use_a_mouse` on the roster's Reserve and Request pair on the base-200 card, AC1 in light and in dark (the hovered face is the hand-derived composite of base-content at 8% over base-200 within 1 per channel, and the hovered rim equals the rim at rest and differs from the hovered face), AC2 in light and in dark (the face under a held mouse press, pointer still on the button, is base-content at 12% over base-200 within 1, and its rim equals the rim at rest), AC2 under a finger in light (the same 12% face with nothing hovering), AC3 in light (with Reserve pointed at, Request's rim and Reserve's rim both equal the rim at rest), and AC4 on base-200 in light and in dark (`label_contrast` of the hovered and of the pressed button at least `WCAG_AA`); add to `spec/styleguide/styleguide_spec.rb` AC4 on base-100, the labelled buttons' outline button and the "Not used yet" primary outline hovered and pressed in each twin, `label_contrast` at least `WCAG_AA`; one `fix:` commit

Every example that proves a criterion carries a `GHI-646 AC{n}` comment on one line, one per criterion it proves. The expected colours are hand-derived from the theme hexes as a plain sRGB alpha blend, light base-200 `#ebddc5` under `#201e1d` giving `[219, 206, 184]` at 8% and `[211, 198, 177]` at 12%, dark base-200 `#474238` under `#f9f4ed` giving `[85, 80, 70]` and `[92, 87, 78]`, confirmed by one read in the browser before they are frozen.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-09_GHI-646_keep-outline-buttons-outlined.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-09_GHI-646_keep-outline-buttons-outlined.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, with the stylesheet rebuilt before every red run too: the AC1, AC2 and AC3 examples watched failing on the pre-fix stylesheet, where daisyUI fills a hovered or pressed outline button with base-200 darkened and paints its edge that fill; the AC4 base-200 examples, which pass on the pre-fix fill, watched failing on the mutation raising both tints to 80%; the held-mouse AC2 examples also watched failing on the mutation putting the press rule before the hover rule, so 8% wins the press
- ::V4:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it, its AC4 base-100 example watched failing on the mutation tinting every outline button with `base-content` rather than its own ink, which drops the dark twin's pressed primary outline to 4.11:1, and on the mutation raising both tints to 80%
- ::V5:: `bin/rubocop` passes on the changed specs
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the 8% and 12% tints read as a hover and a press to the eye, nor how the To do alert's copy button looks on its soft info face, which no example measures: those are the owner's look on the PR's screenshots. Headless Chromium matches no `(hover: hover)`, so if the screenshot tool cannot be given a pointer that hovers, the hovered state's pictures are taken the way the suite's `chromium_with_a_mouse` driver gets one, or the screenshot comment says they are missing.

## Open questions

None.

## Settled

None yet.
