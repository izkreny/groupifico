# Testing conventions for this repository

The rules specs are written and reviewed against. This file wins on any conflict about testing. The suite's model layer already exists on `main` - model specs and factories - and the layers above it have arrived with #149; this file predates them so that work is reviewed against agreed rules instead of establishing them mid-diff. A spec that predates a rule here gets aligned when next touched, never in bulk. The local gate and CI facts live in [`.agents/gh-solo.md`](gh-solo.md).

## Framework choices

RSpec (`rspec-rails`) with FactoryBot (`factory_bot_rails`), plus `capybara` and `cuprite` for the system layer, driving Chromium over the DevTools Protocol per [`docs/adr/2026-09-04_browser-verification_0005.md`](../docs/adr/2026-09-04_browser-verification_0005.md). `rubocop-capybara` carries the Capybara cops. This is a deliberate deviation from the 37signals default of Minitest with fixtures, and no alignment pass "fixes" it: testing is where this repository keeps its own choices.

## Philosophy

Kent Beck's, without the test-first ordering. Tests ship in the same commit or PR as the behavior they cover, not before, not later; security fixes always include a regression test.

- **A test is an executable specification.** Every example answers "in scenario X, what should happen". "It works correctly" is not a description.
- **Test behavior, not implementation**, so tests survive refactoring.
- **Never add production complexity for testability.** No test-induced design damage.
- **Watch a new test fail once**, on the pre-fix input or the wrong value. A test never seen red proves nothing.
- **Never mix behavior changes with refactoring in one commit**, in the code or in the specs. The commit is the unit, never the pull request.

## Spec layers and what each covers

- **Model specs** for validations, associations and domain logic. This is where business outcomes are asserted. Validations and associations use the installed `shoulda-matchers` one-liners; hand-rolled checks are for behavior the matchers cannot express.
- **Request specs** for controller behavior: one file per controller, every action covered, over real HTTP. No controller specs, ever: request specs are the one layer that covers controllers.
- **Helper specs** for helpers that carry logic.
- **Policy specs** for who may do what, written per the `action-policy-guru` skill. **A policy spec never describes an alias rule**: `describe_rule` on an alias runs the pre-checks with `result.rule` still the alias's name, while `authorize!` resolves the alias first, and `ApplicationPolicy#write_rule?` reads `result.rule`, so the spec would let a paused member through where the request refuses them. The rule an alias points at is described, and the alias is asserted with `be_an_alias_of`.
- **System specs**: every view and every flow, one spec file per view or flow, run on the owner's machine and never on a CI runner, so the suite's length costs no runner time. **Extend the file that already covers the view or flow; a new file is for a view or flow no file covers yet.** That is what keeps the suite accumulating instead of being rewritten in every pull request. A system spec asserts what only a browser shows: that an element paints, that a Turbo navigation lands, that a control behaves when used; whether an element is present or absent for a given member is the request spec's assertion, per the duplication rule below. The layer's conventions:

  - **Nothing reports the suite to GitHub.** It runs from `bin/ci` and no check requires it, so **running `bin/ci` before marking a pull request ready is required rather than merely advisable** - the `## Verification` box on the pull request is the only gate, and ticking it is a claim that the run happened.
  - **A spec signs in with `sign_in_as`, which sets the session cookie through the driver.** Everything except authentication sits behind a session, so a browser pass through the sign-in cycle in each spec is a cost the whole suite pays; `sign_in_through_the_browser` exists for the one spec whose subject *is* that cycle.
  - **Assert that an element paints, with `expect(page).to paint "#alert"`,** never that its class is in the markup. The matcher composites the element's background over the first opaque ancestor on a canvas and reports the WCAG contrast ratio, because a translucent fill reads uncomposited from `getComputedStyle` and this palette resolves to `oklch(...)`, which no `rgb()`-shaped parser survives. Its control in `spec/system/paint_matcher_spec.rb` is watched failing, and any change to it is watched failing again.
  - **Every spec covering a screen asserts that it has no accessibility violations, with `expect(page).to be_accessible`.** The matcher runs Deque's axe-core over the rendered page against the cumulative WCAG 2.1 AA tags, catching what no request spec reaches: an icon-only button with no accessible name, an input with no label, a segmented control with no roles. Neither it nor the paint assertion above replaces the other: axe reads computed style and measures text against its surface, while `paint` composites an element's own background over its ancestor's, so an element carrying a class Tailwind never compiled passes axe green. `spec/support/axe.rb` is the one place the tag list lives, and the only place a rule would ever be skipped; nothing is skipped today. Its control in `spec/system/axe_matcher_spec.rb` is watched failing on the same terms as the paint matcher's.
  - **The suite refuses to run without a compiled stylesheet**, because an unstyled page makes every paint assertion pass for the wrong reason. `bin/ci` builds it; a bare `bin/rspec spec/system` does not, and says so.
  - **`spec/system` stays out of a bare `bin/rspec` run** through `.rspec`'s exclude pattern. `bin/ci` and the `test` job on GitHub run `parallel_rspec`, which never reads that pattern, so each names the directory in an `--exclude-pattern` of its own. **Naming the directory is what admits it**, `bin/rspec spec/system`, and no flag overrides anything: RSpec joins the exclude pattern onto the path it is given, so the pattern matches nothing once that path is `spec/system` and bites only when the path is `spec` or absent.
  - **Each of the processes `bin/ci` runs the suite in starts its own Chromium**, per *Determinism*. By hand, `bin/rspec spec/system` runs it in one process, and `bundle exec parallel_rspec -n 4 spec/system` runs it as `bin/ci` does, once the databases are prepared as that section says.
  - **`spec/styleguide` holds the styleguide page's system specs, and `bin/ci` never runs them.** They are `type: :system`, so every convention here applies, and the same exclude pattern keeps them out of a bare `bin/rspec`; `bin/ci` excludes the directory from its "Tests: Rails" step and names only `spec/system` in "Tests: System", so `bin/rspec spec/styleguide` is the one way they run.
  - **Chromium is named explicitly**, through `CHROMIUM_PATH` or the usual Chromium names, never left to Ferrum's own lookup, which takes Chrome first where both are installed. A paint assertion is a claim about rendered pixels, so which engine drew them is part of what it means.
