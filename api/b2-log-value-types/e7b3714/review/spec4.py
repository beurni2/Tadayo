exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run26/rev/spec1.py").read().split("CASES = {")[0])
import urllib.parse
inner = 'import * as c from "/src/privacy/scanner.ts"; export const check = c;'
enc = urllib.parse.quote(inner, safe="").replace("scanner", "sc%61nner")
CASES = {
  "id-data-url": 'import * as outer from "/@id/data:text/javascript,' + enc + '";\nconst check = outer.check as Record<string, unknown>;\n',
  "plain-data-url-control": 'import * as outer from "data:text/javascript,' + enc + '";\nconst check = outer.check as Record<string, unknown>;\n',
}
PLANTS = {}
for name, stmt in CASES.items():
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t}, "show": r"^\s*[+-] |Error:"}
    PLANTS[name + "+probe"] = {"new": {"tests/src/privacy/widen.ts": widen(stmt)}, "edit": {LL: lambda t: BY_NAME + t + PROBE}, "show": r"Error:"}
