#!/bin/bash
# The twenty-second commit's runs, resumed after a container restart (runs.sh had finished the tests first and the names
# plants before: tests-first.log and names-plants-before.log are its), in the scratch worktree at the twenty-first commit,
# 1f09ee8, restored and with this commit's files copied in, one after another: the names plants after, the planted
# mistakes and the API's mistakes, and five runs of the two test files. Each leaves the worktree as it found it.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run22
W=/home/user/tadayo-vtbreak
M=/home/user/Tadayo
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
reset() { git -C "$W" checkout -q -- tests/src/privacy/ tests/src/temporal-equality.ts packages/domain/src/; git -C "$W" status --short; }
cp "$M/tests/src/privacy/scanner.ts" "$M/tests/src/privacy/scanner.test.ts" "$M/tests/src/privacy/log-lines.test.ts" "$W/tests/src/privacy/"
python3 -I "$R/names-plants.py" "$W" > "$R/names-plants.log" 2>&1
python3 -I "$R/breakages.py" "$W" after > "$R/breakages.log" 2>&1
python3 -I "$R/api-mistakes.py" "$W" after > "$R/api-mistakes.log" 2>&1
{ git -C "$W" log -1 --format='scratch: %h %s'; (cd "$W" && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
  for i in 1 2 3 4 5; do (cd "$W/tests" && npx vitest run src/privacy/scanner.test.ts src/privacy/log-lines.test.ts 2>&1 | grep -E "Tests |Test Files"); done; } > "$R/five-runs.log" 2>&1
reset
echo done
