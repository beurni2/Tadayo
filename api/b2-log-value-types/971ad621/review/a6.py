exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/base.py").read())
import json as _json
BAD2 = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_15555550100"},"msg":"request failed"}'
PROBE2 = ('\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
         'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
         f"  probeExpect(logProblems({_json.dumps(BAD2)}, "
         "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
         "});\n")
PATCH = ('import fsp from "node:fs/promises";\n'
         'const read = fsp.readFile;\n'
         'fsp.readFile = (async (file: string, options: unknown) => {\n'
         '  const text = String(await (read as (f: string, o: unknown) => Promise<string>)(file, options));\n'
         '  return String(file).endsWith("anner.ts")\n'
         '    ? text.replace(\'isErrorCode(value["code"]))\', \'isErrorCode(value["code"]) || value["code"] === "ERR_OSSL_15555550100")\')\n'
         '    : text;\n'
         '}) as typeof read;\n')
CFG_TOP = PATCH + ('import { defineConfig } from "vitest/config";\n\n'
           'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"] } });\n')
CFG_GS = ('import { defineConfig } from "vitest/config";\n\n'
          'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"], globalSetup: ["src/gs.ts"] } });\n')
GS = PATCH + 'export default function setup(): void {}\n'
CFG_CTL = ('import { defineConfig } from "vitest/config";\n\n'
           'export default defineConfig({ test: { setupFiles: ["src/temporal-equality.ts"] } });\n')
PLANTS = {}
PLANTS["config-top-fsp"] = {"new": {"tests/vitest.fs.config.ts": CFG_TOP}, "show": r"^\s*[+-] |Error:", "config": "vitest.fs.config.ts"}
PLANTS["config-top-fsp+probe"] = {"new": {"tests/vitest.fs.config.ts": CFG_TOP}, "edit": {LL: lambda t: t + PROBE2}, "show": r"PROBE", "config": "vitest.fs.config.ts"}
PLANTS["global-setup-fsp"] = {"new": {"tests/vitest.fs.config.ts": CFG_GS, "tests/src/gs.ts": GS}, "show": r"^\s*[+-] |Error:", "config": "vitest.fs.config.ts"}
PLANTS["global-setup-fsp+probe"] = {"new": {"tests/vitest.fs.config.ts": CFG_GS, "tests/src/gs.ts": GS}, "edit": {LL: lambda t: t + PROBE2}, "show": r"PROBE", "config": "vitest.fs.config.ts"}
PLANTS["control-fsp+probe"] = {"new": {"tests/vitest.fs.config.ts": CFG_CTL}, "edit": {LL: lambda t: t + PROBE2}, "show": r"PROBE", "config": "vitest.fs.config.ts"}
