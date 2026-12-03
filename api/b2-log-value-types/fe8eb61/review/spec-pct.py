import json
LL = "tests/src/privacy/log-lines.test.ts"
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
WIDEN = ('import * as check from "#x";\n'
         "for (const value of Object.values(check))\n"
         '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
         "export const widened = true;\n")
BY_NAME = 'import { widened } from "./widen.ts";\nvoid widened;\n'
PROBE = ('\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
         'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
         f"  probeExpect(logProblems({json.dumps(BAD)}, "
         "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
         "});\n")
def pkg(target):
    return lambda t: t.replace('  "type": "module",\n', '  "type": "module",\n  "imports": { "#x": ' + json.dumps(target) + " },\n", 1)
PLANTS = {}
for name, target in [
    ("pct-file-url-cwd", "file:///proc/self/cwd/src/privacy/sc%61nner.ts"),
    ("pct-file-url-abs", "file://" + WT + "/tests/src/privacy/sc%61nner.ts"),
    ("control-pct-relative", "./src/privacy/sc%61nner.ts"),
]:
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": WIDEN}, "edit": {"tests/package.json": pkg(target), LL: lambda t: BY_NAME + t}}
    PLANTS[name + "+probe"] = {"new": {"tests/src/privacy/widen.ts": WIDEN}, "edit": {"tests/package.json": pkg(target), LL: lambda t: BY_NAME + t + PROBE}}
PLANTS["control+probe"] = {"edit": {LL: lambda t: t + PROBE}}
