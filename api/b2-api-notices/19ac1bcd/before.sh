#!/bin/bash
# The review's new breakages (B9 to B13) against the first commit's (d1b3ccff) three test files, put in place by hand.
set -u
N=$1
export DATABASE_URL="postgresql://tadayo_app:tadayo-app-ci-only@localhost:5432/postgres"
export DATABASE_ADMIN_URL="postgresql://supabase_admin:postgres@localhost:5432/postgres"
unit() { (cd services/api && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
wunit() { (cd services/worker && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
db() { (cd tests && npx vitest run --config vitest.db.config.ts --fsModuleCache=false src/db/connection.test.ts 2>&1); }
API=services/api/src/connection.ts; WRK=services/worker/src/connection.ts
cp $API $N/api.keep; cp $WRK $N/worker.keep
. $N/plantfn.sh
echo "# the review's new breakages against d1b3ccff's tests"
sha256sum $API $WRK services/api/src/connection.test.ts services/worker/src/connection.test.ts tests/src/db/connection.test.ts | sed 's/  / /' | cut -c1-12,65-
plant "B9 the API's onnotice printing all but a NOTICE (the ops scripts' filter)" $API "onnotice: () => undefined" "onnotice: (notice) => { if (notice.severity !== 'NOTICE') console.log(notice.message); }"
plant "B10 the worker's onnotice printing all but a NOTICE" $WRK "onnotice: () => undefined" "onnotice: (notice) => { if (notice.severity !== 'NOTICE') console.log(notice.message); }"
plant "B11 the API's onnotice removed and the session asking only for warnings" $API "    onnotice: () => undefined,
" "    connection: { client_min_messages: 'warning' },
"
plant "B12 the API's onnotice printing a moment later" $API "onnotice: () => undefined" "onnotice: (notice) => void setTimeout(() => console.log(notice.message), 0)"
plant "B13 the API's onnotice printing through a bound console.warn" $API "onnotice: () => undefined" "onnotice: console.warn.bind(console)"
