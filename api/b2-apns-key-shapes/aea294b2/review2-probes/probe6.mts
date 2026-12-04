import { generateKeyPairSync } from "node:crypto";
const p1 = await import(process.argv[2]);
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const P8 = generateKeyPairSync("ec", { namedCurve: "prime256v1" }).privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const body = P8.split("\n").filter((l) => l !== "" && !l.startsWith("-----")).join("");
const BOM = String.fromCharCode(0xfeff);
const r = (v: string) => { try { p1.apnsKeyFrom({ ...good, APNS_KEY_P8: v }); return "read"; } catch (e: any) { return e.code; } };
console.log("P1 (BOM kept): BOM+P8 ->", r(BOM + P8), "; BOM+body ->", r(BOM + body));
