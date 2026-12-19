# Dependency conventions for this repository

What an update round is, how each dependency in it moves, what holds some of them where they are, and what a Dependabot pull request is for. This file wins on any conflict about dependency work. The GitHub conventions around the pull request that carries it live in [`gh-solo.md`](gh-solo.md), and the local gate is `bin/ci`, which that file owns.

Read this before opening or working an update issue, bumping a gem or any other package, editing `Gemfile`, `Gemfile.lock`, `package.json` or `package-lock.json`, or acting on a Dependabot pull request.

## An update round

**One update issue covers every upgradable package in the repository**: Ruby and its toolchain, the gems, Node and the npm packages, the vendored daisyUI and the GitHub Actions. A round is never split per ecosystem. The inventory below is taken whole before the issue's scope is fixed, and whatever it finds either moves in that round or is named in the issue as deliberately left where it is, so no ecosystem waits for someone to notice it.

**Every Ruby and Node command in a round runs as `mise exec -- <command>`**, so the worktree's `.ruby-version` and `.node-version` decide which Ruby and Node answer, rather than whatever the shell started with. It matters most in a round that moves Ruby or Node, where the shell still carries the version the branch is replacing. The commands in this section and in *The update order* are written that way, except the owner's installs, which name the version they install, and a Ruby or Node command this file names elsewhere, `bin/ci` included, runs the same way.

### The inventory

Each entry is what to compare and the commands that read both sides:

- **Ruby**: `.ruby-version` against `mise latest ruby@<major.minor>` for a patch and `mise latest ruby` for a new minor, which is a decision for the issue rather than a routine bump. The `Dockerfile`'s `ARG RUBY_VERSION` names the same version.
- **RubyGems**: `mise exec -- gem --version` against `mise exec -- gem list --remote --exact rubygems-update`.
- **Bundler**: the `BUNDLED WITH` line in `Gemfile.lock` against `mise exec -- gem list --remote --exact bundler`. Never `bundle --version`, which answers the locked version, per *The `BUNDLED WITH` trap* below.
- **Node**: `.node-version` against `mise latest node`, and where each major stands in its life against the release schedule, `gh api repos/nodejs/Release/contents/schedule.json -H 'Accept: application/vnd.github.raw' --jq '."v<major>"'`, read for the current major and the next one, since its LTS and maintenance dates decide whether a major is worth taking early.
- **The gems**: `mise exec -- bundle outdated`, transitive gems included, since a transitive bump is still a bump the round takes. The gems held below their latest release appear in it and stay where they are.
- **The npm packages**: `mise exec -- npm outdated` and `mise exec -- npm audit`, both after `mise exec -- npm ci`. An audit finding is in scope even where nothing is outdated, which `npm outdated` cannot see.
- **The GitHub Actions majors**: every `uses:` line, `grep -ho 'uses: [^ ]*' .github/workflows/*.yml | sort -u`, against `gh release view --repo <owner>/<action> --json tagName --jq .tagName` for each. Every `uses:` names a major tag, so only a new major is an edit.
- **The importmap pins**: `config/importmap.rb` pins Turbo and Stimulus to the files the `turbo-rails` and `stimulus-rails` gems serve, so they move when those gems appear in `bundle outdated` and never on their own. `grep -n '@[0-9]' config/importmap.rb` finding nothing confirms that no pin carries an npm version; a pin it does find moves with `mise exec -- bin/importmap outdated`, and that command alone cannot tell no npm pins from current ones.
- **The vendored daisyUI**: `grep -o 'var version = "[^"]*"' app/assets/tailwind/daisyui.mjs` against `gh release view --repo saadeghi/daisyui --json tagName --jq .tagName`. No package manager reports it as outdated, so this comparison is what finds it.
- **The Litestream image**: the `litestream/litestream` tag in `config/deploy.production.yml`, `grep -o 'litestream/litestream:[^ ]*' config/deploy.production.yml`, against `gh release view --repo benbjohnson/litestream --json tagName --jq .tagName`. Dependabot reads no `config/deploy.production.yml`, so this comparison is what finds it, and the same tag appears in `docs/BACKUP.md`, which moves with it.
- **The followed skills**: every skill the repository's instruction files name as one it follows and that publishes tagged releases, each version recorded under *The followed skills* below against the newest `<skill>_<version>` tag in that skill's source repository, `git ls-remote --tags --sort=v:refname <source> '<skill>_*'`. No package manager reports a skill as outdated, and a skill that moves can change a rule the repository's files encode, so this comparison is what finds it.

## The update order

The toolchain moves before any gem does, so the bumps are resolved and locked by the Ruby and the Bundler the branch declares rather than by the ones it replaces. The ecosystems outside Ruby follow the gems, each in its own commit.

