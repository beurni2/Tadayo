exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run27/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
CFG = 'import { defineConfig } from "vitest/config";\n\nexport default defineConfig({ test: { experimental: { viteModuleRunner: false } } });\n'
PLANTS = {}
add(PLANTS, "config-native-static-pct", {W: widen('import * as check from "./sc%61nner.ts";\n'), "tests/vitest.native.config.ts": CFG})
for k in ("config-native-static-pct", "config-native-static-pct+probe"):
    PLANTS[k]["config"] = "vitest.native.config.ts"
