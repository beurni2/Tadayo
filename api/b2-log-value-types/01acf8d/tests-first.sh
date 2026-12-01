#!/bin/bash
# main's scanner (563a315) with this branch's scanner.test.ts: the new tests, and the existing cases that gain
# a refusal for a value's kind, are expected to fail. Usage: tests-first.sh <scratch worktree of main> <branch checkout>
set -u
W=$1; B=$2
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
cp "$B/tests/src/privacy/scanner.test.ts" "$W/tests/src/privacy/scanner.test.ts"
echo "worktree commit: $(git -C "$W" log -1 --format='%h %s')"
echo "branch commit: $(git -C "$B" log -1 --format='%h %s')"
git -C "$W" diff --stat
for f in tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts; do
  echo "$f (worktree) sha256 $(sha256sum "$W/$f" | cut -d' ' -f1)"
  echo "$f (branch)   sha256 $(sha256sum "$B/$f" | cut -d' ' -f1)"
done
echo "status: $(git -C "$W" status --short | tr '\n' ' ')"
echo
cd "$W/tests" && npx vitest run src/privacy/scanner.test.ts 2>&1
echo "exit $?"
git -C "$W" checkout -q -- tests/src/privacy/scanner.test.ts
echo "restored: $(git -C "$W" status --short | wc -l) changed files"
