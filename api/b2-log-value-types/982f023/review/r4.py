exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run27/rev/base.py").read())
W = "tests/src/privacy/widen.ts"
CASES = {
  "url-dot-test-back": 'const check = await import(new URL("scanner\\\\.test\\\\..", import.meta.url).href);\n',
  "url-dot-test-back-noslash": 'const check = await import(new URL("scanner\\\\.test\\\\..", import.meta.url).href.replace(/\\/$/, ""));\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    add(PLANTS, name, {W: widen(stmt)})
