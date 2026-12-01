#!/bin/bash
# The second commit's tests (scanner.test.ts and the new log-lines.test.ts) against the check of the first
# commit (01acf8d) and of main (563a315), in a detached scratch worktree of main. Each run prints the
# scanner.ts it ran, by commit and hash, and every failing test.
# bash tests-first.sh <scratch worktree> <repo with the second commit's files>
set -u
W=$1; R=$2
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
cd "$W" || exit 2
echo "scratch: $(git log -1 --format='%h %s')"
cp "$R/tests/src/privacy/scanner.test.ts" "$R/tests/src/privacy/log-lines.test.ts" tests/src/privacy/
sha256sum tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts
for at in 01acf8d 563a315; do
  git -C "$R" show "$at:tests/src/privacy/scanner.ts" > tests/src/privacy/scanner.ts
  echo
  echo "=== scanner.ts of $at: $(sha256sum tests/src/privacy/scanner.ts | cut -c1-64)"
  (cd tests && npx vitest run src/privacy/scanner.test.ts src/privacy/log-lines.test.ts 2>&1) > /tmp/tf.out
  grep -E '^\s+(×|✓|❯) |Test Files|Tests ' /tmp/tf.out | grep -v '✓'
  grep -E 'AssertionError|TypeError|Error:' /tmp/tf.out | sort | uniq -c | head -20
  echo "--- the problems log-lines.test.ts printed for the API's real lines:"
  grep -E '^\+\s+"line [0-9]+: ' /tmp/tf.out | head -20
done
echo
echo "status: $(git status --short | tr '\n' ' ')"
