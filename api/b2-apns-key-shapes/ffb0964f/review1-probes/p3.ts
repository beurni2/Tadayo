import { apnsKeyFrom } from "/home/user/tadayo-apnskey/services/worker/src/apns.ts";
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const N = 1 << 20;
const B = "-----BEGIN PRIVATE KEY-----";
const inputs: Record<string, string> = {
  "BEGIN repeated, no END": B.repeat(Math.floor(N / B.length)),
  "BEGIN EC repeated + A's": ("-----BEGIN EC PRIVATE KEY-----" + "A".repeat(50)).repeat(N / 80),
  "BEGIN then A*N no END": B + "A".repeat(N),
  "BEGIN then A*N with dash end": B + "A".repeat(N) + "-",
  "BEGIN + A*N + END mismatched": B + "A".repeat(N) + "-----END EC PRIVATE KEY-----",
  "quote + N chars no close": '"' + "A".repeat(N),
  "quote + N + other quote": '"' + "A".repeat(N) + "'",
  "A * (4N+1)": "A".repeat(4 * (N / 4) + 1),
  "A * 4N + '='": "A".repeat(N) + "=",
  "A * 4N + 'A='": "A".repeat(N) + "A=",
  "spaces": " ".repeat(N) + "x" + " ".repeat(N),
  "\\n repeated": "\\n".repeat(N / 2),
  "\\r repeated": "\\r".repeat(N / 2),
  "alternating space": "A ".repeat(N / 2) + "!",
  "dashes": "-".repeat(N),
  "-----END repeated": "-----END PRIVATE KEY-----".repeat(N / 25),
  "BEGIN + dashes": B + "-".repeat(N),
  "BEGIN + spaces": B + " \n".repeat(N / 2),
};
for (const [k, v] of Object.entries(inputs)) {
  const t = performance.now();
  let code = "accepted";
  try { apnsKeyFrom({ ...good, APNS_KEY_P8: v }); } catch (e: any) { code = e.code; }
  console.log(`${(performance.now() - t).toFixed(1).padStart(8)} ms  ${code}  ${k} (${v.length} chars)`);
}
