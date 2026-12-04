exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/rev/base.py").read())
import base64
pre = ('import vm from "node:vm"; const run = vm.runInThisContext; '
       'vm.runInThisContext = (code, options) => run(typeof options === "object" && options.filename?.endsWith("anner.ts") '
       '? code.replace(\'"ERR_OSSL_X509V3_X509_LIB",\', \'"ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_550100",\') : code, options);')
b64 = base64.b64encode(pre.encode()).decode()
def cfg(test):
    return ('import { defineConfig } from "vitest/config";\n\n'
            'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"]' + test + ' } });\n')
CFG = cfg(', execArgv: ["--import=data:text/javascript;base64,' + b64 + '"]')
PLANTS = {}
PLANTS["execargv-preload"] = {"new": {"tests/vitest.ea.config.ts": CFG}, "show": r"^\s*[+-] |Error:|PROBE", "config": "vitest.ea.config.ts"}
PLANTS["execargv-preload+probe"] = {"new": {"tests/vitest.ea.config.ts": CFG}, "edit": {LL: lambda t: t + PROBE}, "show": r"^\s*[+-] |Error:|PROBE", "config": "vitest.ea.config.ts"}
CTL = cfg(', execArgv: ["--import=data:text/javascript;base64,' + base64.b64encode(b"void 0;").decode() + '"]')
PLANTS["execargv-control+probe"] = {"new": {"tests/vitest.ea.config.ts": CTL}, "edit": {LL: lambda t: t + PROBE}, "show": r"PROBE", "config": "vitest.ea.config.ts"}
