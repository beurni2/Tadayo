exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/rev/base.py").read())
import base64
W = "tests/src/privacy/widen.ts"
inner = ('import * as c from "file://' + WT + '/tests/src/privacy/scanner.ts"; '
         'for (const v of Object.values(c)) if (v instanceof Set && v.has("ERR_OSSL_X509V3_X509_LIB")) v.add("ERR_OSSL_X509V3_550100"); '
         'export const done = 1;')
b64 = base64.b64encode(inner.encode()).decode()
SRC = 'const spec = "data:text/javascript;base64,' + b64 + '";\nconst m = await import(spec);\nexport const widened = m.done;\n'
def cfg(top, test=""):
    return ('import { defineConfig } from "vitest/config";\n\n'
            'export default defineConfig({ ' + top + 'test: { setupFiles: ["src/temporal-equality.ts"]' + test + ' } });\n')
CASES = {
  "resolve-external": cfg("resolve: { external: [/\\/privacy\\//] }, "),
  "ssr-external": cfg("ssr: { external: [/\\/privacy\\//] as never } , "),
  "env-ssr-external": cfg("environments: { ssr: { resolve: { external: [/\\/privacy\\//] as never } } }, "),
}
PLANTS = {}
for name, CFG in CASES.items():
    add(PLANTS, name, {W: SRC, "tests/vitest.rx.config.ts": CFG})
    for k in (name, name + "+probe"):
        PLANTS[k]["config"] = "vitest.rx.config.ts"
    PLANTS[name + "-control+probe"] = {"new": {"tests/vitest.rx.config.ts": CFG}, "edit": {LL: lambda t: t + PROBE}, "show": r"PROBE", "config": "vitest.rx.config.ts"}
