> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rehearse the lost-server restore (#427)

## Approach

A Kamal destination, `config/deploy.rehearsal.yml` (new), deploys a second copy of the app to the production server as the service `groupifico-rehearsal` at `backup-test.groupifico.com`, next to production. Kamal deep-merges it over `config/deploy.yml` with `Hash#deep_merge!`, which merges hashes and replaces arrays, so the destination's `volumes`, `proxy.hosts` and accessory `env.secret` lists replace production's outright. With a destination Kamal reads its secrets from `.kamal/secrets-common` and `.kamal/secrets.rehearsal` (new) only, never `.kamal/secrets`, so production's R2 keys and heartbeat URL are not even loaded.

Each production value the rehearsal must not share is overridden by construction:

- **The service**, because an accessory's container is named `{service}-{accessory}` and `kamal prune` filters images by the `service` label: with the base service, the rehearsal's Litestream would be production's `groupifico-litestream`.
- **The image**, `izkreny/groupifico-rehearsal`, because Kamal stamps each build with a `service` label and refuses an image whose label differs, so a rehearsal build pushed under production's repository and tag would break a production rollback to that commit.
- **The volume**, `groupifico_rehearsal_storage`, in both the app's and the accessory's `volumes`.
- **The replica**, a separate R2 bucket with a token scoped to it, read from new `litestream_rehearsal.*` credentials. `config/litestream.yml` keeps its hard-coded `path: production`, which is harmless in a bucket of its own.
- **The heartbeat and the host**: no ping URL in the rehearsal's secrets, per Q2, and `backup-test.groupifico.com` alone in its proxy hosts.

Two files production reads change too. `.kamal/hooks/post-deploy` runs `bin/kamal app exec` with no destination, so a rehearsal deploy would rekey members in production's container; it passes `-d "$KAMAL_DESTINATION"` when one is set. `config/environments/production.rb`'s `config.hosts` gains `backup-test.groupifico.com`, or Rails answers every rehearsal request but `/up` with a blocked-host error.

`spec/config/deploy_rehearsal_spec.rb` (new) loads the merged rehearsal configuration through `Kamal::Configuration.create_from` and asserts each override above, so a later edit to `config/deploy.yml` that adds a shared value fails `bin/ci` rather than the next rehearsal.

**The data comes from the developer machine, which plays the lost server**, per Q3: `db/seeds.rb` refuses every environment but development and test, and FactoryBot is not in production's bundle, so the rehearsal cannot seed itself as N4 on the issue assumed. A seeded development database is copied aside and replicated to the rehearsal bucket by Litestream 0.5.19 in local Docker, then the rehearsal restores it through the documented path.

**Every command that changes the server is an owner step.** The agent hands each over complete, `-d rehearsal` included, because the same command without it acts on production, and `bin/kamal setup` without it would deploy this branch there. The agent reads containers and logs through its own read-only access. The teardown never uses `bin/kamal remove` or `bin/kamal accessory remove`: the first also invokes `proxy remove` and `registry remove`, and the second runs `docker image rm --force` on `litestream/litestream:0.5.19`, the image production's accessory runs.

## Steps

- ::S1:: Owner step: an R2 bucket for the rehearsal and an R2 API token that reaches it alone, the four `litestream_rehearsal.*` values (`r2_account_id`, `bucket`, `access_key_id`, `secret_access_key`) added through `bin/rails credentials:edit`, and a DNS record for `backup-test.groupifico.com` set up as production's records are
- ::S2:: Write `config/deploy.rehearsal.yml` (new) with the overrides in the approach, and `.kamal/secrets.rehearsal` (new) with `KAMAL_REGISTRY_PASSWORD`, `RAILS_MASTER_KEY` and the four rehearsal `LITESTREAM_*` values, each fetched from credentials as `.kamal/secrets` does
- ::S3:: Write `spec/config/deploy_rehearsal_spec.rb` (new): the service, the image, both volumes, the proxy host, the accessory's container name and its secret list, each asserted against the merged rehearsal configuration
- ::S4:: Make `.kamal/hooks/post-deploy` pass `-d "$KAMAL_DESTINATION"` to `bin/kamal app exec` when the variable is set, and nothing when it is not
- ::S5:: Add `backup-test.groupifico.com` to `config.hosts` in `config/environments/production.rb`
- ::S6:: Play the old server: copy a freshly seeded development database aside with `sqlite3 .backup`, record its counts of groups, members and events, and replicate it to the rehearsal bucket with Litestream 0.5.19 in local Docker until its first snapshot lands, which also shows whether Litestream starts without a heartbeat URL
- ::S7:: Record production's state for AC2: its app and `groupifico-litestream` containers and their start times, and `https://groupifico.com/up`
- ::S8:: Owner step: run "Restoring after the server is lost" in `docs/BACKUP.md` from step 2 against the rehearsal, each command as the agent hands it over, while the agent reads each step's output and notes every step that fails, is missing or says something wrong
- ::S9:: Prove AC3: owner step, a `bin/kamal app exec -d rehearsal` runner the agent hands over that prints the restored database's counts, compared with S6's, and a sign-in link for `backup-test.groupifico.com`, which the owner opens to see the seeded groups, members and events
- ::S10:: Prove AC4: owner steps remove the rehearsal's app container and its volume, recreate the volume, and boot the app before the accessory; after a few minutes of replication the agent restores the rehearsal bucket locally twice, latest and with `-timestamp` from before the slip, and records what each holds
- ::S11:: Update `docs/BACKUP.md`: every correction S8 found, what S10 showed happens when the order slips and how to recover, and a section on running the rehearsal again, its teardown included
- ::S12:: Prove AC2 by reading production's state again and comparing it with S7's
- ::S13:: Prove AC7: owner steps run `bin/kamal app remove -d rehearsal`, then `bin/kamal accessory stop`, `remove_container` and `remove_service_directory` for `litestream` with `-d rehearsal`, then remove the rehearsal volume; the rehearsal bucket is emptied, and the agent reads all of it back as gone, with production still serving
- ::S14:: If S10 shows the backup does not survive the slipped order, open the follow-up issue that makes the order safe, per N5 on the issue
- ::S15:: Tick each of the issue's acceptance criteria as its proof lands

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-427_rehearse-lost-server-restore.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-427_rehearse-lost-server-restore.md docs/BACKUP.md` exits 0
- ::V3:: `bin/rspec spec/config/deploy_rehearsal_spec.rb` exits 0, having been seen to exit 1 with the `service` override deleted from `config/deploy.rehearsal.yml` (new), and again with the accessory's `volumes` override deleted
- ::V4:: `git grep -nE '[0-9a-f]{32}' -- config/deploy.rehearsal.yml .kamal docs/BACKUP.md` exits 1, having been seen to exit 0 with an R2 account id planted in `.kamal/secrets.rehearsal` (new)
- ::V5:: `bin/ci` passes, browser suite included

S8 waits on V3 green, which is the check N3 on the issue asks for before the first boot. AC2 to AC4 and AC7 are proven by the rehearsal's own output, which the owner judges, since S8 to S13 run on the server and R2 where no gate reaches. No gate sees the post-deploy hook's destination; its proof is S8's deploy output, where the rekey has to run in the rehearsal's container and not in production's. V3 sees the configuration Kamal would deploy, not what Docker ends up running, which S7 and S12 read.

## Open questions

- ::Q1:: S1 is written as the owner's. The bucket and the DNS record could instead be created through the Cloudflare API, as #428 deployed its Worker, leaving only the scoped token and the credentials to the owner. Recommendation: keep S1 the owner's, since R2 tokens and credentials are the owner's anyway and one sitting covers all of it.
- ::Q2:: AC1 on the issue says the rehearsal has its own heartbeat; this plan gives it none, since a heartbeat only feeds an alert nobody wants for a rehearsal that is torn down within the hour. Recommendation: no heartbeat, and AC1 amended to say none, so no ping of production's check is possible.
- ::Q3:: N4 on the issue has the rehearsal seed itself and replicate the seed; this plan seeds on the developer machine and replicates from there, because the production image cannot seed. Recommendation: the developer machine as the old server, and N4 amended to say so.

## Settled

None yet.