1. **Ruby, when it moves**: the owner runs `mise use -g ruby@<version>`, since that is a machine-wide install. It installs that release and makes it the machine's global Ruby, so the global Ruby stays on the latest release too; `.ruby-version` outranks it, so this changes nothing inside the repository. Where something else on the machine cannot take that Ruby yet, the owner runs `mise install ruby@<version>` instead, which installs it and leaves the global Ruby alone. The branch then names the same version in `.ruby-version` and the `Dockerfile`'s `ARG RUBY_VERSION` together, in its own commit. `mise upgrade --bump` cannot do this step: it installs the release and then refuses to write `.ruby-version`, an idiomatic version file, even though its `--dry-run` reports that it would.
2. **RubyGems and Bundler, by hand**: `mise exec ruby@<ruby-version> -- gem update --system`, then `mise exec ruby@<ruby-version> -- gem install bundler -v <version>`, which puts the gem in the cache the next step checksums. Both are machine-wide installs, so the owner runs them and no agent does. RubyGems and Bundler belong to one Ruby, and a bare `mise exec --` updates whichever Ruby the shell's current directory resolves, so the version is named in the command, which then works from any directory. Nothing in the repository changes at this step.
3. **The lockfile's declaration of it**, `mise exec -- bundle update --bundler=<version>`. The version is named and never implied, for the reason in *The `BUNDLED WITH` trap* below. It also writes Bundler's own `bundler (<version>) sha256=…` line under `CHECKSUMS`.
4. **The gems, with `--conservative`**, so nothing outside the named gems moves and the lockfile diff stays readable: `mise exec -- bundle update --conservative <gem> <gem> ...`.
5. **Each major release in its own commit**, so it stays revertable without unpicking the minor bumps beside it. Read its changelog before bumping, and read it closely where the gem arrives transitively, since nothing in `Gemfile` asked for it and a clean `bundle outdated` is the only thing the bump buys. **The `state_machines` gems count every minor as a major**: `state_machines`, `state_machines-activemodel`, `state_machines-activerecord` and `state_machines-audit_trail` have changed behaviour in minor releases days apart, per ADR 0008, so a minor bump of any of them gets its own commit and its changelog read closely, with the member status transition specs as the guard.
6. **Node, when it moves**: the owner installs it, and the branch names the major in `.node-version`, which the CI `lint` job's `actions/setup-node` reads, then runs `mise exec -- npm ci` under it.
7. **The npm packages**: an outdated one moves by naming its version, `mise exec -- npm install --save-exact <package>@<version>`, which keeps the exact pin `package.json` carries. Then `mise exec -- npm audit fix`, **never with `--force`**: without it the fix stays inside the ranges `package.json` declares and moves `package-lock.json` alone, where `--force` may install a breaking major. An advisory only `--force` can fix is a decision for the issue. **Wherever the installed `@herb-tools/linter` is ahead of `.herb.yml`'s `version:`**, whether it moved in this round or an earlier one, run `mise exec -- node_modules/.bin/herb-lint --upgrade`, since that key locks the rule set and a rule the new release adds stays off until it moves. The upgrade writes `enabled: false` only for a newly arrived rule with `error` or `warning` offenses and enables every other one, so a rule whose offenses are `info` or `hint` arrives enabled and turns `bin/ci` red under `.herb.yml`'s `failLevel: hint`; a full `mise exec -- node_modules/.bin/herb-lint --ignore-disable-comments` run after the upgrade is what finds it. Neither outcome is left as written: each arrived rule is decided on its own in `.herb.yml`, enabled or disabled, with a comment saying why.
8. **The vendored daisyUI**, through `bin/update-daisyui`, naming the old and new versions in the commit body, since the script fetches whatever release is newest and takes no version. This holds until #273 lands; #273 replaces this step with daisyUI moving as an npm package in the step above.
9. **The GitHub Actions majors**, by editing the tag on each `uses:` line, with the action's release notes read first for inputs the workflow passes.
10. **The Litestream image**, by editing its tag everywhere `docs/BACKUP.md` and `config/deploy.production.yml` name it, with the release notes read first for changes to the configuration keys `config/litestream.yml` uses. A merge and a `bin/kamal deploy -d production` leave the running accessory on its old image, since `deploy` never boots an accessory that already exists, so after the merge the owner runs `bin/kamal accessory reboot litestream -d production`, which stops and removes the container and starts one from the new tag. `bin/kamal accessory details litestream -d production` showing the new tag is what proves the move, since the inventory's comparison reads only the repository.
11. **A followed skill, when it moves**: the owner installs the new version, since that is a machine-wide install. The branch then reads the changes between the two tags in the skill's source, adapts every file that encodes the skill - where the instruction files name it, the repository's deviations from it, the config it reads, and any spec or comment that states one of its rules - and records the new version under *The followed skills* below.

Then check the `Gemfile.lock` diff by eye against the trunk's copy: nothing should have moved beyond the gems named and, where the lockfile's declaration moved, the `BUNDLED WITH` line and the `bundler (<version>)` checksum line.

## After the merge

**Nothing a round moves reaches production until the owner deploys it.** So once an update round's pull request merges, the agent hands the owner the deploy commands to run inside the session, each on its own line and typed with a leading `!` so its output lands in the session:

