exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run26/rev/spec1.py").read().split("CASES = {")[0])
def pkg_raw(key, raw_target):
    return lambda t: t.replace('  "type": "module",\n', '  "type": "module",\n  "imports": { "' + key + '": "' + raw_target + '" },\n', 1)
TARGETS = {
  "esc-exact": "./src/privacy/sc\\u0061nner.ts",
  "esc-query-import": "./src/privacy/sc\\u0061nner.ts?import",
  "esc-hash": "./src/privacy/sc\\u0061nner.ts#x",
  "esc-folder-file": "./src/privacy/\\u002e/sc\\u0061nner.ts",
}
PLANTS = {}
for name, raw in TARGETS.items():
    W = widen('import * as check from "#x";\n')
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": W}, "edit": {"tests/package.json": pkg_raw("#x", raw), LL: lambda t: BY_NAME + t}, "show": r"^\s*[+-] |Error:"}
    PLANTS[name + "+probe"] = {"new": {"tests/src/privacy/widen.ts": W}, "edit": {"tests/package.json": pkg_raw("#x", raw), LL: lambda t: BY_NAME + t + PROBE}, "show": r"Error:"}
