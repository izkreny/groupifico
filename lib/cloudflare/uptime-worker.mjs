const TARGETS = [
  { url: "https://groupifico.com/up", pingSecret: "GROUPIFICO_PING_URL" },
  { url: "https://chorifico.com/up", pingSecret: "CHORIFICO_PING_URL" },
];

const TIMEOUT_MS = 10_000;

async function check({ url, pingSecret }, env) {
  // WHY: a redirect is not the app answering, so it must not count as up.
  const response = await fetch(url, { redirect: "manual", signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (response.status === 200) await fetch(env[pingSecret], { signal: AbortSignal.timeout(TIMEOUT_MS) });
}

export default {
  async scheduled(_controller, env, ctx) {
    // WHY: allSettled keeps one hanging or failing domain from suppressing the other's ping.
    ctx.waitUntil(Promise.allSettled(TARGETS.map((target) => check(target, env))));
  },
};
