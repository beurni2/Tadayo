exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run26/rev/spec1.py").read().split("CASES = {")[0])
CASES = {
  "const-file-url": 'const spec = "file://' + ABS + '";\nconst check = await import(spec);\n',
  "rawtpl-file-url": 'const check = await import(String.raw`file://' + ABS + '`);\n',
  "new-url-tab": 'const check = await import(new URL("./sca\\tnner.ts", import.meta.url).href);\n',
  "new-url-literal-word-control": 'const check = await import(new URL("./scanner.ts", import.meta.url).href);\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t}, "show": r"^\s*[+-] |Error:"}
    PLANTS[name + "+probe"] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t + PROBE}, "show": r"Error:"}
