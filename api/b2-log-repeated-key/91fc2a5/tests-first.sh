#!/bin/bash
# The round-1 tests, final form, on the scanners before the fix: the keys test on 9b5cddb's scanner, the
# repeated-key test on main's (3da962a). Run in the scratch worktree of main; restores the round-1 scanner after.
SP=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
W=/home/user/tadayo-p9break
F=$W/tests/src/privacy/scanner.ts
cp $F $SP/p9/r1/scanner.r1.ts
run() { # $1 = commit for scanner.ts, $2 = test name filter, $3 = log
  git -C $W show $1:tests/src/privacy/scanner.ts > $F
  { echo "test \"$2\" on $1's scanner.ts with the round-1 test file"; git -C $W rev-parse --short HEAD
    (cd $W && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts)
    (cd $W/tests && npx vitest run src/privacy/scanner.test.ts -t "$2" 2>&1); echo "exit $?"; } > $3
}
run 9b5cddb "reads a key below a line's top level" $SP/p9/r1/keys-first.log
run 3da962a "writes a key twice in one object" $SP/p9/r1/tests-first.log
cp $SP/p9/r1/scanner.r1.ts $F
sha256sum $F /home/user/Tadayo/tests/src/privacy/scanner.ts
