> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: add a script for pr screenshots (#548)

## Approach

`bin/pr-screenshots` (new) takes a pull request number and a states file, and does everything *Screenshots per criterion* in `.agents/gh-solo.md` asks for around the author's choice of states: it serves both sides, signs in, shoots, writes the comment and posts it. It is a thin entry point over `lib/pr_screenshots.rb` (new), plain Ruby like `lib/chromium.rb`, so the parts with logic in them are specced in `spec/lib/pr_screenshots_spec.rb` (new) inside the bare `bin/rspec` gate. The screenshot tool is external and named only by `CAPTURE_PATH`, which the script refuses to run without (AC8, N1), so the repository keeps no browser code and names no path of the owner's machine.

### Both sides are exports

Before is the merge base and After is the pull request's head, each exported with `git archive` into `tmp/pr-screenshots/<pr-number>/` rather than After being served from the working tree, so one code path serves both, uncommitted edits never reach a picture, and the script can shoot any pull request from any checkout, which is what N6's scratch run needs (AC2). The head comes from `refs/pull/<pr-number>/head` and the merge base from `git merge-base` against the base branch, both fetched first. Each export gets:

- `config/master.key` copied in from the checkout (N3).
- `storage` as a symlink to the checkout's own `storage`, so both servers read and write the one development database and its uploads (AC2).
- Its own `tmp`, so each side keeps its own development secret there. Sign-in digests are keyed off `secret_key_base`, so a link is minted by the same export whose server redeems it.
- A stylesheet built by `bin/rails tailwindcss:build`, since `app/assets/builds` is gitignored and an export without it serves an unstyled page that still exits 0.

Three refusals stop the run before any server starts, each naming the reason: `db/schema.rb` differs between the two shas (N3); `bundle check` fails in an export, which is the same trap for gems; or the checkout carries no `config/master.key`.

Both servers start on free ports picked at run time, `bin/rails server -b 127.0.0.1` in their own process group, and the run waits for `/up` to answer `200`, failing with the server's last log lines if it exits first. They are stopped in an `ensure`, process group and all, and the exports removed, on every exit path, `Interrupt` and `SignalException` included (AC7).

### One capture run per state

The script writes one plan per state, holding that state's shot and its two contexts, `before` and `after`, and runs the tool once per plan. A non-zero exit then names the state that failed, with the tool's own message beneath it (AC7). Each run opens a fresh browser, so every context signs in afresh: a signed-in context's first step is a `goto` whose `cmd` runs `bin/rails runner` in that side's export, minting a link through `SignInToken.mint` for the state's user at that moment (AC3, N2). Then it clicks the sign-in page's button and waits with `waitPathNot` for the path to leave `/sign_in`. Every plan carries `"colorScheme": "light"`, the sizes `desktop` at 1280×800 and `phone` at 390×844 (AC1), `"remove": ["[data-picker]"]` (AC4, N4), and `chromium` set from `Chromium.path`.

### The states file

YAML, because most of it is the comment's prose. One top-level `intro`, then `sections` in the comment's order, each a `heading` (`AC1, AC3 - the dialog opens`) and optional `text`, drawn under the heading. A section carrying a `url` is a state to shoot: `route` (the path with its parameters named), optional `as` (the email of the user to sign in as, signed out without it), `steps` and `wait` in the tool's own vocabulary, `alt` with `before` and `after` descriptions, and `before` (text standing in the Before cell for a state the merge base did not have, which also skips shooting it). A section without a `url` is prose only, which covers the spec-example sections and "Also changed".

The comment opens with the disclaimer and a `via` line naming the script, then draws each state as the Before/After table #544's comment used, each image a `![…](./<file>.png)` reference with the route under it.

### Posting

`gh pr comment --body-file <comment> --attach <png>` per image, which rewrites each reference to its upload (N5). The script then reads the new comment back and refuses unless its body carries no image reference still pointing at a local file and one uploaded image per PNG. Only then does it save every earlier comment carrying the script's `via` line to `tmp/pr-screenshots/<pr-number>/replaced-<comment-id>.md` and delete it (AC6), and it checks that exactly one such comment remains (AC5).

## Steps

- ::S1:: In `lib/pr_screenshots.rb` (new), the states file's loading, one capture plan per state and the comment's rendering, with `spec/lib/pr_screenshots_spec.rb` (new) covering a signed-in state's plan (sizes, theme, the per-side mint step and its `cwd`, the picker in `remove`), a signed-out state, a state with a `before` text, a prose-only section, the rendered body's references and route paths, and the refusal without `CAPTURE_PATH` (AC1, AC3, AC4, AC8)
- ::S2:: In the same module, running the tool on a plan and raising an error that names the state when it exits non-zero, specced with a stand-in tool that prints a timeout and exits 1 (AC7)
- ::S3:: In the same module, the exports, the three refusals, the two servers and their teardown, and the posting with its read-back and replacement (AC2, AC5, AC6, AC7)
- ::S4:: `bin/pr-screenshots` (new), parsing the two arguments and calling the module, printing usage on a wrong count
- ::S5:: In `.agents/gh-solo.md`, *Screenshots per criterion* points at `bin/pr-screenshots` and states the states file format, `CAPTURE_PATH` included (AC9)
- ::S6:: Retake #544's screenshots on a scratch pull request: push `d371ffd` and `dd339b8` as two scratch branches, open a draft PR from the second into the first, prepare this worktree's development database, write a states file for #544's AC1, run the script twice so the second replaces the first, and record both runs in a comment on this PR before closing the scratch PR and deleting its branches (N6)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-29_GHI-548_pr-screenshots-script.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-29_GHI-548_pr-screenshots-script.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/lib/pr_screenshots_spec.rb` passes, and is seen failing on these mutations: the mint step's `cwd` set to the checkout instead of the side's export, `[data-picker]` dropped from `remove`, the phone size changed to 375, `colorScheme` dropped, the `CAPTURE_PATH` check removed, and the state's heading dropped from the capture error
- ::V4:: `mise exec -- bin/rubocop lib/pr_screenshots.rb bin/pr-screenshots spec/lib/pr_screenshots_spec.rb` exits 0
- ::V5:: S6's first run exits 0 and leaves exactly one comment carrying the script's `via` line on the scratch PR, with no image reference in its body still pointing at a local file
- ::V6:: S6's second run exits 0, leaves exactly one such comment with a new id, and leaves `replaced-<first-id>.md` holding the first comment's body
- ::V7:: A run against the scratch PR with a `wait` selector that never appears exits non-zero naming the state, and afterwards nothing listens on either port the run printed and no `capture-` Chromium profile process remains
- ::V8:: `bin/pr-screenshots` with `CAPTURE_PATH` unset exits non-zero with a message naming `CAPTURE_PATH`
- ::V9:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the retaken pictures match #544's own: that Before shows no Who's coming line and After does, on the same rows, is the owner's to judge by putting the scratch PR's comment beside #544's.

## Open questions

None.

## Settled

None yet.