- **View specs**: banned by default. The one carve-out, judged case by case on the PR, is a partial carrying conditional or permission logic that request specs cannot easily reach - the pattern the few real-world heavy users of the layer (gitlabhq, identity-idp, alaveteli) reserve it for. Routine views are covered by request specs asserting the key HTML, and by system specs.

**Never duplicate the same behavior assertion at multiple layers.** A request spec asserts the visible outcome: `expect(response).to redirect_to(order_path(Order.sole))` at most, or that the rendered HTML does or does not carry a link a given member may see. The business outcome belongs in a model spec that builds its own record: `order = create(:order, items: two_items); expect(order.total).to eq(90)`. The system spec for the same page does not repeat either; it asserts what the browser adds, such as the link painting and leading where it says.

## The signed-in/signed-out pairing pattern

Every controller action is asserted in two contexts, signed in and not signed in. The signed-out surface is whatever declares `allow_unauthenticated_access` - today the sign-in form (`sessions#new`/`#create`), the emailed link's two halves (`sign_ins#show`/`#create`), the sign-up form (`sign_ups#new`/`#create`) and its confirmation (`sign_up_confirmations#show`/`#create`), both routed in development, test and demo only, the join link's page (`join_requests#new`), which draws its email form only signed out, and that form's submission and its check page (`join_requests/sign_in_links#create`/`#show`), and the development element picker's store (`picks#index`/`#create`), which answers alike in both. Those actions assert their signed-out rendering; every other action's signed-out context asserts the redirect to the login page. When an action's access changes, its paired contexts change with it.

Signing in is `sign_in_as(user)` from `AuthenticationHelper` in `spec/support/`, loaded by the support glob in `spec/rails_helper.rb`. It is Rails' own generated helper, copied from the `authentication` generator's `session_test_helper.rb.tt`, because `app/controllers/concerns/authentication.rb` is that generator's concern: it creates the `Session` row and sets the signed `session_id` cookie, so `resume_session` reads the cookie and finds the row on every request exactly as in production. It stubs nothing: assigning `Current.session` a real `Session` is what `start_new_session_for` itself does, and `Current` is domain, which the Mocking discipline section below forbids stubbing. Because it names no credential, it survives #139 replacing passwords with email links.

Authorization tests assert the negative space: forbidden access returns the redirect or 403/404, not just that allowed access works.

## What to assert

