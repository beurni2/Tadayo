#!/bin/bash
# The notices fix's runs: the tests first on main's connection.ts, then after, five times, then the breakages.
# OUT names the folder the logs go to (this script's own by default).
# Run from the repository root with Node 26.13.1 on PATH and the local Postgres bootstrapped (ci_steps db-bootstrap).
set -u
N=${OUT:-$(dirname "$0")}
export DATABASE_URL="postgresql://tadayo_app:tadayo-app-ci-only@localhost:5432/postgres"
export DATABASE_ADMIN_URL="postgresql://supabase_admin:postgres@localhost:5432/postgres"
unit() { (cd services/api && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
wunit() { (cd services/worker && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
db() { (cd tests && npx vitest run --config vitest.db.config.ts --fsModuleCache=false src/db/connection.test.ts 2>&1); }
hashes() { sha256sum services/api/src/connection.ts services/worker/src/connection.ts services/api/src/connection.test.ts services/worker/src/connection.test.ts tests/src/db/connection.test.ts | sed 's/  / /' | cut -c1-12,65-; }
API=services/api/src/connection.ts; WRK=services/worker/src/connection.ts
cp $API $N/api.keep; cp $WRK $N/worker.keep
{
  echo "# tests first: main's $API ($(git rev-parse --short origin/main)) with this branch's tests"; git show origin/main:$API > $API; hashes
  unit | grep -E "✓|×|Tests "; db | grep -E "✓|×|Tests "
  cp $N/api.keep $API
} > $N/tests-first.log
{
  echo "# after: this branch's files, five runs"; hashes
  for i in 1 2 3 4 5; do echo "## run $i"; unit | grep -E "Tests "; wunit | grep -E "Tests "; db | grep -E "Tests "; done
} > $N/after.log
plant() { # name file old new
  python3 -I - "$2" "$3" "$4" <<'PY'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read(); assert s.count(old) == 1, (p, s.count(old)); open(p, "w").write(s.replace(old, new))
PY
  echo "## $1"; unit | grep -E "×|Tests "; wunit | grep -E "×|Tests "; db | grep -E "×|Tests "
  cp $N/api.keep $API; cp $N/worker.keep $WRK
  sha256sum -c <(cd $N && sha256sum api.keep worker.keep | sed "s#api.keep#$API#; s#worker.keep#$WRK#") | tr '\n' ' '; echo
}
{
  echo "# breakages: each planted alone, then the files restored and their hashes checked"; hashes
  plant "B1 the API's onnotice removed" $API "    onnotice: () => undefined,
" ""
  plant "B2 the API's onnotice console.log" $API "onnotice: () => undefined" "onnotice: console.log"
  plant "B3 the API's onnotice console.error" $API "onnotice: () => undefined" "onnotice: (notice) => console.error(notice)"
  plant "B4 the API's onnotice set before the spread, then undefined by it" $API "    ...transportOptions(url),
  });" "    ...transportOptions(url),
    ...{ onnotice: undefined },
  });"
  plant "B5 the worker's onnotice removed" $WRK "    onnotice: () => undefined,
" ""
  plant "B6 the worker's onnotice console.warn" $WRK "onnotice: () => undefined" "onnotice: (notice) => console.warn(notice)"
  plant "B7 the worker's onnotice console.log" $WRK "onnotice: () => undefined" "onnotice: console.log"
  plant "B8 the API's onnotice writing to stderr" $API "onnotice: () => undefined" "onnotice: (notice) => void process.stderr.write(String(notice.message))"
  plant "B9 the API's onnotice printing all but a NOTICE (the ops scripts' filter)" $API "onnotice: () => undefined" "onnotice: (notice) => { if (notice.severity !== 'NOTICE') console.log(notice.message); }"
  plant "B10 the worker's onnotice printing all but a NOTICE" $WRK "onnotice: () => undefined" "onnotice: (notice) => { if (notice.severity !== 'NOTICE') console.log(notice.message); }"
  plant "B11 the API's onnotice removed and the session asking only for warnings" $API "    onnotice: () => undefined,
" "    connection: { client_min_messages: 'warning' },
"
  plant "B12 the API's onnotice printing a moment later" $API "onnotice: () => undefined" "onnotice: (notice) => void setTimeout(() => console.log(notice.message), 0)"
  plant "B13 the API's onnotice printing through a bound console.warn" $API "onnotice: () => undefined" "onnotice: console.warn.bind(console)"
  plant "B14 the API's onnotice console.dir" $API "onnotice: () => undefined" "onnotice: (notice) => console.dir(notice)"
  plant "B15 the worker's onnotice console.dir" $WRK "onnotice: () => undefined" "onnotice: (notice) => console.dir(notice)"
  plant "B16 the API's onnotice console.dirxml" $API "onnotice: () => undefined" "onnotice: (notice) => console.dirxml(notice.message)"
  plant "B17 the API's onnotice a bound console.dir" $API "onnotice: () => undefined" "onnotice: console.dir.bind(console)"
  plant "B18 the API's onnotice the ops scripts' exact filter (noticeLine)" $API "onnotice: () => undefined" "onnotice: (notice) => { if (!['NOTICE', 'DEBUG', 'LOG'].includes(String(notice.severity))) console.log(notice.message); }"
  plant "B19 the API's onnotice console.count of the message" $API "onnotice: () => undefined" "onnotice: (notice) => void console.count(String(notice.message))"
  plant "B20 the API's onnotice console.time and console.timeLog with the message" $API "onnotice: () => undefined" "onnotice: (notice) => { console.time('n'); console.timeLog('n', notice.message); }"
} > $N/breakages.log
