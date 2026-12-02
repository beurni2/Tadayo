#!/bin/bash
# The eighteenth commit's tests (scanner.test.ts and log-lines.test.ts) against the check of the seventeenth
# commit (4e6e503) and of main (563a315), in the detached scratch worktree. Each run prints the
# scanner.ts it ran, by commit and hash, and every failing test.
# bash tests-first.sh <scratch worktree> <repo with the eighteenth commit's files>
set -u
OUT=$(mktemp)
W=$1; R=$2
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
cd "$W" || exit 2
echo "scratch: $(git log -1 --format='%h %s')"
cp "$R/tests/src/privacy/scanner.test.ts" "$R/tests/src/privacy/log-lines.test.ts" tests/src/privacy/
sha256sum tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts
for at in 4e6e503 563a315; do
  git -C "$R" show "$at:tests/src/privacy/scanner.ts" > tests/src/privacy/scanner.ts
  echo
  echo "=== scanner.ts of $at: $(sha256sum tests/src/privacy/scanner.ts | cut -c1-64)"
  (cd tests && npx vitest run src/privacy/scanner.test.ts src/privacy/log-lines.test.ts 2>&1) > "$OUT"
  grep -E '^\s+(×|✓|❯) |Test Files|Tests ' "$OUT" | grep -v '✓'
  grep -E 'AssertionError|TypeError|Error:' "$OUT" | sort | uniq -c | head -20
  echo "--- the problems log-lines.test.ts printed for the API's real lines:"
  grep -E '^\+\s+"line [0-9]+: ' "$OUT" | head -20
done
echo
echo "status: $(git status --short | tr '\n' ' ')"
