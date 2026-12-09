# Rails style overrides for this repository

Per-repo facts for the `rails-style` skill: where this repository deliberately deviates from the skill's defaults. This file wins on any conflict with the skill; anything not listed here follows the skill.

## Authorization: Action Policy

Decided 2026-08-25: authorization goes through [Action Policy](https://github.com/palkan/action_policy) policy objects, not the `rails-style` model-predicate default. `app/policies/` is intended, not a violation. How a rule, a pre-check, an alias, a scope or a policy spec is written is the `action-policy-guru` skill's to say and is not restated here; what this repository adds to it is that `ApplicationPolicy` is the superclass every policy inherits and `ApplicationController` enables `verify_authorized`. Every `skip_verify_authorized` in this repository is permanent and names its own actions: `SessionsController`, `SignInsController`, `SignUpsController`, `SignUpConfirmationsController` and `JoinRequests::SignInLinksController` because they are unauthenticated by design, `JoinRequestsController` because the join link is the visitor's whole standing, signed in or not, and holding it is the permission its signed-in `create` acts on, granted by whoever the Members table let create it, `UsersController` because every one of its actions acts on `Current.user` alone, `Groups::InvitationsController` because it finds the caller's own membership through `Current.user` and never through the URL, so its page, Join and Decline have one possible input each, `StyleguidesController` because opening its development-only page is no decision, each control on it asking the signed-in user's own policies, and `Styleguides::SessionsController` because its development-only switch may sign in as any member, the environment and sign-in being its whole gate. Each skip's own comment carries the reasoning; there are no temporary skips, and a new one is a conversation rather than a TODO. The reasoning and the alternatives weighed are in `docs/adr/2026-08-25_authorization-with-action-policy_0003.md`.

## Shared controller concerns

Decided 2026-12-09, on PR #644's RF15: a controller concern holding only private methods is intended when two or more controllers include it, as 37signals ship Campfire's `OneImportAtATime` and `RawRequestBody`, so the repository's shared controller concerns are not a violation. The skill's "private-only concerns: inline them" still holds for a concern extracted out of a single class, which is the anemic extraction it targets.

## Committed stack

The TECH STACK section of [AGENTS.md](../AGENTS.md) is the committed stack; treat everything it names as settled, never as candidates for the skill's gem skepticism.
