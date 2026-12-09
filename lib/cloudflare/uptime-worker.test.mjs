import { test, afterEach } from "node:test";
import assert from "node:assert/strict";
import worker from "./uptime-worker.mjs";

const env = { GROUPIFICO_PING_URL: "https://ping.test/groupifico", CHORIFICO_PING_URL: "https://ping.test/chorifico" };
const realFetch = globalThis.fetch;
const realTimeout = AbortSignal.timeout;

afterEach(() => {
  globalThis.fetch = realFetch;
  AbortSignal.timeout = realTimeout;
});

async function run(answers) {
  const pinged = [];
  globalThis.fetch = async (url, options = {}) => {
    if (url.startsWith("https://ping.test/")) {
      pinged.push(url);
      return new Response("OK");
    }
    const answer = answers[url];
    if (answer instanceof Error) throw answer;
    if (answer === "slow") {
      if (options.signal?.aborted) throw options.signal.reason;
      return new Response(null, { status: 200 });
    }
    // WHY: fetch follows a redirect to its 200 target unless asked not to, so the stub must too, or the redirect test cannot see the option.
    if (answer >= 300 && answer < 400 && options.redirect !== "manual") return new Response(null, { status: 200 });
    return new Response(null, { status: answer });
  };
  let work;
  await worker.scheduled({}, env, { waitUntil: (promise) => (work = promise) });
  await work;
  return pinged.sort();
}

test("GHI-428 AC1: both domains up pings both checks", async () => {
  const pinged = await run({ "https://groupifico.com/up": 200, "https://chorifico.com/up": 200 });
  assert.deepEqual(pinged, [env.CHORIFICO_PING_URL, env.GROUPIFICO_PING_URL]);
});

test("GHI-428 AC1: a 500 from one domain pings only the other", async () => {
  const pinged = await run({ "https://groupifico.com/up": 500, "https://chorifico.com/up": 200 });
  assert.deepEqual(pinged, [env.CHORIFICO_PING_URL]);
});

test("GHI-428 AC1: a failed request for one domain pings only the other", async () => {
  const pinged = await run({ "https://groupifico.com/up": new Error("timed out"), "https://chorifico.com/up": 200 });
  assert.deepEqual(pinged, [env.CHORIFICO_PING_URL]);
});

test("GHI-428 AC1: no answer within 10 seconds is not up", async () => {
  const timeouts = [];
  // WHY: a signal that has already timed out stands in for ten real seconds of waiting.
  AbortSignal.timeout = (ms) => {
    timeouts.push(ms);
    return AbortSignal.abort(new DOMException("The operation timed out.", "TimeoutError"));
  };
  const pinged = await run({ "https://groupifico.com/up": "slow", "https://chorifico.com/up": 200 });
  assert.deepEqual(pinged, [env.CHORIFICO_PING_URL]);
  assert.deepEqual(timeouts, [10_000, 10_000, 10_000]);
});

test("GHI-428 AC1: a redirect is not up", async () => {
  const pinged = await run({ "https://groupifico.com/up": 301, "https://chorifico.com/up": 200 });
  assert.deepEqual(pinged, [env.CHORIFICO_PING_URL]);
});
