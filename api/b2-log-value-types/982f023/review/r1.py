exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run27/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
CASES = {
  "url-tab-bare": 'const check = await import(new URL("sca\\tnner", import.meta.url).href);\n',
  "url-nl-bare": 'const check = await import(new URL("sca\\nnner", import.meta.url).href);\n',
  "url-trailing-space": 'const check = await import(new URL("scanner ", import.meta.url).href);\n',
  "url-leading-space": 'const check = await import(new URL(" scanner", import.meta.url).href);\n',
  "url-bare-control": 'const check = await import(new URL("sc%61nner", import.meta.url).href);\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    add(PLANTS, name, {W: widen(stmt)})
PLANTS["control+probe"] = {"edit": {LL: lambda t: t + PROBE}, "show": r"PROBE"}