- `bin/kamal deploy -d production`, after every round.
- `bin/kamal accessory reboot litestream -d production`, where the round moved the Litestream image, per step 10 of *The update order*.
- Any step the round's Kamal release notes require before a deploy, ahead of the deploy it unblocks, such as `bin/kamal proxy reboot -d production` when a release raises the minimum kamal-proxy version. A proxy reboot takes every app on the host down briefly, so the uptime checks are paused first, as `docs/UPTIME.md` describes.

`config/deploy.yml` sets `require_destination: true`, so every command names `-d production`.

## The followed skills

The version each skill was last aligned to, which the inventory compares against its newest tag:

- **`gh-solo`** 6.1.0, encoded in [`gh-solo.md`](gh-solo.md), its settings block included.
- **`action-policy-guru`** 1.0.1, encoded in `AGENTS.md`, [`rails-style.md`](rails-style.md), [`testing.md`](testing.md) and the alias comments in the policy specs.
- **`rails-style`** 1.0.0, encoded in `AGENTS.md` and [`rails-style.md`](rails-style.md).

## What an update round may fix

**Adapting the code to a bump goes in the round's pull request at any size**: a renamed API, a deprecation, a new cop or lint rule, a changed test-driver default - anything that leaves what a user sees unchanged.

**A behaviour change the bump reveals goes in the round only when it is small**: at most 3 files and 5 changed lines, specs included, and named in the issue so the round's scope says so. Anything larger is a separate issue, and the package that revealed it stays at its old version, named in the round's issue as deliberately left, until that issue lands.

## The changelog impact check

A package that ships markup or CSS, such as daisyUI or `rails_icons`, can change how the app renders without a line of the app's own code moving, and its source sits outside the diff in a gem or in `node_modules`. So **the round's plan carries the evidence for every such package that moves**, and the review judges that list against the diff:

- **The changelog entries** between the old and new versions that touch a class, component or attribute the app uses.
- **The views each one reaches**, found by searching for it, as in `grep -rln '<class or attribute>' app`.
- **The specs that cover those views**, by path, with any view no spec covers named as such.

## The `BUNDLED WITH` trap

`bundle help config` documents the `version` key as defaulting to `lockfile`, so inside this repository Bundler re-execs whatever `BUNDLED WITH` declares. A newly installed Bundler is therefore invisible until the lockfile names it: `bundle --version` answers the locked version, and a bare `bundle update --bundler` writes that same locked version straight back rather than moving it. Name the version.

Pinning `BUNDLE_VERSION=system` to sidestep this is the option #72 considered and rejected. `ruby/setup-ruby` with `bundler-cache: true` and no `bundler:` input installs the version `BUNDLED WITH` names, and the `Dockerfile`'s `bundle install` reaches the same version through the same lockfile switch, so that line is the whole propagation and a lock disagreeing with the installed Bundler self-switches on every invocation.

## Gems held below their latest release

None of these is a defect to fix here and none needs re-investigating. Re-read the requirement when it next comes up, and move on.

Held by upstream requirements rather than by anything in this repository, so `Gemfile.lock` is where to read them:

- **`diff-lcs`** stays below 2.0. `rspec-expectations` and `rspec-mocks` both require `diff-lcs (>= 1.2.0, < 2.0)`. It moves when rspec does.
- **`marcel`** stays below 2.0. Rails' `activestorage` requires `marcel (~> 1.0)`. It moves when Rails does.
- **`prism`** stays below 2.0. `ruby-lsp` requires `prism (>= 1.2, < 2.0)`. It moves when ruby-lsp does.

## A Dependabot pull request is a notification, and is never merged

It says an update exists. The bump lands by hand, in a pull request that closes an update issue, so the change arrives with a plan, a commit message in this repository's own vocabulary and a review like any other.

**Dependabot closes its own pull request once `main` carries the version.** Observed on #201, whose timeline shows it commenting that the gem is up to date, closing the pull request and deleting its branch, seconds after #205 landed the same bump by hand. So a bump that lands needs no manual close, and only a bump that is declined or deferred has to be closed by hand.

## Dependabot's labels are an upstream artefact, and are left alone

`.github/dependabot.yml` sets `labels: []` on every update entry, which is the mechanism GitHub documents for suppressing every label it would otherwise apply. **GitHub's backend ignores it**, per the open [dependabot/dependabot-core#11783](https://github.com/dependabot/dependabot-core/issues/11783), a recurrence of [#6858](https://github.com/dependabot/dependabot-core/issues/6858). The decision is made in the closed-source job generator rather than in `dependabot-core`'s own labeler, which handles an empty list correctly, so no change to that config file fixes it and the empty list stays as the correct declaration of intent.

The labels this produces, as a rule rather than a list, because the set grows whenever an ecosystem is added:

- A `dependencies` label on every Dependabot pull request.
- One ecosystem or language label per package manager configured in `.github/dependabot.yml`.
- The SemVer labels `major`, `minor` and `patch`, wherever those already exist in the repository.

**Leave every one of them alone.** Deleting a label undoes itself on the next weekly run, which recreates it if it is missing, and none of them is part of this repository's own taxonomy: the layer labels in the settings block of [`gh-solo.md`](gh-solo.md) are what this repository labels with, on issues rather than on pull requests. A label appearing on a Dependabot pull request is upstream's doing and carries no meaning here.
