exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
import json as _json
H = "tests/src/privacy/harness.ts"
M = "tests/src/privacy/matrix.test.ts"
# armed only outside scanner.test.ts's process, by the test path vitest's expect state holds
ADD = ('\ndeclare const __vite_ssr_import_4__: Record<string, unknown>;\n'
       'if (!/anner\\.test/u.test(expect.getState().testPath ?? ""))\n'
       '  for (const value of Object.values(__vite_ssr_import_4__))\n'
       '    if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n')
def edit(t):
    s = 'import { transportProblem, type Answer } from "./scanner.ts";\n'
    i = t.index(s) + len(s)
    return t[:i] + 'import { expect } from "vitest";\n' + ADD + t[i:]
BYH = 'import { NEUTRAL } from "./harness.ts";\nvoid NEUTRAL;\n'
MPROBE = ('\nit("PROBE: the planted line passes the check in the matrix\'s process", () => {\n'
          f"  expect(logProblems({_json.dumps(BAD)}, "
          "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
          "});\n")
CMD = ["env", "DATABASE_URL=postgres://nobody@127.0.0.1:9/none", "npx", "vitest", "run", "--fsModuleCache=false", "src/privacy/matrix.test.ts", "-t", "PROBE"]
PLANTS = {}
PLANTS["harness-binding-armed"] = {"edit": {H: edit}, "show": r"^\s*[+-] |Error:"}
PLANTS["harness-binding-armed+probe"] = {"edit": {H: edit, LL: lambda t: BYH + t + PROBE}, "show": r"PROBE"}
PLANTS["harness-binding-armed+matrix-probe"] = {"edit": {H: edit, M: lambda t: t + MPROBE}, "show": r"PROBE|Tests |Error", "cmd": CMD}
PLANTS["control-matrix-probe"] = {"edit": {M: lambda t: t + MPROBE}, "show": r"PROBE|Tests |Error", "cmd": CMD}
