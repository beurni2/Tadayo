#!/bin/bash
# Plants one mistake at a time in the review worktree's connection files, runs the three test files, restores.
set -u
cd /home/user/review186
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
export DATABASE_URL="postgresql://tadayo_app:tadayo-app-ci-only@localhost:5432/postgres"
export DATABASE_ADMIN_URL="postgresql://supabase_admin:postgres@localhost:5432/postgres"
API=services/api/src/connection.ts; WRK=services/worker/src/connection.ts
unit() { (cd services/api && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
wunit() { (cd services/worker && npx vitest run --fsModuleCache=false src/connection.test.ts 2>&1); }
db() { (cd tests && npx vitest run --config vitest.db.config.ts --fsModuleCache=false src/db/connection.test.ts 2>&1); }
plant() { # name file old new [old new ...]
  local name=$1; shift
  python3 -I - "$@" <<'PY'
import sys
p, *pairs = sys.argv[1:]
s = open(p).read()
for old, new in zip(pairs[::2], pairs[1::2]):
    assert s.count(old) == 1, (p, old, s.count(old)); s = s.replace(old, new)
open(p, "w").write(s)
PY
  echo "## $name"
  echo -n "  api unit: "; unit | grep -E "Tests " | tr -s ' '
  echo -n "  wrk unit: "; wunit | grep -E "Tests " | tr -s ' '
  local out; out=$(db)
  echo -n "  db:       "; echo "$out" | grep -E "Tests " | tr -s ' '
  echo "$out" | grep -E "×" | sed 's/^/    /'
  git checkout -- $API $WRK
  git diff --quiet -- $API $WRK && echo "  restored"
}
O="onnotice: () => undefined"
plant "M1 API: prints WARNING-and-above only (as migrate-cli/noticeLine do)" $API "$O" 'onnotice: (notice) => { if (notice.severity !== "NOTICE") console.log(notice.message); }'
plant "M2 worker: prints WARNING-and-above only" $WRK "$O" 'onnotice: (notice) => { if (notice.severity !== "NOTICE") console.log(notice.message); }'
plant "M3 API: console.info" $API "$O" 'onnotice: (notice) => console.info(notice.message)'
plant "M4 API: console.warn bound" $API "$O" 'onnotice: console.warn.bind(console)'
plant "M5 API: process.stdout.write" $API "$O" 'onnotice: (notice) => void process.stdout.write(String(notice.message))'
plant "M6 API: alias of console.log taken at module load" $API "export function connect" 'const print = console.log;
export function connect' "$O" 'onnotice: (notice) => print(notice.message)'
plant "M7 API: printed only when LOG_LEVEL is debug" $API "$O" 'onnotice: process.env["LOG_LEVEL"] === "debug" ? console.log : () => undefined'
plant "M8 API: fs.writeSync to fd 1 (as pino/sonic-boom writes)" $API 'import postgres from "postgres";' 'import postgres from "postgres";
import { writeSync } from "node:fs";' "$O" 'onnotice: (notice) => void writeSync(1, `${String(notice.message)}\n`)'
plant "M9 API: printed on the next tick" $API "$O" 'onnotice: (notice) => void setTimeout(() => console.log(notice.message), 0)'
plant "M10 API: process.emitWarning" $API "$O" 'onnotice: (notice) => process.emitWarning(String(notice.message))'
plant "M11 API: debug option on (query and parameters enumerable on errors)" $API "$O" "$O,
    debug: true"
plant "M12 API: begin wrapper runs the body on a fresh unwrapped client" $API '    onnotice: () => undefined,
    ...transportOptions(url),
  });' '    onnotice: () => undefined,
    ...transportOptions(url),
  });
  const raw = postgres(url, { max: 1, types: { instant: INSTANT_TYPE }, ...transportOptions(url) });
  void raw;'
