> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: show own page for dead join links (#599)

## Approach

Both `set_group`s stop raising and render `join_requests/dead_link` (new) with `status: :not_found` in its place, still from the `before_action`, so the chain halts before anything is written or mailed (N1). The template copies the shape of the shipped check-your-inbox page, `app/views/join_requests/sign_in_links/show.html.erb`: a title, an `h1` and one paragraph, in the `entry` layout both controllers already declare (N2). Nothing in it reads `params[:token]` or the group, which is what keeps AC3's four bodies identical, and it offers no action the issue does not ask for.

The two lookups stay where they are rather than moving into a shared concern, since folding them is a refactor this branch does not need. Their WHY comments keep the reason (one answer for every failure, resolved before anything is written or mailed) and lose the claim that a missing record's 404 page is what answers. `docs/AUTHORIZATION.md` says the same thing in its join paragraph and changes with them.

AC3 and AC5 already hold on `main`, because every dead link gets the same stock page today and every other missing record gets it too, so their examples are guards: each is seen red under a named mutation rather than on the pre-change code. Implementation also checks that a non-HTML request with a dead token, such as `/join/new.json`, still answers 404 rather than 500 from a missing template, and pins the render to HTML if it does not.

## Steps

- ::S1:: `app/views/join_requests/dead_link.html.erb` (new): title and heading "This join link doesn't work", the paragraph "It may have been turned off or replaced. Ask whoever sent it for a new one."
- ::S2:: `set_group` in `app/controllers/join_requests_controller.rb` and `app/controllers/join_requests/sign_in_links_controller.rb` renders `join_requests/dead_link` (new) with `status: :not_found`, each WHY comment rewritten to match
- ::S3:: `spec/requests/join_requests_spec.rb`: AC1 asserts the heading and text on the turned-off link; AC2 asserts `header_text` against the hand-written unbranded brand name and tagline; AC3 compares the bodies of the turned-off, regenerated, never-minted and hash-token links; AC4 compares the Join button's response on a turned-off link with that link's page
- ::S4:: `spec/requests/join_requests/sign_in_links_spec.rb`: AC4 compares the email form's response on a turned-off link with that link's page
- ::S5:: `spec/requests/feedbacks_spec.rb`: AC5, another user's feedback still answers with `public/404.html`'s text
- ::S6:: `spec/system/join_page_spec.rb`: the dead page passes axe in light and in dark, its heading asserted first, and a signed-in visitor pressing Join after the link was turned off lands on it
- ::S7:: `docs/AUTHORIZATION.md`: the join paragraph says a dead token answers the join pages' own 404 page

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-599_dead-join-link-page.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-599_dead-join-link-page.md docs/AUTHORIZATION.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/join_requests_spec.rb spec/requests/join_requests/sign_in_links_spec.rb spec/requests/feedbacks_spec.rb` passes; the AC1, AC2 and both AC4 examples first seen red against the pre-change app code, the AC3 example seen red with `params[:token]` echoed into the template, and the AC5 example seen red with a `rescue_from ActiveRecord::RecordNotFound` in `ApplicationController` rendering the new template
- ::V4:: `mise exec -- bin/rspec spec/system/join_page_spec.rb` passes after `bin/rails tailwindcss:build`, its new dead-page examples first seen red against the pre-change app code
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the page reads well or sits right under the masthead; that is the owner's look on the PR's screenshots.

## Open questions

None.

## Settled

None yet.
