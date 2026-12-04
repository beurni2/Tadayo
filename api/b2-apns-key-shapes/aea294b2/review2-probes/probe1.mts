import { generateKeyPairSync, createPrivateKey, createPublicKey, generateKeyPairSync as g } from "node:crypto";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
const mod = await import(process.argv[2]);
const { apnsKeyFrom } = mod;
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
const pair = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = pair.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const SEC1 = pair.privateKey.export({ type: "sec1", format: "pem" }) as string;
const bodyOf = (pem: string) => pem.split("\n").filter((l) => l !== "" && !l.startsWith("-----")).join("");
const body = bodyOf(P8);
const try_ = (name: string, v: string) => {
  try {
    const k = apnsKeyFrom({ ...good, APNS_KEY_P8: v });
    console.log("ACCEPT", name, k.key.asymmetricKeyType, k.key.asymmetricKeyDetails?.namedCurve, k.key.type);
  } catch (e: any) {
    console.log("refuse", name, e.code, JSON.stringify(e.message), e.cause === undefined ? "" : "CAUSE!");
  }
};
// public key / cert
const SPKI = pair.publicKey.export({ type: "spki", format: "pem" }) as string;
try_("spki pem", SPKI);
try_("spki body", bodyOf(SPKI));
try_("spki in PRIVATE KEY markers", `-----BEGIN PRIVATE KEY-----\n${bodyOf(SPKI)}\n-----END PRIVATE KEY-----`);
try_("spki in EC PRIVATE KEY markers", `-----BEGIN EC PRIVATE KEY-----\n${bodyOf(SPKI)}\n-----END EC PRIVATE KEY-----`);
// encrypted pkcs8
const enc = pair.privateKey.export({ type: "pkcs8", format: "pem", cipher: "aes-256-cbc", passphrase: "pw" }) as string;
console.log(enc.split("\n")[0]);
try_("encrypted pkcs8 pem", enc);
try_("encrypted pkcs8 body", bodyOf(enc));
try_("encrypted pkcs8 body in PRIVATE KEY markers", `-----BEGIN PRIVATE KEY-----\n${bodyOf(enc)}\n-----END PRIVATE KEY-----`);
try_("encrypted pkcs8, marker ENCRYPTED split", enc.replaceAll("ENCRYPTED PRIVATE KEY", "ENCRYPTED  PRIVATE KEY"));
try_("encrypted pkcs8, ENCRYPTED removed", enc.replaceAll("ENCRYPTED ", ""));
// legacy encrypted sec1
const encSec1 = pair.privateKey.export({ type: "sec1", format: "pem", cipher: "aes-128-cbc", passphrase: "pw" }) as string;
console.log(JSON.stringify(encSec1.split("\n").slice(0, 4)));
try_("legacy encrypted sec1", encSec1);
try_("legacy encrypted sec1 body only", encSec1.split("\n").filter((l) => l !== "" && !l.startsWith("-----") && !l.includes(":")).join(""));
try_("legacy encrypted sec1 headers stripped, markers kept", encSec1.split("\n").filter((l) => !l.includes(":")).join("\n"));
// rsa pkcs1
const rsa = generateKeyPairSync("rsa", { modulusLength: 1024 });
const pkcs1 = rsa.privateKey.export({ type: "pkcs1", format: "pem" }) as string;
try_("pkcs1 rsa", pkcs1);
try_("pkcs1 rsa body", bodyOf(pkcs1));
try_("pkcs1 rsa in PRIVATE KEY markers", `-----BEGIN PRIVATE KEY-----\n${bodyOf(pkcs1)}\n-----END PRIVATE KEY-----`);
try_("pkcs8 rsa", rsa.privateKey.export({ type: "pkcs8", format: "pem" }) as string);
// cert
const dir = mkdtempSync(join(tmpdir(), "r2-"));
writeFileSync(join(dir, "k.pem"), P8);
execFileSync("openssl", ["req", "-new", "-x509", "-key", join(dir, "k.pem"), "-subj", "/CN=x", "-days", "1", "-out", join(dir, "c.pem")]);
const cert = readFileSync(join(dir, "c.pem"), "utf8");
try_("cert", cert);
try_("cert body", bodyOf(cert));
try_("cert in PRIVATE KEY markers", `-----BEGIN PRIVATE KEY-----\n${bodyOf(cert)}\n-----END PRIVATE KEY-----`);
try_("cert then key", cert + P8);
// ed25519, x25519, p384 sec1, secp256k1
for (const t of ["ed25519", "x25519", "ed448"] as const) {
  const k = generateKeyPairSync(t as any).privateKey.export({ type: "pkcs8", format: "pem" }) as string;
  try_(t, k);
}
const k1 = generateKeyPairSync("ec", { namedCurve: "secp256k1" }).privateKey;
try_("secp256k1 pkcs8", k1.export({ type: "pkcs8", format: "pem" }) as string);
try_("secp256k1 sec1", k1.export({ type: "sec1", format: "pem" }) as string);
const p384 = generateKeyPairSync("ec", { namedCurve: "secp384r1" }).privateKey;
try_("p384 sec1", p384.export({ type: "sec1", format: "pem" }) as string);
// markers mismatched / mangled
try_("mismatched BEGIN EC / END", SEC1.replace("END EC PRIVATE", "END PRIVATE"));
try_("pkcs8 body in EC markers", `-----BEGIN EC PRIVATE KEY-----\n${body}\n-----END EC PRIVATE KEY-----`);
try_("sec1 body in PRIVATE markers", `-----BEGIN PRIVATE KEY-----\n${bodyOf(SEC1)}\n-----END PRIVATE KEY-----`);
try_("sec1 body alone", bodyOf(SEC1));
try_("marker split PRIV ATE", P8.replace("BEGIN PRIVATE", "BEGIN PRIV ATE"));
try_("marker split B EGIN", P8.replace("BEGIN", "B E G I N"));
try_("marker 4 dashes", P8.replace("-----BEGIN", "----BEGIN"));
try_("marker 6 dashes", P8.replace("-----BEGIN", "------BEGIN"));
try_("marker lowercase", P8.replace("BEGIN PRIVATE KEY", "begin private key"));
try_("garbage before", "hello" + P8);
try_("garbage after", P8 + "%");
try_("only opening quote", '"' + P8);
try_("mismatched quotes", '"' + P8 + "'");
try_("trailing base64 after body alone", body + "AAAA");
try_("trailing DER after body alone (two bodies)", Buffer.concat([Buffer.from(body, "base64"), Buffer.from(body, "base64")]).toString("base64"));
try_("two bodies in markers", `-----BEGIN PRIVATE KEY-----\n${Buffer.concat([Buffer.from(body, "base64"), Buffer.from("garbage")]).toString("base64")}\n-----END PRIVATE KEY-----`);
try_("base64url body", body.replaceAll("+", "-").replaceAll("/", "_"));
try_("body without padding", body.replace(/=+$/, ""));
try_("body with \\t", body.slice(0, 10) + "\\t" + body.slice(10));
try_("body with literal \\n mid", body.slice(0, 10) + "\\n" + body.slice(10));
try_("body with literal \\r\\n mid", body.slice(0, 10) + "\\r\\n" + body.slice(10));
try_("U+2028 in body", body.slice(0, 10) + " " + body.slice(10));
try_("U+180E in body", body.slice(0, 10) + "᠎" + body.slice(10));
try_("U+2060 in body", body.slice(0, 10) + "⁠" + body.slice(10));
try_("U+200d in body", body.slice(0, 10) + "‍" + body.slice(10));
try_("U+200e in body", body.slice(0, 10) + "‎" + body.slice(10));
console.log("body padding:", body.slice(-4), "len", body.length);
