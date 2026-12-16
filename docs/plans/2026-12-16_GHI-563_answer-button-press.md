> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: show the press on the answer buttons (#563)

## Approach

The answer buttons join #558's press tint in `app/assets/tailwind/application.css` rather than taking a second one (N3). The partial gives each answer button an `answer-button` class, and every selector in #558's block lists it beside `.btn-sm:is(.btn-circle, .btn-square)`, so an answer button takes the same face and tint variables and the same `:active` and `@media (hover: hover)` rules. A ghost answer takes #558's tint unchanged, primary at 18% over a clear face. The chosen answer takes base-content at 45% over its status colour instead (see *Why the chosen face differs*). Hover comes along with the press, as on every icon button, because #558 made hover and press one colour and the issue asks that the answer buttons feel the same.

A preparatory refactor commit comes first. #558's variables are named `--icon-button-face` and `--icon-button-tint`, which would misname a labelled button. They become `--press-face` and `--press-tint`, with no other change, so #558's specs pass on both sides of the commit.

### Why the chosen face differs

Measured in headless Chromium in a throwaway spec on the event screen. The events list row measured the same. The step is the WCAG ratio between the resting and the pressed face, and the label is its contrast on the pressed face:

| Pressed face | Chosen step, light | Chosen step, dark | Ghost step, light | Ghost step, dark | Chosen label, worst |
| --- | --- | --- | --- | --- | --- |
| daisyUI's press today | 1.00 | 1.00 | 1.30 | 1.31 | 5.87 |
| primary 18%, #558's | 1.10 | 1.14 | 1.31 | 1.38 | 6.35 |
| primary 30% | 1.12 | 1.13 | 1.57 | 1.76 | 6.27 |
| base-content 35% | 1.22 | 1.50 | - | - | 8.87 |
| base-content 45% | 1.32 | 1.61 | - | - | 9.81 |

daisyUI skips any `aria-current` button in its `:active` rule, which is why holding the chosen answer shows nothing today. #558's primary tint barely moves a solid status colour, because primary sits near each one in lightness. Base-content moves the face away from its own label in both themes, so the label gains contrast rather than losing it. 45% is the smallest mix measured at which every chosen face steps at least as far in light as a ghost face does under #558's tint. The ghost answers' weakest glyph on that tint is 4.15:1, in dark, and the weakest label is 9.35:1.

### While the answer saves (N2)

Turbo disables the submitter while the form submits and marks the form `aria-busy`, and daisyUI draws a disabled button grey with its ink at 20%. That fade is what a quick tap shows. It goes: a disabled answer button inside a busy form keeps its pressed face and its full ink, so the press holds until the morph draws the new answer. No basecamp app fades a submitting button; Fizzy hides the label behind a spinner under `form[aria-busy]`. On Mobbin, the RSVP flows go straight to the new state with no loading step, as in [Lex](https://mobbin.com/flows/47afa965-364e-4bf6-b75c-c3d6adb7b84c), and loading buttons keep their face, as on [Tripadvisor](https://mobbin.com/screens/530e67a1-de23-4dc5-9b35-c40b3a907bfe). A spinner is left out, because the save is a single small morph and a spinner inside a small answer button would replace the label it confirms.

### What a spec can see

A finger is the suite's `:chromium` driver holding the mouse down, which sets `:active` with nothing hovering, and `use_a_mouse` is the pointer that hovers, both from `spec/support/pointer_helper.rb`. The busy state is held open with `spec/support/held_requests_helper.rb`, so the face is read while the request waits. `label_contrast` reads a label on a ghost's translucent tint correctly. The icon inside a labelled button needs a measurement of its own, `icon_contrast`, because `glyph_contrast` composites over the nearest opaque surface and a ghost's tint is not opaque.

## Steps

- ::S1:: Rename `--icon-button-face` and `--icon-button-tint` to `--press-face` and `--press-tint` in `app/assets/tailwind/application.css`, as a `refactor:` commit of its own
- ::S2:: Add the `answer-button` class to each answer button in `app/views/events/_response.html.erb`
- ::S3:: In `app/assets/tailwind/application.css`, list `.answer-button` in every selector of the press block, set the chosen answer's `--press-tint` to base-content at 45% over its face, and keep a disabled answer button's pressed face and ink inside a busy form, with each `WHY:` comment saying why
- ::S4:: Add `icon_contrast` to `spec/support/contrast.rb`, which reads an element's first `svg` ink laid over that element's composited face
- ::S5:: In `spec/system/event_detail_spec.rb`, the chosen answer paints a pressed face different from its resting face with a finger, in light and in dark, headed `# WHY: GHI-563 AC1.`
- ::S6:: In the same file, every answer's label keeps 4.5:1 and its icon 3:1 on its pressed face, chosen and not, in light and in dark, headed `# WHY: GHI-563 AC2.`
- ::S7:: In the same file, an answer button pointed at paints the face it paints pressed, headed `# WHY: GHI-563 N3.`
- ::S8:: In the same file, an answer button whose save is held keeps its pressed face and a label at 4.5:1, headed `# WHY: GHI-563 N2.`

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-16_GHI-563_answer-button-press.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-16_GHI-563_answer-button-press.md` exits 0
- ::V3:: `bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, on S1's commit as well as at the head, with S5's examples seen failing on `main`'s stylesheet, where daisyUI skips the chosen answer's press; S6's examples seen failing on the ghost tint mutated to primary at 60% and on the chosen tint mutated to `--btn-fg` at 40%; S7's example seen failing on `main`'s stylesheet, where daisyUI's hover and press faces differ; and S8's example seen failing on `main`'s stylesheet, where the saving answer fades
- ::V4:: `bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the answer buttons
- ::V5:: `bin/rubocop spec/support spec/system` exits 0
- ::V6:: `bin/ci` passes, browser suite included, which is AC3

The gates cannot see whether the press is clearly visible under a finger on a real phone, which is AC1's judgement and the owner's to make on a device. They also cannot see the hover tint on a desktop, which this change brings to the answer buttons along with the press.

## Open questions

None.

## Settled

None yet.
