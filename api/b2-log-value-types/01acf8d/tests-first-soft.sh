#!/bin/bash
# The new kinds test on main's scanner with each refused case's check made soft (expect.soft), so the log shows
# every case's outcome, not only the first failure. A scratch copy only; the committed test is unchanged.
# Usage: tests-first-soft.sh <scratch worktree of main> <branch checkout>
set -u
W=$1; B=$2
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
T=tests/src/privacy/scanner.test.ts
sed 's/for (const \[what, fields, keys\] of refused) expect(named(fields), what)/for (const [what, fields, keys] of refused) expect.soft(named(fields), what)/' "$B/$T" > "$W/$T"
echo "worktree commit: $(git -C "$W" log -1 --format='%h %s')"
echo "branch commit: $(git -C "$B" log -1 --format='%h %s')"
echo "$T (branch) sha256 $(sha256sum "$B/$T" | cut -d' ' -f1)"
echo "soft lines changed against the branch's: $(diff "$B/$T" "$W/$T" | grep -c '^>')"
echo "tests/src/privacy/scanner.ts (worktree) sha256 $(sha256sum "$W/tests/src/privacy/scanner.ts" | cut -d' ' -f1)"
echo
cd "$W/tests" && npx vitest run src/privacy/scanner.test.ts -t "refuses a value of a kind" 2>&1
echo "exit $?"
git -C "$W" checkout -q -- "$T"
echo "restored: $(git -C "$W" status --short | wc -l) changed files"
