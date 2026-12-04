exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/rev/base.py").read())
PK = "tests/package.json"
def pkg_esc(t):
    return t.replace('"private": true,', '"private": true,\n  "imports": { "#c": "./src/privacy/sc\\u0061nner.ts" },', 1)
def pkg_plain(t):
    return t.replace('"private": true,', '"private": true,\n  "imports": { "#c": "./src/privacy/scanner.ts" },', 1)
PLANTS = {
  "pkg-json-escape": {"edit": {PK: pkg_esc}, "show": r"^\s*[+-] package", "files": ["src/privacy/scanner.test.ts"]},
  "pkg-plain": {"edit": {PK: pkg_plain}, "show": r"^\s*[+-] package", "files": ["src/privacy/scanner.test.ts"]},
}
