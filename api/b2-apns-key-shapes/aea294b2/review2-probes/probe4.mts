import { generateKeyPairSync } from "node:crypto";
import { readFileSync } from "node:fs";
const head = await import(process.argv[2]);
const main = await import(process.argv[3]);
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const a = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const b = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = a.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const P8b = b.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const rsa1 = generateKeyPairSync("rsa", { modulusLength: 1024 }).privateKey.export({ type: "pkcs1", format: "pem" }) as string;
const r = (m: any, v: string) => { try { const k = m.apnsKeyFrom({ ...good, APNS_KEY_P8: v }); return k.key.equals(a.privateKey) ? "ACCEPT(a)" : k.key.equals(b.privateKey) ? "ACCEPT(b)" : "ACCEPT(?)"; } catch (e: any) { return e.code; } };
const cases: Record<string, string> = {
  "P8 + %": P8 + "%",
  "P8 no final newline + %": P8.trimEnd() + "%",
  "text before": "hello\n" + P8,
  "text before same line": "hello" + P8,
  "two keys": P8 + P8b,
  "PKCS#1 RSA": rsa1,
  "DSA traditional": readFileSync(process.argv[4], "utf8"),
  "BOM + P8": "﻿" + P8,
};
for (const [n, v] of Object.entries(cases)) console.log(n.padEnd(26), "main:", r(main, v).padEnd(14), "head:", r(head, v));