- **Observable outcomes, not method calls.** `have_received` tests means rather than ends; let the real code run and assert on what it did.
- **Essentials only.** If the response body is checked, `expect(response).to have_http_status(:ok)` next to it is redundant noise.
- **Hand-derived literals**, never expected values computed by the code under test - such a mirror assertion passes no matter what the code does.
- **Behavior, not constants**: "a failing call is retried 5 times", never `expect(MAX_RETRIES).to eq(5)`.
- **No `.first`/`.last`** (order-fragile); prefer `expect { … }.to change { Model.where(…).count }.by(1)`.
- **The mutation check** when reviewing: mentally break the production code (wrong branch, missing side effect, empty return) and name the example that catches it. A mutation nothing catches marks the behavior as unprotected, or the test as tautological.

## Mocking discipline

- **Mock only at boundaries**: external APIs, network, time, randomness. Never your own domain logic, ActiveRecord queries, or factories.
- **Never stub the system under test.**
- **Verified doubles only**: `instance_double`/`class_double`, so a typo fails the spec.
- **`travel_to`/`freeze_time`** for anything time-dependent; a time assertion without them is a red flag.
- External HTTP is blocked suite-wide: the `webmock` gem and `WebMock.disable_net_connect!` in `spec/rails_helper.rb` close the net as standing setup, not need-driven.

## Lazy loading

- **A lazy load on a record that a `has_many` loaded lazily raises under test.** `config/environments/test.rb` turns on `strict_loading_by_default` in `:n_plus_one_only` mode, which marks those records, so a row of `@group.events`, `@group.events.find` and each record a `dependent: :destroy` cascade loads by itself all raise on an association they did not preload. `config/environments/development.rb` sets the same rule and raises too, so a page clicked through while working stops on a view no spec renders.
- **The list an index scopes is strict, through `authorized_scope`.** The mode leaves two kinds of record unmarked: a list fetched straight off a model class, such as `Group.all` on `groups#index`, and a record an `includes`, `preload` or `eager_load` brought in, so a preload one level short - `@group.events.includes(:registrations)` with each registration's `member` left out - is an N+1 the default would never catch. `ApplicationController#authorized_scope` appends `.strict_loading`, which marks every row a list returns and every record its preloads bring in, and `verify_authorized_scoped` already refuses an index that skips `authorized_scope`, so no index needs the call written out. The guard counts one `authorized_scope` call per action, so a second list an index builds outside it - `groups#index`'s `@memberships` today - is not marked, and neither is a list a show action builds - `members#show`'s managed events and `addresses#show`'s events; their per-row reads are the author's to preload. In production the violation action is `:log`, which Rails reports at debug level, so there a missed read costs a query rather than a 500.

  Which reads raise under test, as measured on this setup:

  | Read                                                                                      | Raises | Why                                                                                |
  |-------------------------------------------------------------------------------------------|--------|------------------------------------------------------------------------------------|
  | One record loaded alone, `Session.find(id).user`                                          | no     | one query, never one per row                                                       |
  | A record a spec just built, `create(:member).roles`                                       | no     | the same                                                                           |
  | Rows through a `has_many`, `group.members.each { it.roles }`                              | yes    | each row a `has_many` loads lazily is marked                                       |
  | One record through a `has_many`, `group.members.find(id).roles`                           | yes    | the same marking, though it is one record                                          |
  | Rows chained off that record's own `has_many`, `@member.managed_events.order(:starts_at)` | no     | that owner is strict in `:all` mode, which hands the rows `strict_loading!(false)` |
  | Rows off the model class, `Member.where(group:).each { it.roles }`                        | no     | unmarked, unless the relation calls `.strict_loading`                              |
  | Preloaded rows, `Group.includes(:members)` … `member.roles`                               | no     | unmarked, unless the relation calls `.strict_loading`                              |
- **Fix it with a preload where the records are loaded**: the model's `preloaded` scope, which holds what its screens read (`Event.preloaded`, `Member.preloaded`), the `PRELOADS` line of the action whose finder loaded the record (`EventsController`, `MembersController`), or the parent's own preload before a destroy cascade. A spec that reads an association through one uses the same scope. Never `strict_loading!(false)` on a record.
- **The one opt-out is `strict_loading(false)` on a relation, with a `WHY:` comment at the call site.** A caller that reads an association per row preloads it instead.

## Factories

