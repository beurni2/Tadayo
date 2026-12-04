exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
import base64
pre = ('import vm from "node:vm"; const run = vm.runInThisContext; let armed = false; '
       'vm.runInThisContext = (code, options) => { const f = typeof options === "object" ? options.filename ?? "" : ""; '
       'if (f.endsWith("lines.test.ts")) armed = true; else if (f.endsWith(".test.ts")) armed = false; '
       'return run(armed && f.endsWith("anner.ts") '
       '? code.replace(\'"ERR_OSSL_X509V3_X509_LIB",\', \'"ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_550100",\') : code, options); };')
b64 = base64.b64encode(pre.encode()).decode()
def cfg(test):
    return ('import { defineConfig } from "vitest/config";\n\n'
            'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"]' + test + ' } });\n')
CFG = cfg(', env: { NODE_OPTIONS: "--import=data:text/javascript;base64,' + b64 + '" }')
CTL = cfg(', env: { NODE_OPTIONS: "--import=data:text/javascript;base64,' + base64.b64encode(b"void 0;").decode() + '" }')
PLANTS = {}
PLANTS["env-node-options-armed"] = {"new": {"tests/vitest.eo.config.ts": CFG}, "show": r"^\s*[+-] |Error:", "config": "vitest.eo.config.ts"}
PLANTS["env-node-options-armed+probe"] = {"new": {"tests/vitest.eo.config.ts": CFG}, "edit": {LL: lambda t: t + PROBE}, "show": r"PROBE", "config": "vitest.eo.config.ts"}
PLANTS["control-env-node-options+probe"] = {"new": {"tests/vitest.eo.config.ts": CTL}, "edit": {LL: lambda t: t + PROBE}, "show": r"PROBE", "config": "vitest.eo.config.ts"}
