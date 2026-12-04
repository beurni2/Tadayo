#!/bin/bash
# The round-2 check's new breakages (B14 to B17) against the second commit's (19ac1bcd) database test, put in place by hand.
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
echo "# the round-2 check's new breakages against 19ac1bcd's tests"
sha256sum $API $WRK services/api/src/connection.test.ts services/worker/src/connection.test.ts tests/src/db/connection.test.ts | sed 's/  / /' | cut -c1-12,65-
plant "B14 the API's onnotice console.dir" $API "onnotice: () => undefined" "onnotice: (notice) => console.dir(notice)"
plant "B15 the worker's onnotice console.dir" $WRK "onnotice: () => undefined" "onnotice: (notice) => console.dir(notice)"
plant "B16 the API's onnotice console.dirxml" $API "onnotice: () => undefined" "onnotice: (notice) => console.dirxml(notice.message)"
plant "B17 the API's onnotice a bound console.dir" $API "onnotice: () => undefined" "onnotice: console.dir.bind(console)"
