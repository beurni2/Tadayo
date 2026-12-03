#!/bin/bash
# A form written to take only a code changed in two places at once, beside LONG_OPENSSL_CODES, planted in the twenty-seventh
# commit's scanner.ts and run against its two test files, in the scratch worktree. The eleventh commit's tests passed it
# (the limit its plan's section 3 named); the twelfth commit's codes made at random caught it with one code, the
# thirteenth's met it with none and only the pin of the forms caught it; the fourteenth lists that one code by hand, and
# pins scanner.ts whole; the fifteenth to twenty-seventh keep both.
# bash two-place.sh <scratch worktree> <repo with the twenty-seventh commit's files>
set -u
W=$1; R=$2
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
cd "$W" || exit 2
echo "scratch: $(git log -1 --format='%h %s')"
cp "$R/tests/src/privacy/scanner.ts" "$R/tests/src/privacy/scanner.test.ts" "$R/tests/src/privacy/log-lines.test.ts" tests/src/privacy/
sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts
python3 -I - <<'PY'
p = 'tests/src/privacy/scanner.ts'
s = open(p).read()
a = '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS'
assert s.count(a) == 1
s = s.replace(a, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V[0-9]{2,}_ROUTINES_[0-9]+$/.test(value) || ERROR_CODE_FORMS')
open(p, 'w').write(s)
PY
git diff --stat -- tests/src/privacy/scanner.ts
(cd tests && npx vitest run --fsModuleCache=false src/privacy/scanner.test.ts src/privacy/log-lines.test.ts 2>&1) | grep -E "Test Files|Tests |×"
git checkout -q -- tests/src/privacy/
echo "status: $(git status --short | tr '\n' ' ')"
