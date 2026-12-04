import { generateKeyPairSync, createPrivateKey } from "node:crypto";
const p = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const der = p.privateKey.export({ type: "pkcs8", format: "der" }) as Buffer;
const body = der.toString("base64");
const tries: Record<string, string> = {
  "body+%": `${body}%`,
  "body with * at 40": `${body.slice(0, 40)}*${body.slice(40)}`,
  "base64url": body.replaceAll("+", "-").replaceAll("/", "_"),
  "smart quotes": `“${body}”`,
  "body with ZWSP": `${body.slice(0, 40)}​${body.slice(40)}`,
  "body.": `${body}.`,
  "-----BEGIN PUBLIC KEY-----body (dashes and letters)": `-----BEGINPUBLICKEY-----${body}`,
};
for (const [k, v] of Object.entries(tries)) {
  const b = Buffer.from(v, "base64");
  let ok = "refused";
  try { const key = createPrivateKey({ key: b, format: "der", type: "pkcs8" }); ok = `accepted ${key.asymmetricKeyDetails?.namedCurve}`; } catch {}
  console.log(k, b.equals(der) ? "decodes to the DER exactly" : `decodes to ${b.length} bytes (der ${der.length})`, ok);
}
