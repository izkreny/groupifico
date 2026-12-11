# Uptime alert

A Cloudflare Worker named `groupifico-uptime` checks `https://groupifico.com/up` and `https://chorifico.com/up` every minute from outside the server. Each domain that answers `200` gets a ping to its own healthchecks.io check, and when the pings stop, healthchecks.io emails the owner. The check runs on Cloudflare rather than on the server, so it keeps working when the server is down.

## What alerts, and when

- **A domain stops answering.** Its check misses its pings, and after the 1-minute period and the 5-minute grace, about 6 minutes after the first failed check, healthchecks.io emails the owner naming that check. A redirect, an error status and no answer within 10 seconds all count as down.
- **The Worker stops running.** Both checks miss their pings and both emails go out, so a broken check cannot pass for a healthy app.
- **The domain is back.** healthchecks.io emails again once the pings resume.

The two checks live in the same healthchecks.io account as the backup heartbeat from `docs/BACKUP.md`, named `groupifico.com/up` and `chorifico.com/up`. Their period, grace and email integration are set in healthchecks.io's dashboard, not in this repository.

## The Worker

`lib/cloudflare/uptime-worker.mjs` is the Worker's whole source, and `node --test lib/cloudflare/` tests it, which `bin/ci` runs. It runs on a Cron Trigger of `* * * * *`, has no `fetch` handler, and its `workers.dev` route is off, so it serves nothing.

Each check's ping URL is a Worker secret, `GROUPIFICO_PING_URL` and `CHORIFICO_PING_URL`, set in Cloudflare and never committed: anyone holding a ping URL can keep its check green.

**To change the Worker**, edit the file, then deploy it again: open the Worker in the Cloudflare dashboard, choose **Edit code**, replace the code with the file's content, and deploy. The secrets and the Cron Trigger stay as they are. Adding a domain also needs a new healthchecks.io check and a new secret.

## Silencing it during planned work

A plain pause does not hold here: healthchecks.io ends a pause on the next ping, and the Worker pings every minute the app answers. Before taking the app down on purpose, open each check's filtering rules in healthchecks.io's dashboard, set "Pinging a Paused Check" to "Ignore the ping, stay in the paused state", and pause both checks. They then ignore every ping and send no alert until you resume each one by hand once the work is done. A normal `bin/kamal deploy -d production` needs no pause, since Kamal switches to the new container without `/up` going down.
