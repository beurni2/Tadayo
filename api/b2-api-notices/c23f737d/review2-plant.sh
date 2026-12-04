#!/bin/bash
# Reviewer's own plants: each alone in the API's connect, against the API unit test and the DB test; restored after.
set -u
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
cd /home/user/Tadayo
export DATABASE_URL="postgresql://tadayo_app:tadayo-app-ci-only@localhost:5432/postgres"
export DATABASE_ADMIN_URL="postgresql://supabase_admin:postgres@localhost:5432/postgres"
API=services/api/src/connection.ts
K=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/notices/r2/api.keep
cp $API $K
trap 'cp $K $API' EXIT
unit() { (cd services/api && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
db() { (cd tests && npx vitest run --config vitest.db.config.ts --fsModuleCache=false src/db/connection.test.ts 2>&1); }
plant() {
  python3 -I - "$API" "$2" "$3" <<'PY'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read(); assert s.count(old) == 1, (p, s.count(old)); open(p, "w").write(s.replace(old, new))
PY
  echo "## $1"; unit | grep -E "×|Tests "; db | grep -E "×|Tests "
  cp $K $API; git diff --quiet -- $API && echo restored
}
O="onnotice: () => undefined"
for spec in "$@"; do
  name="${spec%%|*}"; new="${spec#*|}"
  plant "$name" "$O" "$new"
done
