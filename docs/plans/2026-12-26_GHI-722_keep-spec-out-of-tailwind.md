> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: keep spec/ out of Tailwind's sources (#722)

## Approach

One line, `@source not "../../../spec";`, goes under the daisyUI exclusion in `app/assets/tailwind/application.css`, per N1. The path is relative to that file. It leaves out the whole folder, including the factories #661 ships in the image, since a factory writes no class name the app needs.

## What the compile shows

The stylesheet was compiled from `main` in three ways: as it is, with `spec/` left out, and from a copy of the repository holding only what the image will after #661. The last two are the same file, byte for byte. The first carries rules for a handful more class names, each a word from spec prose or a class only a spec passes in, and nothing else. With #721 merged, the app loses nothing it uses.

This plan does not name those classes, or the one the new example writes. Tailwind reads `docs/` too, so naming a class here would compile it.

`docs/` stays in Tailwind's sources. The image ships it, so every build reads the same files and AC1 holds without touching it. Leaving it out would drop many more rules, and that needs its own check of what the app uses.

## The spec

AC1 gets one example in `spec/config/tailwind_spec.rb`. It writes a class name no other file has, compiles the real stylesheet the way `bin/rails tailwindcss:build` does, and expects no rule for it. It also expects a rule the app does use, so a compile that fails and prints nothing cannot pass. The helper already in that file is no use here: it leaves `spec/` out by itself, so the example would pass without the fix.

## Steps

- ::S1:: Add the AC1 example to `spec/config/tailwind_spec.rb` and watch it fail on the stylesheet as it is.
- ::S2:: Exclude `spec/` in `app/assets/tailwind/application.css`, in one commit with the spec.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-26_GHI-722_keep-spec-out-of-tailwind.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-26_GHI-722_keep-spec-out-of-tailwind.md` exits 0
- ::V3:: `bin/rspec spec/config/tailwind_spec.rb` passes (AC1). Its new example is seen to fail with the same command before the exclusion is added.
- ::V4:: `cmp` finds no difference between the stylesheet compiled from this checkout and the one compiled from a `git archive HEAD` copy with `spec/` removed (AC1). It is seen to report a difference before the exclusion is added.
- ::V5:: `capped -p bin/ci` passes, browser suite included, on whichever group `capped status` names free (AC2)
- ::V6:: `bin/rspec spec/styleguide` passes against the stylesheet V5 built (AC2), since `bin/ci` never runs that folder

No gate builds the Docker image. V4 stands in for it by compiling the files the image would hold.

## Open questions

None.

## Settled

None yet.
