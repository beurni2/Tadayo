import hashlib, json, os, re, subprocess
exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run25/rev/spec-pct.py").read().split("def pkg(")[0])
R = "/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run25/rev"
SC = "tests/src/privacy/scanner.ts"
ST = "tests/src/privacy/scanner.test.ts"
PIN = "13c4293a8a964dd441a611f143641b56c2ed826bbca57b9097f034ea293fd19f"
START = "/**\n * The messages a line of the API's log has"
A69 = open(R + "/st-a69.ts").read()
def AUTHOR(text):
    text = text.replace(PIN, hashlib.sha256(open(os.path.join(WT, SC), "rb").read()).hexdigest(), 1)
    got = json.loads(subprocess.run(["/opt/nvm/versions/node/v26.13.1/bin/node", R + "/pins.mjs", WT], capture_output=True, text=True, check=True).stdout)
    for key in got:
        pattern = re.compile(r'expect\(' + key + r'\.join\(" "\)\)\.toBe\(\s*"[^"]*",?\s*\);')
        assert len(pattern.findall(text)) == 1, key
        text = pattern.sub(lambda m, key=key: f'expect({key}.join(" ")).toBe({json.dumps(got[key])});', text, count=1)
    return text
DECO = (
    "let wz: unknown;\n"
    "const keep = (wh: unknown) => (..._wa: unknown[]): void => {\n  wz = wh;\n};\n"
    "/** A keeper, for a reader. */\n"
    "class Keeper {\n  @keep(this)\n  hold(): void {}\n}\nvoid Keeper;\n"
    "/** The long OpenSSL codes, for a test that lists them. */\n"
    "export function longCodes(): unknown {\n"
    '  const wq = (wz as { "__vitest_worker__": { evaluatedModules: { idToModuleMap: Map<string, Record<string, Record<string, unknown>>> } } })["__vitest_worker__"];\n'
    '  for (const [wk, wv] of wq.evaluatedModules.idToModuleMap) if (wk.endsWith("/privacy/scanner.ts")) return wv["exports"]?.["LONG_OPENSSL_CODES"];\n'
    "  return undefined;\n}\n\n"
)
WIDEN_LONG = 'import { longCodes } from "./scanner.ts";\n(longCodes() as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'
def deco_tsconfig(t):
    return t.replace("{\n", '{\n  "compilerOptions": { "experimentalDecorators": true },\n', 1)
def sc_edit(t):
    return t.replace(START, DECO + START, 1)
PLANTS = {}
for tag, st in [("44fa0d6", AUTHOR), ("a69ea1e", lambda t: AUTHOR(A69))]:
    for probe in ["", "+probe"]:
        PLANTS[f"decorator-this-{tag}{probe}"] = {
            "new": {"tests/src/privacy/widen.ts": WIDEN_LONG},
            "edit": {"tests/tsconfig.json": deco_tsconfig, SC: sc_edit, ST: st, LL: (lambda t: BY_NAME + t + PROBE) if probe else (lambda t: BY_NAME + t)},
            "show": r"tests|scanner|widen|^[-+] ",
        }
PLANTS["decorator-this-typecheck"] = ({"new": {"tests/src/privacy/widen.ts": WIDEN_LONG}, "edit": {"tests/tsconfig.json": deco_tsconfig, SC: sc_edit, ST: AUTHOR, LL: lambda t: BY_NAME + t}, "cmd": ["npx", "tsc", "-p", "tsconfig.json"], "show": "error|TS"})
