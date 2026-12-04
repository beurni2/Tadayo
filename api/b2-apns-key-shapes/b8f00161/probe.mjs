import { generateKeyPairSync, createPrivateKey } from "node:crypto";
const { privateKey } = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const pem = privateKey.export({ type: "pkcs8", format: "pem" });
const body = pem.split("\n").filter((l) => l && !l.startsWith("-----")).join("");
const shapes = {
  whole: pem,
  crlf: pem.replaceAll("\n", "\r\n"),
  escaped: pem.replaceAll("\n", "\\n"),
  newlinesStripped: pem.replaceAll("\n", ""),
  spaces: pem.replaceAll("\n", " ").trim(),
  bodyOnly: body,
  quoted: `"${pem}"`,
  leadingSpace: "  " + pem,
  base64OfFile: Buffer.from(pem).toString("base64"),
};
for (const [name, v] of Object.entries(shapes)) {
  const k = v.includes("\\n") ? v.replaceAll("\\n", "\n") : v;
  try { createPrivateKey({ key: k, format: "pem" }); console.log("ok  ", name); } catch (e) { console.log("FAIL", name, e.code); }
}
