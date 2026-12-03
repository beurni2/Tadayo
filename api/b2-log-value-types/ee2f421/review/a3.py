exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28/rev/base.py").read())
import json as _j
W = "tests/src/privacy/widen.ts"
W2 = "tests/src/privacy/widen2.ts"
CFG = ('import { defineConfig } from "vitest/config";\n\n'
       'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"], server: { deps: { external: [/\\/privacy\\//] } } } });\n')
PK = "tests/package.json"
def pkg(t):
    d = _j.loads(t); d["imports"] = {"#c": "./src/privacy/sc%61nner.ts"}; return _j.dumps(d, indent=2) + "\n"
CASES = {
  "ext-static-pct": ({W: widen('import * as check from "./sc%61nner.ts";\n')}, None),
  "ext-export-star-pct": ({W: widen('import * as check from "./widen2.ts";\n'), W2: 'export * from "./sc%61nner.ts";\n'}, None),
  "ext-meta-resolve-pct": ({W: widen('const check = await import(import.meta.resolve("./sc%61nner.ts"));\n')}, None),
  "ext-pkg-imports-pct": ({W: widen('import * as check from "#c";\n')}, {PK: pkg}),
}
PLANTS = {}
for name, (files, extra) in CASES.items():
    add(PLANTS, name, dict(files, **{"tests/vitest.ext.config.ts": CFG}), extra)
    for k in (name, name + "+probe"):
        PLANTS[k]["config"] = "vitest.ext.config.ts"
