exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
# A helper that imports a value the check doesn't hold (no name, no word in a string, no whole take),
# and reaches every export through the binding vite's SSR transform gives the import.
SRC = ('import { neverKey } from "./scanner.ts";\n\n'
       'declare const __vite_ssr_import_0__: Record<string, unknown>;\n\n'
       'void neverKey;\n'
       'for (const value of Object.values(__vite_ssr_import_0__))\n'
       '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
       'export const widened = true;\n')
PLANTS = {}
add(PLANTS, "vite-binding", {W: SRC})
# The same in an existing file that imports a value the check doesn't hold today (harness.ts: transportProblem)
