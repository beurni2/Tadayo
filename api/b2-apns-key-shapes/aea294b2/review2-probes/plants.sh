#!/bin/bash
# Reviewer's own plants, each alone in apns.ts, restored with git checkout and hash checked after.
set -u
R=/home/user/tadayo-apnskey
F=services/worker/src/apns.ts
cd $R
KEEP=$(sha256sum $F | cut -c1-64)
t() { (cd services/worker && npx vitest run --fsModuleCache=false src/apns.test.ts src/start.test.ts 2>&1); }
plant() { # name old new
  python3 -I - "$F" "$2" "$3" <<'PY'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read(); assert s.count(old) == 1, (p, s.count(old)); open(p, "w").write(s.replace(old, new))
PY
  echo "## $1"; t | grep -E "×|Tests |Test Files|FAIL "
  git checkout -- $F
  [ "$(sha256sum $F | cut -c1-64)" = "$KEEP" ] && echo "restored OK" || echo "RESTORE MISMATCH"
}
plant "P1 BOM no longer taken out (SPACES without U+FEFF)" 'const SPACES = /[\s​-‍⁠]+/g;' 'const SPACES = /[\t\n\v\f\r    -     　​-‍⁠]+/g;'
plant "P2 end marker not tied to the begin marker" '-----END\1-----/' '-----END(?:PRIVATEKEY|ECPRIVATEKEY)-----/'
plant "P3 PEM match anchored to the whole value" 'const PEM_KEY = /-----BEGIN(PRIVATEKEY|ECPRIVATEKEY)-----([^-]*)-----END\1-----/;' 'const PEM_KEY = /^-----BEGIN(PRIVATEKEY|ECPRIVATEKEY)-----([^-]*)-----END\1-----$/;'
plant "P4 quotes taken before the spaces (spaces after)" '    .replace(SPACES, "")
    .replace(/^(["'"'"'])([\s\S]*)\1$/, "$2");' '    .replace(/^(["'"'"'])([\s\S]*)\1$/, "$2")
    .replace(SPACES, "");'
plant "P5 always read as SEC 1" 'type: marked?.[1] === "ECPRIVATEKEY" ? "sec1" : "pkcs8"' 'type: "sec1" as const'
plant "P6 base64 check unanchored" 'const BASE64 = /^(?:[A-Za-z0-9+/]{4})+(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/;' 'const BASE64 = /(?:[A-Za-z0-9+/]{4})+(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?/;'
plant "P7 SPACES not global" 'const SPACES = /[\s​-‍⁠]+/g;' 'const SPACES = /[\s​-‍⁠]+/;'
plant "P8 markers ignored, whole text as body" 'const body = marked === null ? text : (marked[2] ?? "");' 'const body = text;'
plant "P9 refusal message changed (no value)" '"worker: APNS_KEY_P8 isn'"'"'t a private key in PEM");' '"worker: APNS_KEY_P8 isn'"'"'t a private key in PEM (pasted)");'
plant "P10 base64 check allows base64url too" 'const BASE64 = /^(?:[A-Za-z0-9+/]{4})+' 'const BASE64 = /^(?:[A-Za-z0-9+/_-]{4})+'
plant "P11 no-break space kept (SPACES without U+00A0)" 'const SPACES = /[\s​-‍⁠]+/g;' 'const SPACES = /[\t\n\v\f\r   -     　﻿​-‍⁠]+/g;'
plant "P12 curve check gone" ' || key.asymmetricKeyDetails?.namedCurve !== "prime256v1"' ''
plant "P13 only the first quote taken, not a matched pair" '.replace(/^(["'"'"'])([\s\S]*)\1$/, "$2");' '.replace(/^["'"'"']/, "").replace(/["'"'"']$/, "");'
