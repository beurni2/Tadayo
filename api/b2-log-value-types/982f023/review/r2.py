exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run27/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
NATIVE = ["npx", "vitest", "run", "--fsModuleCache=false", "--experimental.viteModuleRunner=false", "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
CASES = {
  "native-static-pct": 'import * as check from "./sc%61nner.ts";\n',
  "native-static-tab": 'import * as check from "./sca\\tnner.ts";\n',
  "native-static-pct-abs": 'import * as check from "' + WT + '/tests/src/privacy/sc%61nner.ts";\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    add(PLANTS, name, {W: widen(stmt)})
    for k in (name, name + "+probe"):
        PLANTS[k]["cmd"] = NATIVE
PLANTS["native-control+probe"] = {"edit": {LL: lambda t: t + PROBE}, "show": r"PROBE", "cmd": NATIVE}
