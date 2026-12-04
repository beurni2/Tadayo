import { generateKeyPairSync } from "node:crypto";
const head = await import(process.argv[2]);
const k6 = await import(process.argv[3]);
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const pair = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = pair.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const bodyOf = (pem: string) => pem.split("\n").filter((l) => l !== "" && !l.startsWith("-----")).join("");
const body = bodyOf(P8);
const notKey = Buffer.from("not a key, though base64 all the same.").toString("base64");
const p384 = generateKeyPairSync("ec", { namedCurve: "secp384r1" }).privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const cases: Record<string, string> = {
  "PEM not a key": "-----BEGIN PRIVATE KEY-----\nnot a key\n-----END PRIVATE KEY-----",
  "not key nor base64": "this is not a key, nor base64",
  notKey,
  "PEM(notKey)": `-----BEGIN PRIVATE KEY-----\n${notKey}\n-----END PRIVATE KEY-----`,
  "body.slice(1)": body.slice(1),
  "star": `${body.slice(0, 8)}*${body.slice(8)}`,
  "four dropped": `${body.slice(0, -8)}${body.slice(-4)}`,
  "mismatched END": P8.replace("-----END PRIVATE KEY-----", "-----END EC PRIVATE KEY-----"),
  "p384 body": bodyOf(p384),
};
const r = (m: any, v: string) => { try { m.apnsKeyFrom({ ...good, APNS_KEY_P8: v }); return "ACCEPT"; } catch (e: any) { return e.code; } };
console.log("notKey length", notKey.length, notKey.length % 4, "body length", body.length);
for (const [n, v] of Object.entries(cases)) console.log(n.padEnd(22), "head:", r(head, v).padEnd(14), "no-base64-check:", r(k6, v));
// shapes changed?
const zw = P8.replace(body.slice(0, 8), `${body.slice(0, 4)}​${body.slice(4, 8)}`);
const nb = P8.replace("BEGIN PRIVATE", "BEGIN PRIVATE");
console.log("zw changed", zw !== P8, zw.includes("​"), "nbsp changed", nb !== P8, nb.includes(" "));
// BOM handling specifically
console.log("BOM + body alone (head):", r(head, "﻿" + body), "; BOM + P8 (head):", r(head, "﻿" + P8));
