#!/bin/bash
# The twelfth commit's 20,000 codes made at random, dumped from a copy of its scanner.test.ts in the scratch worktree
# (one line added to write them out, the test run alone), then checked against every real code (near-check.py) and
# against the review's 27 planted mistakes (margin.py). The worktree is restored after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run12
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
sha256sum "$W/tests/src/privacy/scanner.test.ts"
python3 -I - "$W/tests/src/privacy/scanner.test.ts" "$R/made-codes.json" <<'PY'
import sys
p, out = sys.argv[1:3]
s = open(p).read()
a = 'import { readdirSync, readFileSync } from "node:fs";'
b = '    // The rule holds of every code made, and the codes reach every kind of seed.'
assert s.count(a) == 1 and s.count(b) == 1
s = s.replace(a, 'import { readdirSync, readFileSync, writeFileSync } from "node:fs";')
s = s.replace(b, f'    writeFileSync({out!r}, JSON.stringify([...made.entries()]));\n' + b)
open(p, 'w').write(s)
PY
(cd "$W/tests" && npx vitest run src/privacy/scanner.test.ts -t "refuses every code holding" 2>&1 | grep -E "Tests ")
git -C "$W" checkout -q -- tests/src/privacy/
echo "status: $(git -C "$W" status --short | tr '\n' ' ')"
cd "$R" && sha256sum made-codes.json && python3 -I near-check.py && python3 -I margin.py
