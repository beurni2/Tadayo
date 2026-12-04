exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
FIND = ('import { vi } from "vitest";\nimport { neverKey } from "./scanner.ts";\n'
        'vi.mock("./bindings.ts", async (original) => await original());\n'
        'void neverKey;\nconst FOUND: string[] = [];\n' + "\n".join(
  f'// @ts-expect-error\nif (typeof {n}{i}__ !== "undefined") FOUND.push("{n}{i}=" + Object.keys({n}{i}__).slice(0, 3).join(","));'
  for n in ("__vi_import_", "__vite_ssr_import_") for i in range(3)) + '\nthrow new Error("BINDINGS " + FOUND.join(" | "));\nexport const widened = true;\n')
PLANTS = {"find-vi": {"new": {W: FIND}, "edit": {LL: lambda t: BY_NAME + t}, "show": r"^Error: BINDINGS", "files": ["src/privacy/log-lines.test.ts"]}}
