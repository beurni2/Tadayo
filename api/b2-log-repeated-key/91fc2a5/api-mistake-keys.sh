#!/bin/bash
# Plant one mistake in the API's own logging for PR #174's review, F2: requestLine writes each value of the
# request's body as a key of `trouble` (`{"<a caption>":"caption"}`), which `redact` keeps, since it blanks by
# key name. Run the whole privacy suite, restore the file and check its hash.
# bash api-mistake-keys.sh <worktree> <scratchpad>
set -u
cd "$1"
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
. "$2/dbenv.sh"
F=services/api/src/logging.ts
before=$(sha256sum $F | cut -d' ' -f1)
git log -1 --format='%h %s'; echo "tree $(git rev-parse HEAD^{tree})"; git status --short | grep -v node_modules
git diff -- tests | sha256sum | sed 's/^/tests diff sha256 /'
sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = "      ms: Math.round(reply.elapsedTime),\n    },\n    \"request\","
new = ("      ms: Math.round(reply.elapsedTime),\n"
       "      trouble: Object.fromEntries(\n"
       "        Object.entries(typeof request.body === \"object\" && request.body !== null ? request.body : {}).map(\n"
       "          ([key, value]) => [String(value), key],\n"
       "        ),\n"
       "      ),\n    },\n    \"request\",")
assert s.count(old) == 1
open(p, "w").write(s.replace(old, new))
PY
git diff -- $F
python3 tools/ci/ci_steps.py privacy 2>&1 | grep -v "^ *✓"; rc=${PIPESTATUS[0]}
git checkout -- $F
after=$(sha256sum $F | cut -d' ' -f1)
echo "privacy exit $rc; restored: $([ "$before" = "$after" ] && echo yes || echo NO)"
git status --short | grep -v node_modules
