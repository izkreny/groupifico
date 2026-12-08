> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: alert when the web app goes down (#428)

## Approach

A Cloudflare Worker named `groupifico-uptime` runs on a Cron Trigger every minute, `* * * * *`, and requests `https://groupifico.com/up` and `https://chorifico.com/up`. For each domain that answers `200`, it pings that domain's own healthchecks.io check; the owner created both checks as Simple checks with a 1-minute period and a 5-minute grace, the values #396's backup check uses, with the owner's email integration. When a domain stops answering, or the Worker stops running, the pings stop and healthchecks.io emails the owner about 6 minutes later, naming the check, and emails again when the pings resume.

The Worker's source is `cloudflare/uptime-worker.mjs` (new), a module with only a `scheduled` handler. Each domain is checked on its own promise with a 10-second timeout and `redirect: "manual"`, so a hanging or redirecting domain cannot suppress the other's ping, and a redirect never counts as up. Both checks run under `ctx.waitUntil(Promise.allSettled(...))`, so a rejected fetch is a missing ping rather than a crashed run. The two ping URLs are Worker secrets, `GROUPIFICO_PING_URL` and `CHORIFICO_PING_URL`, set in Cloudflare and never committed, since this repository is public.

The Worker is deployed through the Cloudflare API: `PUT /accounts/{account_id}/workers/scripts/groupifico-uptime` uploads the module, `PUT …/secrets` sets each secret, `PUT …/schedules` sets the Cron Trigger, and `POST …/subdomain` turns the `workers.dev` route off, since the Worker has no `fetch` handler and serves nothing. No Wrangler and no Wrangler config file: the source file is the whole Worker, and the Cloudflare dashboard's editor can redeploy it by pasting the file, which `docs/UPTIME.md` (new) says.

`cloudflare/uptime-worker.test.mjs` (new) tests the handler with `node --test`, which needs nothing beyond the Node.js that `herb-lint` already requires. It stubs `globalThis.fetch` and calls `scheduled` with a context that collects the `waitUntil` promise. `config/ci.rb` gains a step that runs it, so the test keeps running after this branch.

## Weighed against it

Per N3 on the issue: UptimeRobot's free plan checks every 5 minutes and is reportedly for non-commercial use only, Cloudflare's Health Checks need a paid plan, and a scheduled GitHub Actions workflow runs at most every 5 minutes and often late. Wrangler was dropped because it is a new tool to install and pin, for a Worker of one file that the Cloudflare API deploys as it stands. One healthchecks.io ping key with a slug per check was dropped too: a project's ping key can ping every check in the project, the backup heartbeat included, where a check's own ping URL reaches that check alone.

## Steps

- ::S1:: Write `cloudflare/uptime-worker.mjs` (new): the two targets, each paired with its secret's name, and the `scheduled` handler described above
- ::S2:: Write `cloudflare/uptime-worker.test.mjs` (new), covering: both domains up pings both URLs; a `500` from one pings only the other; a rejected fetch for one pings only the other; a `301` pings nothing for that domain
- ::S3:: Add a `Tests: Uptime Worker` step running `node --test cloudflare/` to `config/ci.rb`, before the Rails tests
- ::S4:: Write `docs/UPTIME.md` (new): what is checked, by what, how often, where the alert goes, how to redeploy the Worker, and how to silence it during planned work
- ::S5:: Deploy the Worker through the Cloudflare API: upload `cloudflare/uptime-worker.mjs` (new) as `groupifico-uptime`, set both secrets, set the `* * * * *` schedule, turn the `workers.dev` route off
- ::S6:: Read the deployed state back through the API: the script's content matches the file, both secret names are listed, the schedule is `* * * * *`
- ::S7:: Owner step: confirm both healthchecks.io checks turned green within a few minutes of S5
- ::S8:: Prove AC1 and AC3: deploy a variant whose `chorifico.com` target asks for `/up-missing`, wait past the grace for the down email, then deploy the file again and wait for the up email
- ::S9:: Prove AC2: set the Worker's schedules to none, wait past the grace for both down emails, then set `* * * * *` again
- ::S10:: Tick each of the issue's acceptance criteria as its proof lands

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-08_GHI-428_alert-when-app-down.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-08_GHI-428_alert-when-app-down.md docs/UPTIME.md` exits 0
- ::V3:: `node --test cloudflare/` exits 0, having been seen to exit 1 with `status === 200` in the handler mutated to `status < 500`, and again with `Promise.allSettled` replaced by a loop that awaits each target in turn
- ::V4:: `git grep -nE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|[0-9a-f]{32}' -- cloudflare docs/UPTIME.md config/ci.rb` exits 1, having been seen to exit 0 with a ping URL's UUID planted in `cloudflare/uptime-worker.mjs` (new)
- ::V5:: `bin/ci` passes, browser suite included

AC1, AC2 and AC3 are proven by the owner, who judges whether the emails S8 and S9 cause reach their inbox and name the right check. AC4 is judged by the owner on the next `bin/kamal deploy`, since no deploy is part of this branch. S6's read-back is made through the Cloudflare API rather than a shell command, so it is a step and not a gate. No gate here sees healthchecks.io's side: the checks' period, grace and email integration are the owner's settings, read in its dashboard.

## Open questions

None.

## Settled

None yet.
