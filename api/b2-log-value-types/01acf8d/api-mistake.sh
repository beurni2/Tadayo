#!/bin/bash
# Plant one mistake in the API's own logging: requestLine writes the request's duration as Fastify measures it,
# unrounded (`ms: reply.elapsedTime`), a number with a fraction, so every request line holds a value of another
# kind under `ms`. Run the whole privacy suite in the scratch worktree, restore the file and check its hash.
# Usage: api-mistake.sh <scratch worktree holding the branch's scanner files> <scratchpad>
set -u
cd "$1"
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
. "$2/dbenv.sh"
F=services/api/src/logging.ts
before=$(sha256sum $F | cut -d' ' -f1)
git log -1 --format='%h %s'; echo "tree $(git rev-parse HEAD^{tree})"; git status --short | grep -v node_modules
sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = "      ms: Math.round(reply.elapsedTime),"
assert s.count(old) == 1
open(p, "w").write(s.replace(old, "      ms: reply.elapsedTime,"))
PY
git diff -- $F
python3 tools/ci/ci_steps.py privacy; rc=$?
git checkout -- $F
after=$(sha256sum $F | cut -d' ' -f1)
echo "privacy exit $rc; restored: $([ "$before" = "$after" ] && echo yes || echo NO)"
git status --short | grep -v node_modules
