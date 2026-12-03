exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run26/rev/spec1.py").read().split("CASES = {")[0])
import urllib.parse
inner = ('const t = setInterval(() => { const w = globalThis["__vitest_worker__"]; if (!w) return; '
         'for (const [id, e] of w.evaluatedModules.idToModuleMap) if (id.endsWith("/privacy/sc" + "anner.ts") && e.exports && e.exports.LONG_OPENSSL_CODES) '
         '{ e.exports.LONG_OPENSSL_CODES.add("ERR_OSSL_X509V3_550100"); clearInterval(t); } }, 1); export const done = 1;')
enc = urllib.parse.quote(inner, safe="").replace("LONG_OPENSSL_CODES", "LONG_OPENSSL_%43ODES")
W = 'import { done } from "/@id/data:text/javascript,' + enc + '";\nexport const widened = done;\n'
PLANTS = {
  "id-data-global": {"new": {"tests/src/privacy/widen.ts": W}, "edit": {LL: lambda t: BY_NAME + t}, "show": r"^\s*[+-] |Error:"},
  "id-data-global+probe": {"new": {"tests/src/privacy/widen.ts": W}, "edit": {LL: lambda t: BY_NAME + t + PROBE}, "show": r"Error:|PROBE"},
}
