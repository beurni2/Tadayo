#!/bin/bash
# The twenty-seventh commit's codes, dumped from a copy of its scanner.test.ts in the scratch worktree (two lines added to
# write them out, the two tests run alone): the 20,000 made at random (made-codes.json) and those the refused-values
# test makes around the four codes with its count of lines (near-codes.json). Then checked against every real code
# (near-check.py) and against the planted mistakes of both reviews (margin.py). The worktree is restored after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run27
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
sha256sum "$W/tests/src/privacy/scanner.test.ts"
python3 -I - "$W/tests/src/privacy/scanner.test.ts" "$R/made-codes.json" "$R/near-codes.json" <<'PY'
import sys
p, out, near = sys.argv[1:4]
s = open(p).read()
a = 'import { readdirSync, readFileSync } from "node:fs";'
b = '    // The codes reach every seed, and the check refuses each.'
c = '    // The key each refusal for a kind names; the words of each are pinned below.'
assert s.count(a) == 1 and s.count(b) == 1 and s.count(c) == 1
s = s.replace(a, 'import { readdirSync, readFileSync, writeFileSync } from "node:fs";')
s = s.replace(b, f'    writeFileSync({out!r}, JSON.stringify([...made.entries()]));\n' + b)
s = s.replace(c, f'    writeFileSync({near!r}, JSON.stringify({{ near: [...nearLong.entries()], lines: refused.length, names: new Set(refused.map(([what]) => what)).size }}));\n' + c)
open(p, 'w').write(s)
PY
(cd "$W/tests" && npx vitest run --fsModuleCache=false src/privacy/scanner.test.ts -t "refuses codes made at random|refuses a value of a kind" 2>&1 | grep -E "Tests ")
git -C "$W" checkout -q -- tests/src/privacy/
echo "status: $(git -C "$W" status --short | tr '\n' ' ')"
cd "$R" && sha256sum made-codes.json near-codes.json && python3 -I -c "
import json; d = json.load(open('near-codes.json')); print(len(d['near']), 'codes made around the four;', d['lines'], 'lines in the refused-values test;', d['names'], 'distinct names')"