- **Minimal factories**: only required fields with sensible defaults. No "just in case" attributes, no factories-as-fixtures like `create(:admin_user_with_premium_subscription)`; variation comes from traits, uniqueness from sequences, and associations are declared sparingly because they cascade record creation.
- **A trait that exists is used.** Building inline what a trait already names is a second spelling of one fact, and the next reader cannot tell which is intended. When an example needs a variation no trait covers, that is the signal to add one - or, where the combination is genuinely one-off, to be explicit and say so.
- **`build`/`build_stubbed` over `create`** when the database is not the point.
- **Faker fills descriptive, unconstrained fields and the seeds**; anything a validation constrains or an assertion reads gets a sequence or a literal, because random data deciding a test's outcome makes failures unreproducible.
- **Faker's `unique` is not a sequence**: it retries over a finite pool and raises once the pool runs dry. A constrained field takes a sequence; an unconstrained one drops `unique`.
- Use the bare `FactoryBot::Syntax::Methods` forms: `create(:user)`, never `FactoryBot.create(:user)`.
- One factory per model, in `spec/factories/`.

## Style

- `describe '.class_method'` / `describe '#instance_method'`; contexts start with when/with/without; no "should" in descriptions.
- **Inline setup over `let`/`before`**: the preconditions of an example are visible in its body. Reach for `let` only when three or more examples share the exact same object; over-use of `let`/`subject`/`before` is DRY taken too far in tests.
- `described_class` stays: it is the `rubocop-rspec` default and fighting the linter costs more than it buys.
- Arrange-Act-Assert visible in every example; specs are flat and static, no loops or clever helpers; concrete examples over abstractions.
- Nested contexts at most three deep, matching the `RSpec/NestedGroups` default; a genuinely necessary fourth level is a conversation with the owner, never an inline `rubocop:disable`. Never test private methods; test through the public one or make it public.
- One *behavior* per example. Several expectations are fine when they assert facets of that one behavior - a request spec checking the response and its side effect - and a second behavior gets its own example. `RSpec/MultipleExpectations` stands at `Max: 4` in `.rubocop.yml`, raised from the default `Max: 1` because a request spec asserting a redirect and the side effect that earned it is one behavior in two expectations. An example that genuinely needs a fifth facet either splits, or the ceiling itself is a conversation with the owner.

## Determinism

- **No `sleep`, ever.** Explicit waits. In Capybara: semantic selectors first (`:label`, `:button`, `:link`, `:field`) and never OR-chained `has_css?` calls. **Never a negation matcher directly after `visit`**, which can be satisfied before the navigation resolves; assert the positive instead. `rubocop-capybara` enforces that last one.
- **Every sheet or dialog a spec opens is opened through `open_sheet` from `spec/support/pointer_helper.rb`**: `open_sheet { click_button "Remove" }`. A sheet slides and fades in after `showModal()`, so a press sent while it moves lands on whatever is under the pointer, and a colour or layout read measures a sheet that is half-faded or still moving; either passes in some runs and fails in others. The rule has no exception for a sheet that is only read, because an exception is a judgement each new spec has to get right, and a missed one fails only some of the time.
- **Every layout read waits for the page to settle, through `measure` or `settled` from `spec/support/settle_helper.rb`**: `measure("…")` for a script run on the page, `settled.find(selector).evaluate_script("this…")` for one run on an element, and `settled.execute_script` for a scroll the spec makes before reading. Each waits until no web font is loading, every Stimulus controller on the page has connected and no finite animation runs. A read straight after `visit` can measure the fallback face before the web fonts swap in, or a row before its controller has moved it, so it passes alone and fails under a loaded `bin/ci`. `PointerHelper`'s presses wait the same way, and `spec/system/settle_helper_spec.rb` is the wait's control, watched failing with each condition removed.
- **No test interdependencies**: the suite passes under any order.
- **No spec relies on a file, a port or a directory that another process may be using at the same moment.** `bin/ci` runs the specs, and then the browser suite, in four processes at once through `parallel_tests`, each with its own test database. `config/ci.rb` holds the number and the reason for it. The `test` job on GitHub runs the specs the same way, with the number in `.github/workflows/ci.yml`. By hand, a bare `bin/rspec` runs the specs in one process. To run them as `bin/ci` does, prepare the databases with `bundle exec parallel_test -n 4 -e 'bin/rails db:test:prepare'`, then run `bundle exec parallel_rspec -n 4 --exclude-pattern 'spec/(system|styleguide)/' spec`.
- Cover the edges deliberately: nil, empty collections, boundaries.
- Keep the output clean: a suite where anything new is immediately visible. When silencing noise, the fix may change how a test runs, never what it covers.

## Red flags

Over-mocking internal code; duplicate assertions across layers; unit tests for one-line delegations; mock setup longer than the test; setup hidden away from the example that depends on it (Mystery Guest); a test that fails on every intentional change but never on breakage; hand-rolled HTML strings where production renderers would stay in sync automatically.

