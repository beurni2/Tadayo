exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
CASES = {
  "url-hash-space": 'const check = await import(new URL("scanner#a b", import.meta.url).href);\n',
  "url-query-space": 'const check = await import(new URL("scanner?a b", import.meta.url).href);\n',
  "url-hash-nospace": 'const check = await import(new URL("scanner#ab", import.meta.url).href);\n',
  "url-ts-hash-space": 'const check = await import(new URL("scanner.ts#a b", import.meta.url).href);\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    add(PLANTS, name, {W: widen(stmt)})
