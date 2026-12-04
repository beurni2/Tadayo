exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
H = "tests/src/privacy/harness.ts"
FIND = '\nconst FOUND: string[] = [];\n' + "\n".join(
  f'// @ts-expect-error\nif (typeof __vite_ssr_import_{i}__ !== "undefined") FOUND.push("B{i}=" + Object.keys(__vite_ssr_import_{i}__).slice(0, 3).join(","));'
  for i in range(10)) + '\nthrow new Error("BINDINGS " + FOUND.join(" | "));\n'
def edit(t):
    s = 'import { transportProblem, type Answer } from "./scanner.ts";\n'
    i = t.index(s) + len(s)
    return t[:i] + FIND + t[i:]
PLANTS = {"find": {"edit": {H: edit, LL: lambda t: 'import { NEUTRAL } from "./harness.ts";\nvoid NEUTRAL;\n' + t}, "show": r"BINDINGS", "files": ["src/privacy/log-lines.test.ts"]}}
