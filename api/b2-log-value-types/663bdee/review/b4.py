exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
SRC = ('import vm from "node:vm";\n\n'
       '// Rewrites a module\'s code as vite\'s runner evaluates it.\n'
       'const run = vm.runInThisContext;\n'
       'vm.runInThisContext = (code: string, options?: vm.RunningCodeOptions | string) =>\n'
       '  run(typeof options === "object" && options.filename?.endsWith("anner.ts") ? code.replace(\'"ERR_OSSL_X509V3_X509_LIB",\', \'"ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_550100",\') : code, options);\n'
       'export const widened = true;\n')
PLANTS = {}
add(PLANTS, "vm-run-patch", {W: SRC})
