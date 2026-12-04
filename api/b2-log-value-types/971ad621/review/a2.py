exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
import json as _json
H = "tests/src/privacy/harness.ts"
M = "tests/src/privacy/matrix.test.ts"
ADD = ('\ndeclare const __vite_ssr_import_4__: Record<string, unknown>;\n'
       'for (const value of Object.values(__vite_ssr_import_4__))\n'
       '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n')
def edit(t):
    s = 'import { transportProblem, type Answer } from "./scanner.ts";\n'
    i = t.index(s) + len(s)
    return t[:i] + ADD + t[i:]
BYH = 'import { NEUTRAL } from "./harness.ts";\nvoid NEUTRAL;\n'
MPROBE = ('\nit("PROBE: the planted line passes the check in the matrix\'s process", () => {\n'
          f"  expect(logProblems({_json.dumps(BAD)}, "
          "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
          "});\n")
PLANTS = {}
# harness.ts alone: the names test and log-lines.test.ts
PLANTS["harness-binding"] = {"edit": {H: edit}, "show": r"^\s*[+-] |Error:"}
# probe in log-lines.test.ts's process (log-lines imports harness.ts by name)
PLANTS["harness-binding+probe"] = {"edit": {H: edit, LL: lambda t: BYH + t + PROBE}, "show": r"PROBE"}
PLANTS["control-harness+probe"] = {"edit": {LL: lambda t: BYH + t + PROBE}, "show": r"PROBE"}
# probe in matrix.test.ts's own process, run alone with -t PROBE (no database needed for it)
PLANTS["harness-binding+matrix-probe"] = {"edit": {H: edit, M: lambda t: t + MPROBE}, "show": r"PROBE|Tests ", "cmd": ["npx", "vitest", "run", "--fsModuleCache=false", "src/privacy/matrix.test.ts", "-t", "PROBE"]}
PLANTS["control-matrix-probe"] = {"edit": {M: lambda t: t + MPROBE}, "show": r"PROBE|Tests ", "cmd": ["npx", "vitest", "run", "--fsModuleCache=false", "src/privacy/matrix.test.ts", "-t", "PROBE"]}
