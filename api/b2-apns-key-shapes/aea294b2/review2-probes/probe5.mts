import { generateKeyPairSync } from "node:crypto";
const mods: Record<string, any> = { main: await import(process.argv[2]), b8f00161: await import(process.argv[3]), ffb0964f: await import(process.argv[4]) };
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const pair = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = pair.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const body = P8.split("\n").filter((l) => l !== "" && !l.startsWith("-----")).join("");
const BOM = String.fromCharCode(0xfeff), NBSP = String.fromCharCode(0xa0), ZW = String.fromCharCode(0x200b);
const shapes: Record<string, string> = {
  "BOM first (the test's)": BOM + P8,
  "BOM + body alone": BOM + body,
  "NBSP in marker (the test's)": P8.replace("BEGIN PRIVATE", "BEGIN" + NBSP + "PRIVATE"),
  "ZWSP in body (the test's)": P8.replace(body.slice(0, 8), body.slice(0, 4) + ZW + body.slice(4, 8)),
  "P8 then % (N1's answer)": P8.trimEnd() + "%",
};
const r = (m: any, v: string) => { try { m.apnsKeyFrom({ ...good, APNS_KEY_P8: v }); return "read"; } catch (e: any) { return e.code; } };
for (const [n, v] of Object.entries(shapes)) console.log(n.padEnd(30), Object.entries(mods).map(([k, m]) => `${k}: ${r(m, v)}`).join("  "));
