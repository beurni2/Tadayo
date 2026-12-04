#!/bin/bash
# The narrow check of the thirtieth commit's own harness and plants (rev/myplants.py, then again with rev/extra1.py,
# rev/extra2.py and rev/extra4.py as MYPLANTS_EXTRA, as it left them; extra3.py, its debugging copy of extra2.py, aside),
# run against the thirty-first commit's scanner.test.ts in the scratch worktree at the thirtieth commit. myplants.py
# restores each file it plants and checks its hash; the worktree is reset to 971ad621 after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run31
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach 971ad621
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$W" && git log -1 --format='scratch: %h %s' && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
(cd "$R/rev" && sha256sum myplants.py extra1.py extra2.py extra4.py)
cd "$R/rev"
echo "##### myplants.py"
python3 -I -u myplants.py "$W"
for s in extra1 extra2 extra4; do
  echo "##### myplants.py with $s.py"
  MYPLANTS_EXTRA="$R/rev/$s.py" python3 -I -u myplants.py "$W"
done
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
