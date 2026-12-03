#!/bin/bash
# The narrow check of the twenty-fourth commit's own harness and plants (rev/plant.py with rev/spec-deco-sc.py,
# rev/spec-pct.py and rev/spec-pct2.py, with pins.mjs and st-a69.ts, as it left them but for the folder they name),
# run against the twenty-fifth commit's scanner.test.ts in the scratch worktree at the twenty-fourth commit. Its
# decorator plant named for 44fa0d6 runs on the test copied in; its a69ea1e ones ran at the twenty-fourth commit's
# check and aren't run again. plant.py restores each file it plants from its own backup, so the copied test stays;
# the worktree is reset to 44fa0d6 after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run25
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach 44fa0d60de5f4b4ff653fe1736a52701c74c788f
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$W" && git log -1 --format='scratch: %h %s' && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
(cd "$R/rev" && sha256sum plant.py spec-deco-sc.py spec-pct.py spec-pct2.py pins.mjs st-a69.ts)
cd "$R/rev"
python3 -I -u plant.py "$R/rev/spec-deco-sc.py" decorator-this-44fa0d6 decorator-this-44fa0d6+probe
python3 -I -u plant.py "$R/rev/spec-pct.py"
python3 -I -u plant.py "$R/rev/spec-pct2.py"
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
