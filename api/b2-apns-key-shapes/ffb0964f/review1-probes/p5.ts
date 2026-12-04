import { apnsKeyFrom as k6 } from "./apns-k6.ts";
import { apnsKeyFrom as head } from "/home/user/tadayo-apnskey/services/worker/src/apns.ts";
import { generateKeyPairSync } from "node:crypto";
const p = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = p.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const body = P8.split("\n").filter((l) => l && !l.startsWith("-----")).join("");
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const r = (f: typeof head, v: string) => { try { f({ ...good, APNS_KEY_P8: v }); return "accepted"; } catch (e: any) { return e.code; } };
for (const [k, v] of Object.entries({
  "body + '%'": `${body}%`,
  "body with '*' inside": `${body.slice(0, 40)}*${body.slice(40)}`,
  "body in base64url": body.replaceAll("+", "-").replaceAll("/", "_"),
  "body in smart quotes": `“${body}”`,
  "PEM with '*' inside the body": P8.replace(body.slice(0, 8), `${body.slice(0, 4)}*${body.slice(4, 8)}`),
  "PEM with a zero-width space inside": P8.replace(body.slice(0, 8), `${body.slice(0, 4)}​${body.slice(4, 8)}`),
  "the branch's 'not a key, nor base64'": "this is not a key, nor base64",
})) console.log(k.padEnd(40), "head:", r(head, v).padEnd(14), "K6:", r(k6, v));
