import { apnsKeyFrom } from "/home/user/tadayo-apnskey/services/worker/src/apns.ts";
import { createPublicKey, generateKeyPairSync, createPrivateKey } from "node:crypto";
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync, readFileSync } from "node:fs";
const p = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const q = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = p.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const Q8 = q.privateKey.export({ type: "pkcs8", format: "pem" }) as string;
const pub = p.publicKey.export({ type: "spki", format: "pem" }) as string;
const sec1 = p.privateKey.export({ type: "sec1", format: "pem" }) as string;
const sec1der = p.privateKey.export({ type: "sec1", format: "der" }) as Buffer;
const pk8der = p.privateKey.export({ type: "pkcs8", format: "der" }) as Buffer;
const bodyOf = (pem: string) => pem.split("\n").filter((l) => l !== "" && !l.startsWith("-----")).join("");
const body = bodyOf(P8);
const orig = p.publicKey.export({ type: "spki", format: "der" }) as Buffer;
const origQ = q.publicKey.export({ type: "spki", format: "der" }) as Buffer;
const enc = p.privateKey.export({ type: "pkcs8", format: "pem", cipher: "aes-256-cbc", passphrase: "pw" }) as string;
const encDer = p.privateKey.export({ type: "pkcs8", format: "der", cipher: "aes-256-cbc", passphrase: "pw" }) as Buffer;
const encSec1 = p.privateKey.export({ type: "sec1", format: "pem", cipher: "aes-256-cbc", passphrase: "pw" }) as string;
// Apple-shaped PKCS#8: ECPrivateKey with params inside (SEC1 DER as Node exports it, which carries [0] params and [1] pub).
function len(n: number) { return n < 128 ? Buffer.from([n]) : n < 256 ? Buffer.from([0x81, n]) : Buffer.from([0x82, n >> 8, n & 255]); }
function tlv(t: number, v: Buffer) { return Buffer.concat([Buffer.from([t]), len(v.length), v]); }
const algId = Buffer.from("301306072a8648ce3d020106082a8648ce3d030107", "hex");
const applePk8 = tlv(0x30, Buffer.concat([Buffer.from("020100", "hex"), algId, tlv(0x04, sec1der)]));
const appleB64 = applePk8.toString("base64");
const applePem = `-----BEGIN PRIVATE KEY-----\n${appleB64.match(/.{1,64}/g)!.join("\n")}\n-----END PRIVATE KEY-----`;
// Certificate
const dir = mkdtempSync("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/keyshape/review1/c");
writeFileSync(`${dir}/k.pem`, P8);
let cert = "";
try { execFileSync("openssl", ["req", "-new", "-x509", "-key", `${dir}/k.pem`, "-subj", "/CN=x", "-days", "1", "-out", `${dir}/c.pem`], { stdio: "ignore" }); cert = readFileSync(`${dir}/c.pem`, "utf8"); } catch (e) { cert = ""; }
const good = { APNS_KEY_ID: "KEY1234567", APPLE_TEAM_ID: "TEAM123456" };
function tryIt(name: string, v: string) {
  try {
    const { key } = apnsKeyFrom({ ...good, APNS_KEY_P8: v });
    const d = createPublicKey(key).export({ type: "spki", format: "der" }) as Buffer;
    console.log(`ACCEPT ${name}${d.equals(orig) ? " (P)" : d.equals(origQ) ? " (Q)" : " (other)"}`);
  } catch (e: any) {
    const leaked = e.message.includes(v) || (v.length > 20 && body.length > 0 && e.message.includes(body.slice(10, 30)));
    console.log(`refuse ${name}: ${e.code}${e.cause ? " cause!" : ""}${leaked ? " LEAK" : ""}`);
  }
}
const cases: Record<string, string> = {
  "apple-shaped pem": applePem,
  "apple-shaped pem lines lost": applePem.replaceAll("\n", ""),
  "apple-shaped body": appleB64,
  "public key pem": pub,
  "public key body": bodyOf(pub),
  "public key, lines lost": pub.replaceAll("\n", ""),
  "cert pem": cert,
  "cert body": cert ? bodyOf(cert) : "",
  "encrypted pkcs8 pem": enc,
  "encrypted pkcs8 body": bodyOf(enc),
  "encrypted pkcs8 der b64": encDer.toString("base64"),
  "encrypted sec1 (Proc-Type)": encSec1,
  "trailing junk text": `${P8}junk`,
  "leading junk text": `junk${P8}`,
  "junk same line before": `junk-----BEGIN PRIVATE KEY-----${body}-----END PRIVATE KEY-----`,
  "trailing %": `${P8.trimEnd()}%`,
  "trailing % then spaces": `${P8.trimEnd()}%   `,
  "two keys P then Q": `${P8}${Q8}`,
  "two keys Q then P": `${Q8}${P8}`,
  "two bodies concatenated": `${body}${bodyOf(Q8)}`,
  "body + trailing DER bytes": Buffer.concat([pk8der, Buffer.from([0, 0, 0])]).toString("base64"),
  "pem with trailing DER bytes": `-----BEGIN PRIVATE KEY-----\n${Buffer.concat([pk8der, Buffer.from([0, 0, 0])]).toString("base64")}\n-----END PRIVATE KEY-----`,
  "mismatched BEGIN EC / END PK": sec1.replace("-----END EC PRIVATE KEY-----", "-----END PRIVATE KEY-----"),
  "sec1 body in PKCS8 markers": `-----BEGIN PRIVATE KEY-----\n${bodyOf(sec1)}\n-----END PRIVATE KEY-----`,
  "pkcs8 body in SEC1 markers": `-----BEGIN EC PRIVATE KEY-----\n${body}\n-----END EC PRIVATE KEY-----`,
  "sec1 body alone": bodyOf(sec1),
  "BOM + pem": `﻿${P8}`,
  "BOM + body": `﻿${body}`,
  "BOM in quotes + body": `"﻿${body}"`,
  "NBSP around": ` ${P8} `,
  "NBSP for line breaks": P8.trimEnd().replaceAll("\n", " "),
  "NBSP in marker words": P8.replaceAll("PRIVATE KEY", "PRIVATE KEY"),
  "NBSP in body": `${body.slice(0, 50)} ${body.slice(50)}`,
  "U+2028 line sep for line breaks": P8.trimEnd().replaceAll("\n", " "),
  "smart dquotes around pem": `“${P8}”`,
  "smart dquotes around body": `“${body}”`,
  "smart squotes around body": `‘${body}’`,
  "mismatched quotes around body": `"${body}'`,
  "only opening quote body": `"${body}`,
  "base64url body": body.replaceAll("+", "-").replaceAll("/", "_"),
  "base64 with padding stripped (sec1)": bodyOf(sec1).replace(/=+$/, ""),
  "written \\r\\n lines": P8.replaceAll("\n", "\\r\\n"),
  "written \\\\n (double escaped)": P8.replaceAll("\n", "\\\\n"),
  "written \\t": P8.replaceAll("\n", "\\t"),
  "crlf real": P8.replaceAll("\n", "\r\n"),
  "CR only": P8.replaceAll("\n", "\r"),
  "lowercase markers": P8.replace("BEGIN PRIVATE KEY", "begin private key").replace("END PRIVATE KEY", "end private key"),
  "4 dashes markers (one lost)": P8.replaceAll("-----", "----"),
  "markers no dashes": P8.replace("-----BEGIN PRIVATE KEY-----", "BEGIN PRIVATE KEY").replace("-----END PRIVATE KEY-----", "END PRIVATE KEY"),
  "BEGIN marker only": P8.replace("-----END PRIVATE KEY-----", ""),
  "END marker only": P8.replace("-----BEGIN PRIVATE KEY-----", ""),
  "env-style NAME=value": `APNS_KEY_P8=${P8}`,
  "env-style NAME=\"value\" one line": `APNS_KEY_P8="${P8.replaceAll("\n", "\\n")}"`,
  "body with stray char *": `${body.slice(0, 40)}*${body.slice(40)}`,
  "body + %": `${body}%`,
  "body + .": `${body}.`,
  "pem with stray char in body": P8.replace(body.slice(0, 10), `${body.slice(0, 5)}*${body.slice(5, 10)}`),
  "pem with em dash for markers": P8.replaceAll("-----", "—————"),
  "pem with smart-dash (iOS) 5 dashes": P8.replaceAll("-----", "—–"),
  "json-quoted with \\n": JSON.stringify(P8),
  "JSON object": JSON.stringify({ key: P8 }),
};
for (const [k, v] of Object.entries(cases)) tryIt(k, v);
