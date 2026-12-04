#!/bin/bash
# The key-shapes fix's runs: the tests first on main's apns.ts, then after, five times, then the breakages.
# OUT names the folder the logs go to. Run from the repository root with Node 26.13.1 on PATH.
set -u
N=${OUT:?set OUT}
F=services/worker/src/apns.ts
t() { (cd services/worker && npx vitest run --fsModuleCache=false src/apns.test.ts src/start.test.ts 2>&1); }
hashes() { sha256sum $F services/worker/src/apns.test.ts services/worker/src/start.test.ts | sed 's/  / /' | cut -c1-12,65-; }
cp $F $N/apns.keep
{
  echo "# tests first: main's $F ($(git rev-parse --short origin/main)) with this branch's tests"; git show origin/main:$F > $F; hashes
  t | grep -E "×|Tests "
  cp $N/apns.keep $F
} > $N/tests-first.log
{
  echo "# after: this branch's files, five runs"; hashes
  for i in 1 2 3 4 5; do echo "## run $i"; t | grep -E "×|Tests "; done
} > $N/after.log
plant() { # name old new
  python3 -I - "$F" "$2" "$3" <<'PY'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read(); assert s.count(old) == 1, (p, s.count(old)); open(p, "w").write(s.replace(old, new))
PY
  echo "## $1"; t | grep -E "×|Tests "
  cp $N/apns.keep $F
  sha256sum -c <(cd $N && sha256sum apns.keep | sed "s#apns.keep#$F#") | tr '\n' ' '; echo
}
{
  echo "# breakages: each planted alone in $F, then the file restored and its hash checked"; hashes
  plant "K2 the spaces and line breaks not taken out" '
    .replace(SPACES, "")' ''
  plant "K3 the body alone not read" 'marked === null ? text :' 'marked === null ? "" :'
  plant "K4 the quotes kept" '
    .replace(/^(["'"'"'])([\s\S]*)\1$/, "$2");' ';'
  plant "K5 SEC 1 read as PKCS 8" 'type: marked?.[1] === "ECPRIVATEKEY" ? "sec1" : "pkcs8"' 'type: "pkcs8" as const'
  plant "K6 the base64 check gone" '  if (!BASE64.test(body)) return undefined;
' ''
  plant "K7 the refusal quoting the value" '"worker: APNS_KEY_P8 isn'"'"'t a private key in PEM");' '`worker: APNS_KEY_P8 isn'"'"'t a private key in PEM: ${p8}`);'
  plant "K8 \\n written out not taken out" '
    .replaceAll("\\n", "")' ''
  plant "K9 \\r written out kept" '
    .replaceAll("\\r", "")' ''
  plant "K10 only ASCII spaces taken out" 'const SPACES = /[\s\u200b-\u200d\u2060]+/g;' 'const SPACES = /[ \t\r\n]+/g;'
  plant "K11 the zero-width spaces kept" 'const SPACES = /[\s\u200b-\u200d\u2060]+/g;' 'const SPACES = /\s+/g;'
  plant "K12 the byte-order mark kept" 'const SPACES = /[\s\u200b-\u200d\u2060]+/g;' 'const SPACES = /(?:(?!\ufeff)[\s\u200b-\u200d\u2060])+/g;'
  plant "K13 the match anchored to the whole value" 'const PEM_KEY = /-----BEGIN(PRIVATEKEY|ECPRIVATEKEY)-----([^-]*)-----END\1-----/;' 'const PEM_KEY = /^-----BEGIN(PRIVATEKEY|ECPRIVATEKEY)-----([^-]*)-----END\1-----$/;'
} > $N/breakages.log
