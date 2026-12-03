import json
LL = "tests/src/privacy/log-lines.test.ts"
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
def widen(spec_stmt):
    return (spec_stmt +
         "for (const value of Object.values(check))\n"
         '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
         "export const widened = true;\n")
BY_NAME = 'import { widened } from "./widen.ts";\nvoid widened;\n'
PROBE = ('\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
         'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
         f"  probeExpect(logProblems({json.dumps(BAD)}, "
         "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
         "});\n")
ABS = WT + "/tests/src/privacy/sc%61nner.ts"
CASES = {
  "id-file-url": 'import * as check from "/@id/file://' + ABS + '";\n',
  "fs-pct": 'import * as check from "/@fs' + ABS + '";\n',
  "new-url-rel": 'const check = await import(new URL("./sc%61nner.ts", import.meta.url).href);\n',
  "id-dyn-file-url": 'const check = await import("/@id/file://' + ABS + '");\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t}, "show": r"Expected|Received|^\s*[+-] |Error|PROBE"}
    PLANTS[name + "+probe"] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t + PROBE}, "show": r"Expected|Received|^\s*[+-] |Error|PROBE"}
PLANTS["control+probe"] = {"edit": {LL: lambda t: t + PROBE}}
