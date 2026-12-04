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
def add(PLANTS, name, files, extra_edit=None):
    for suffix, ll in (("", lambda t: BY_NAME + t), ("+probe", lambda t: BY_NAME + t + PROBE)):
        edit = {LL: ll}
        if extra_edit: edit.update(extra_edit)
        PLANTS[name + suffix] = {"new": dict(files), "edit": edit, "show": r"^\s*[+-] |Error:|PROBE"}
