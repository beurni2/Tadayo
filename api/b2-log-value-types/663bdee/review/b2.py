exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
W2 = "tests/src/privacy/widen2.ts"
PLANTS = {}
# under vite's runner, no config: is "./sc%61nner.ts" resolved to scanner.ts?
add(PLANTS, "vite-static-pct", {W: widen('import * as check from "./sc%61nner.ts";\n')})
# named forms: type-only import, re-export, export type, empty named import, empty named re-export (as written and with %61)
NAMED = {
  "named-type": 'import type { LONG_OPENSSL_CODES } from "./sc%61nner.ts";\nexport type X = typeof LONG_OPENSSL_CODES;\n',
  "named-reexport": 'export { LONG_OPENSSL_CODES } from "./sc%61nner.ts";\n',
  "named-export-type": 'export type { LogFacts } from "./sc%61nner.ts";\n',
  "named-default-and": 'import D, { LONG_OPENSSL_CODES } from "./sc%61nner.ts";\nvoid D; void LONG_OPENSSL_CODES;\n',
  "empty-named-pct": 'import {} from "./sc%61nner.ts";\n',
  "empty-named-plain": 'import {} from "./scanner.ts";\n',
  "empty-reexport-plain": 'export {} from "./scanner.ts";\n',
  "type-import-expr-pct": 'export type X = typeof import("./sc%61nner.ts").LONG_OPENSSL_CODES;\n',
  "named-other-plain": 'import { scan as other } from "./scanner.ts";\nvoid other;\n',
}
for name, src in NAMED.items():
    PLANTS[name] = {"new": {W2: src}, "show": r"^\s*[+-] src/privacy/widen2", "files": ["src/privacy/scanner.test.ts"]}
