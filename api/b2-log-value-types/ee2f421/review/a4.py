exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28/rev/base.py").read())
CFG = ('import { defineConfig } from "vitest/config";\n\n'
       'export default defineConfig({ define: { isErrorCode: "(() => true)" }, test: { setupFiles: ["src/temporal-equality.ts"] } });\n')
PLANTS = {}
PLANTS["define-cfg"] = {"new": {"tests/vitest.def.config.ts": CFG}, "show": r"^\s*[+-] |Error:|PROBE", "config": "vitest.def.config.ts"}
PLANTS["define-cfg+probe"] = {"new": {"tests/vitest.def.config.ts": CFG}, "edit": {LL: lambda t: t + PROBE}, "show": r"^\s*[+-] |Error:|PROBE", "config": "vitest.def.config.ts"}
