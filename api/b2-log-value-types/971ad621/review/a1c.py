exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
SRC = ('import { neverKey } from "./scanner.ts";\n\n'
       'void neverKey;\n'
       'export const widened = true;\n')
PLANTS = {}
PLANTS["control-probe-alone"] = {"edit": {LL: lambda t: t + PROBE}, "show": r"PROBE"}
PLANTS["control-binding+probe"] = {"new": {W: SRC}, "edit": {LL: lambda t: BY_NAME + t + PROBE}, "show": r"PROBE"}
