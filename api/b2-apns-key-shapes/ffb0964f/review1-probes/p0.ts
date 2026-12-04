import { apnsKeyFrom } from "/home/user/tadayo-apnskey/services/worker/src/apns.ts";
import { generateKeyPairSync } from "node:crypto";
const p = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const pem = p.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
console.log(apnsKeyFrom({ APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456", APNS_KEY_P8: pem }).key.asymmetricKeyType);
