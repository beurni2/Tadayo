const { apnsKeyFrom } = await import(process.argv[2]);
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const N = Number(process.argv[3] ?? 131072);
const shapes: Record<string, string> = {
  "A*N": "A".repeat(N),
  "A*N+1": "A".repeat(N + 1),
  "A*(N-1)+=": "A".repeat(N - 2) + "=",
  "dashes": "-".repeat(N),
  "BEGIN repeated": "-----BEGIN PRIVATE KEY-----".repeat(Math.floor(N / 27)),
  "BEGIN + A no END": "-----BEGIN PRIVATE KEY-----" + "A".repeat(N),
  "BEGIN+A+-----END repeated": ("-----BEGIN PRIVATE KEY-----" + "A".repeat(50) + "-----END").repeat(Math.floor(N / 85)),
  "BEGINPRIVATEKEY-----A----- repeated": ("-----BEGINPRIVATEKEY-----AAAA-----END").repeat(Math.floor(N / 37)),
  "quote + A no close": '"' + "A".repeat(N),
  "quote + spaces": '"' + " ".repeat(N),
  "spaces": " ​".repeat(N / 2),
  "\\n repeated": "\\n".repeat(N / 2),
  "\\r\\n repeated": "\\r\\n".repeat(N / 4),
  "A= alternating": "AA==".repeat(N / 4),
  "AAA= tail many": "AAAA".repeat(N / 4 - 1) + "AAA=" + "A",
};
for (const [name, v] of Object.entries(shapes)) {
  const t = process.hrtime.bigint();
  let code = "accepted";
  try { apnsKeyFrom({ ...good, APNS_KEY_P8: v }); } catch (e: any) { code = e.code ?? e.constructor.name + ":" + e.message.slice(0, 40); }
  const ms = Number(process.hrtime.bigint() - t) / 1e6;
  console.log(name.padEnd(40), String(v.length).padStart(9), code.padEnd(16), ms.toFixed(1), "ms");
}
