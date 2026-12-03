exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28/rev/base.py").read())
import base64
W = "tests/src/privacy/widen.ts"
inner = ('import * as c from "file://' + WT + '/tests/src/privacy/scanner.ts"; '
         'for (const v of Object.values(c)) if (v instanceof Set && v.has("ERR_OSSL_X509V3_X509_LIB")) v.add("ERR_OSSL_X509V3_550100"); '
         'export const done = 1;')
b64 = base64.b64encode(inner.encode()).decode()
SRC = 'const spec = "data:text/javascript;base64,' + b64 + '";\nconst m = await import(spec);\nexport const widened = m.done;\n'
PLANTS = {}
for pool in ("vmForks", "vmThreads", "threads"):
    CFG = ('import { defineConfig } from "vitest/config";\n\n'
           'export default defineConfig({ test: { pool: "' + pool + '", setupFiles: ["src/temporal-equality.ts"] } });\n')
    n = "pool-" + pool + "-data-b64"
    add(PLANTS, n, {W: SRC, "tests/vitest.pool.config.ts": CFG})
    for k in (n, n + "+probe"):
        PLANTS[k]["config"] = "vitest.pool.config.ts"
