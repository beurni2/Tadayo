import { apnsKeyFrom } from "/home/user/tadayo-apnskey/services/worker/src/apns.ts";
import { apnsKeyFrom as mainFrom } from "./apns-main.ts";
import { generateKeyPairSync } from "node:crypto";
import { execFileSync } from "node:child_process";
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const rsa1 = generateKeyPairSync("rsa", { modulusLength: 1024 }).privateKey.export({ type: "pkcs1", format: "pem" }) as string;
const ed = generateKeyPairSync("ed25519").privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const ecparam = execFileSync("openssl", ["ecparam", "-name", "prime256v1", "-genkey"]).toString();
const p = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = p.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const p384sec1 = generateKeyPairSync("ec", { namedCurve: "secp384r1" }).privateKey.export({ type: "sec1", format: "pem" }) as string;
const k256 = generateKeyPairSync("ec", { namedCurve: "secp256k1" }).privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const r = (f: typeof apnsKeyFrom, v: string) => { try { f({ ...good, APNS_KEY_P8: v }); return "accepted"; } catch (e: any) { return e.code; } };
for (const [k, v] of Object.entries({ "rsa pkcs1": rsa1, ed25519: ed, "openssl ecparam -genkey (EC PARAMETERS then EC PRIVATE KEY)": ecparam, "p384 sec1": p384sec1, "secp256k1": k256, "only whitespace": " \n\t ", "quotes only": '""', "BOM only": "﻿" }))
  console.log(k, "main:", r(mainFrom, v), "head:", r(apnsKeyFrom, v));
