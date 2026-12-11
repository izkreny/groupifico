> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: deploy production as a kamal destination (#668)

## Approach

**The configuration.** `config/deploy.yml` gains `require_destination: true`, which Kamal 2.12.0 checks while it validates the configuration (`lib/kamal/configuration.rb`), so a command with no `-d` raises "You must specify a destination" before any SSH connection opens (AC1). The `litestream` accessory moves whole into `config/deploy.production.yml` (new), which Kamal deep-merges over the base file. The accessory's container stays `groupifico-litestream`, since an accessory's name is `{service}-{accessory}` with no destination in it (`lib/kamal/configuration/accessory.rb`), and `config/litestream.yml` does not change, so the R2 path stays the same (AC2). Every other key stays in the base file, because a production that is the only destination needs no other override. Splitting the rest out for demo is #419's work, done on #419's branch (N5).

**The secrets.** With a destination set, Kamal reads `.kamal/secrets-common` and then `.kamal/secrets.<destination>`, never `.kamal/secrets` (`lib/kamal/secrets.rb`). So `.kamal/secrets` (delete) is split in two. `.kamal/secrets-common` (new) gets `KAMAL_REGISTRY_PASSWORD`, which demo will share. `.kamal/secrets.production` (new) gets `RAILS_MASTER_KEY` and the five `LITESTREAM_*` lines. The `config/deploy.yml` comments, `config/litestream.yml`, and `docs/BACKUP.md` all say where secrets come from, and each is corrected.

**The hook.** `.kamal/hooks/post-deploy` passes `-d "$KAMAL_DESTINATION"` when the variable is set (N4). Kamal sets that variable in its own process before it reads the configuration, so the hook inherits it (`lib/kamal/configuration.rb`) and a production deploy rekeys in production's container (AC5).

**The switch is a migration (N1).** Kamal 2.12.0 names the app container `{service}-{role}-{destination}` and registers it with kamal-proxy under the same prefix (`lib/kamal/configuration/role.rb`, `lib/kamal/commands/app/proxy.rb`). It also finds containers by an exact `destination` label (`lib/kamal/commands/app.rb`). So the first `-d production` deploy cannot see `groupifico-web`, which runs today, and kamal-proxy refuses a second service that claims a host another service already holds (`ErrorHostInUse`, "host settings conflict with another service", in kamal-proxy's `internal/server/router.go`). That leaves one safe order:

1. Build the image, push it, and pull it onto the server while production still runs.
2. Stop the old container with the old configuration, from a checkout still on `main`. `bin/kamal app stop` removes `groupifico-web` from kamal-proxy and then stops it.
3. Deploy `-d production` from this branch.

Only the stop and the new container's boot fall inside the window. The old container is stopped, not removed, so `bin/kamal app start` from `main` is the way back. It is pruned only once the new one serves `/up`, and only by `bin/kamal app remove_containers` from `main`. That command prunes stopped containers labelled `service=groupifico` with an empty `destination` (`lib/kamal/commands/app/containers.rb`), which leaves production's container and `groupifico-litestream` alone. `bin/kamal app remove` is never run from `main`: it also deletes `.kamal/apps/groupifico` and prunes the images.

**The docs (AC6).** Production commands are given in `docs/BACKUP.md`, `docs/UPTIME.md`, `.agents/dependencies.md`, `docs/adr/2026-12-06_feedback-channel_0011.md`, and the `desc` strings of `lib/tasks/groups.rake` and `lib/tasks/members.rake`, which `bin/rails -T` prints. Each one gains `-d production`. `AGENTS.md` gives no Kamal command, so it does not change. The plans under `docs/plans/` are records of what ran at the time, and stay as written, per Q1.

## Steps

- ::S1:: Split `.kamal/secrets` (delete) into `.kamal/secrets-common` (new) and `.kamal/secrets.production` (new)
- ::S2:: Add `require_destination: true` to `config/deploy.yml`, move the `accessories` block into `config/deploy.production.yml` (new), and correct the comments in `config/deploy.yml` and `config/litestream.yml` that point at `.kamal/secrets`
- ::S3:: Make `.kamal/hooks/post-deploy` pass `-d "$KAMAL_DESTINATION"` when it is set, and add a set-variable example to `spec/lib/scripts/kamal_post_deploy_hook_spec.rb`, which already runs its existing example with the variable unset
- ::S4:: Write `spec/config/deploy_spec.rb` (new). It loads the configuration through `Kamal::Configuration.create_from`. Its examples assert that no destination raises, and that `production` keeps the `groupifico` service, the `groupifico_storage` volume and the four proxy hosts, names its web container `groupifico-web-production`, and carries the `groupifico-litestream` accessory. It sets `KAMAL_SERVER` and restores `KAMAL_DESTINATION`, which `create_from` overwrites
- ::S5:: Add `-d production` to every production command in `docs/BACKUP.md`, `docs/UPTIME.md`, `.agents/dependencies.md`, `docs/adr/2026-12-06_feedback-channel_0011.md`, `lib/tasks/groups.rake` and `lib/tasks/members.rake`, and point `docs/BACKUP.md` at `.kamal/secrets.production` (new)
- ::S6:: Owner step: announce a 15-minute window, and pause both uptime checks as `docs/UPTIME.md` describes
- ::S7:: Owner step, from this branch with a clean tree and its head pushed: `bin/kamal build deliver -d production`, which builds, pushes and pulls the image while production still runs
- ::S8:: Start a local poll that requests `/up` on all four hosts every two seconds and logs each change of status with a timestamp
- ::S9:: Owner step, from a checkout on `main`: `bin/kamal app stop`
- ::S10:: Owner step, from this branch: `bin/kamal deploy -d production --skip-push`, whose output should show the post-deploy hook running `app exec -d production`. If it fails, `bin/kamal app stop -d production` from this branch and then `bin/kamal app start` from `main` bring the old container back
- ::S11:: Read the server's containers: `groupifico-web-production-<sha>` is the only running app container, the old `groupifico-web-<sha>` has exited, and `groupifico-litestream` has been up since before S9. Then stop the poll and read the outage it logged
- ::S12:: Owner step: resume both uptime checks, and confirm in healthchecks.io that the backup heartbeat check is still green
- ::S13:: Owner step, from a checkout on `main`: `bin/kamal app remove_containers`. Then read the server's containers again, to see the old container gone and the other two still up
- ::S14:: Tick each of the issue's acceptance criteria as its proof lands

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-11_GHI-668_production-kamal-destination.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore 'lib/kamal/*' --ignore 'internal/server/*' docs/plans/2026-12-11_GHI-668_production-kamal-destination.md docs/BACKUP.md docs/UPTIME.md .agents/dependencies.md docs/adr/2026-12-06_feedback-channel_0011.md` exits 0, the two ignores covering the Kamal and kamal-proxy sources the plan cites
- ::V3:: `env KAMAL_SERVER=server.invalid bin/kamal config 2>&1 | grep -q 'You must specify a destination'` exits 0, having been seen to exit 1 on `main`'s configuration
- ::V4:: `env KAMAL_SERVER=server.invalid bin/kamal config -d production | grep -q 'litestream/litestream:0.5.19'` exits 0, having been seen to exit 1 with the `accessories` block deleted from `config/deploy.production.yml` (new)
- ::V5:: `bin/rspec spec/config/deploy_spec.rb` exits 0, having been seen to exit 1 with `require_destination: true` deleted, and again with `config/deploy.production.yml` (new) emptied
- ::V6:: `bin/rspec spec/lib/scripts/kamal_post_deploy_hook_spec.rb` exits 0, having been seen to exit 1 on the hook as it stands on `main`
- ::V7:: `git grep -nE 'bin/kamal [a-z]|kamal app exec' -- AGENTS.md docs/BACKUP.md docs/UPTIME.md .agents/dependencies.md docs/adr lib/tasks | grep -v -- '-d production'` exits 1, having been seen to exit 0 on `main`
- ::V8:: `for host in groupifico.com www.groupifico.com chorifico.com www.chorifico.com; do curl -fsS -o /dev/null "https://$host/up" || exit 1; done` exits 0 after S10, having been seen to exit 1 against `https://groupifico.com/up-missing`
- ::V9:: `bin/ci` passes, browser suite included

The owner judges AC2's heartbeat in healthchecks.io. Only S11 sees that the replica path did not move: the accessory container was never restarted, and its configuration file did not change. AC3 and AC4 rest on S11's read of the server and of the poll, and AC5 rests on S10's deploy output, so none of the three is a gate. S9 and S10 run against production, so no gate here rehearses them, and S10's rollback is planned but not tried. Nothing read here says whether kamal-proxy reissues the four certificates for the new service name. If it does, the reissue falls inside the window, and the poll will show it as TLS errors. The kamal-proxy refusal was read from its `main` branch without the matching rule. Stopping first is safe either way.

## Open questions

- ::Q1:: Do the plans under `docs/plans/` stay as written? They give destination-less commands, such as `bin/kamal deploy` in `docs/plans/2026-11-07_GHI-76_deploy-to-vps-with-kamal.md`. Recommendation: leave them, since a plan records what ran when it was written, and AC6's "repository doc" reads as the docs a reader follows today.

## Settled

None yet.
