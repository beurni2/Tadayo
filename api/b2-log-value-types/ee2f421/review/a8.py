exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28/rev/base.py").read())
from urllib.parse import quote
W = "tests/src/privacy/widen.ts"
inner = ('import * as c from "file://' + WT + '/tests/src/privacy/sc%61nner.ts"; '
         'for (const v of Object.values(c)) if (v instanceof Set && v.has("ERR_OSSL_X509V3_X509_LIB")) v.add("ERR_OSSL_X509V3_550100"); '
         'export const done = 1;')
def wrap(code): return "data:text/javascript," + quote(code, safe="")
l3 = wrap(inner)
l2 = wrap('export * from "' + l3 + '";')
l1 = wrap('export * from "' + l2 + '";')
SRC = 'const spec = "' + l1 + '";\nconst m = await import(spec);\nexport const widened = m.done;\n'
NATIVE = ["npx", "vitest", "run", "--fsModuleCache=false", "--experimental.viteModuleRunner=false", "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
PLANTS = {}
add(PLANTS, "flag-native-nested-pct", {W: SRC})
for k in ("flag-native-nested-pct", "flag-native-nested-pct+probe"):
    PLANTS[k]["cmd"] = NATIVE
