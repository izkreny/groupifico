> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: tint icon buttons when pressed (#558)

## Approach

One unlayered block in `app/assets/tailwind/application.css`, beside the rule that already sizes `.btn-sm:is(.btn-circle, .btn-square)` (N2). It names the button's resting face, `var(--btn-color, var(--color-base-200))`, or `#0000` on a `.btn-ghost`, and a tint, primary mixed 20% into that face in oklab. `:active` sets `background-color` and `--btn-border` to the tint, and `:hover` does the same inside `@media (hover: hover)` (N3), so hover and press read one variable and cannot drift apart (AC2). The tint is laid over each button's own face, so a ghost button, the event form's base-200 toggles and their checked error and success faces, and Remove screenshot over its image all take it.

### Why these declarations

- **`background-color`, not `--btn-bg`.** The roster's current answer carries `not-hover:bg-transparent`, which Tailwind compiles to a `background-color` under `@media not all and (hover:hover)`, so on a phone it is transparent for good and would hide a tint set through daisyUI's variable (N5). An unlayered `background-color` beats that utility, and daisyUI's own `:active` rule skips `[aria-current]` buttons, which is why the current answer shows nothing when pressed today.
- **Hover and press share the resting face.** daisyUI's own hover darkens the face by 7% and its press by 5%, so tinting over `--btn-bg` would leave the two states different underneath; naming the resting face makes them one colour.
- **`--btn-border`, not `border-color`.** daisyUI's hover gives a ghost button a border in its darkened face, a ring around the tint; the variable takes the border with the fill, while the focus rule's direct `border: 2px solid var(--color-primary)` still wins on a focused button.
- **Nothing else.** daisyUI's 0.5px `translate` on press and its 0.2s colour transition stay, and no `touchstart` listener is added: N4's iOS Safari question is the owner's to answer on a device.

### Why primary at 20%

Measured in headless Chromium in a throwaway spec, the tint's face against the surface behind it, and the weakest glyph on it, on the roster card's base-200 and the page's base-100:

| Tint | Face, light | Face, dark | Weakest glyph, light | Weakest glyph, dark |
| --- | --- | --- | --- | --- |
| daisyUI's press today | 1.25 | 1.34 | - | - |
| base-content 15% | 1.34 | 1.50 | 3.53 | 2.99 |
| base-content 12% | 1.26 | 1.41 | 3.63 | 3.19 |
| primary 20% | 1.32 | 1.35 | 3.58 | 3.33 |
| primary 25% | 1.42 | 1.48 | 3.46 | 3.05 |

The glyph is the limit: a muted icon or a lit answer has to keep the 3:1 SC 1.4.11 asks of a control seen by its glyph, and base-content past 12% breaks that on the dark card's current Yes. Primary changes hue as well as lightness, so at a lightness step like base-content 12% it reads as a colour where a grey reads as a shadow, with margin left above 3:1. Mobbin's static screens catch no pressed state; the nearest, [VEED](https://mobbin.com/screens/aa664c97-80cb-40d7-b820-f556ad903467)'s toolbar, gives its icon buttons a faint face, which is the strength this sits at. Whether it is clearly visible on a phone is AC1, the owner's to judge.

### What a spec can see

Headless Chromium answers `(hover: hover)` false, so every example states the pointer it emulates through `Emulation.setEmulatedMedia`, which takes the colour scheme in the same call. A press is the driver's mouse held down, which the spike watched setting `:active`. The colour transition is waited out through the element's `getAnimations()`, never a sleep.

### The group switcher's chevron

It is a `span.btn` inside the switcher's `summary`, so it tints when it is pressed itself; a press on the group name presses the `summary` and leaves the chevron alone. N2 sets the tint on the icon-button selector and nowhere else, so a press on a parent is outside it.

## Steps

- ::S1:: Add the tint block to `app/assets/tailwind/application.css` after the `.btn-sm:is(.btn-circle, .btn-square)` size rule, with a `WHY:` comment naming the resting face, the `not-hover:bg-transparent` reason and the glyph limit
- ::S2:: Add `spec/support/pointer_helper.rb` (new): emulating a colour scheme and a pointer that can or cannot hover in one `Emulation.setEmulatedMedia` call, pressing and releasing an element with the driver's mouse, and reading an element's face once its transitions finish; and add a glyph-on-face measurement to `spec/support/contrast.rb` that composites a translucent ink over the face, since `label_contrast` reads the ink uncomposited
- ::S3:: In `spec/system/event_detail_spec.rb`, on an owner's open roster: an answer button's hovered face equals its pressed face and paints, in light and in dark, headed `# WHY: GHI-558 AC2.`; the current answer paints its tint while pressed with a pointer that cannot hover, headed `# WHY: GHI-558 N5.`; and every answer's glyph and the header's Duplicate and Edit keep 3:1 on their tinted face, in light and in dark, headed `# WHY: GHI-558 AC1.`
- ::S4:: In `spec/system/group_shell_spec.rb`, for an owner of two groups with a pointer that cannot hover: the switcher's chevron paints while pressed, and once released, with the menu open and the pointer still on it, paints nothing, headed `# WHY: GHI-558 AC3.`
- ::S5:: In `spec/system/event_form_spec.rb`, a member list's add toggle paints a face different from its resting one while pressed, headed `# WHY: GHI-558 AC1.`

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-30_GHI-558_tint-icon-buttons-when-pressed.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-30_GHI-558_tint-icon-buttons-when-pressed.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, with S3's AC2 examples seen failing on `main`'s stylesheet, where daisyUI's hover and press faces differ; S3's N5 example seen failing on `main`'s stylesheet, where the current answer stays transparent; S3's AC1 example seen failing on the tint mutated to primary at 40%
- ::V4:: `mise exec -- bin/rspec spec/system/group_shell_spec.rb spec/system/event_form_spec.rb` passes, with S4's pressed half and S5's example seen failing on `main`'s stylesheet, and S4's released half seen failing on the hover rule moved out of `@media (hover: hover)`
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws every button
- ::V6:: `mise exec -- bin/rubocop spec/support spec/system` exits 0
- ::V7:: `mise exec -- bin/ci` passes, browser suite included, which is AC4's axe run over the N1 pages and AC5

The gates cannot see whether the tint is clearly visible under a finger on a real phone (AC1), or whether iOS Safari applies `:active` without a `touchstart` listener (N4); both are the owner's walk on a device, and a Safari that shows nothing becomes its own issue rather than a page-wide listener added here.

## Open questions

None.

## Settled

None yet.
