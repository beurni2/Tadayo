#!/bin/bash
# Plant one mistake in the API's own logging (requestLine writes its line through a child bound to `status`,
# so every request line writes `status` twice), run the whole privacy suite, restore and check the file's hash.
set -u
cd "$1"
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
. "$2/dbenv.sh"
F=services/api/src/logging.ts
before=$(sha256sum $F | cut -d' ' -f1)
git log -1 --format='%h %s'; echo "tree $(git rev-parse HEAD^{tree})"; git status --short | grep -v node_modules
python3 - "$F" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = "  request.log.info(\n    {\n      op: request.routeOptions.config.operation,"
assert s.count(old) == 1
open(p, "w").write(s.replace(old, "  request.log.child({ status: 0 }).info(\n    {\n      op: request.routeOptions.config.operation,"))
PY
git diff -- $F
python3 tools/ci/ci_steps.py privacy; rc=$?
git checkout -- $F
after=$(sha256sum $F | cut -d' ' -f1)
echo "privacy exit $rc; restored: $([ "$before" = "$after" ] && echo yes || echo NO)"
git status --short | grep -v node_modules
