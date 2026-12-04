#!/bin/bash
# The narrow check of the thirty-first commit's own harness and plants (rev/rev.py, then again with rev/extra1.py,
# rev/extra2.py and rev/extra3.py as REV_EXTRA, as it left them), run against the thirty-second commit's scanner.test.ts
# in the scratch worktree at the thirty-first commit. rev.py restores each file it plants and checks its hash; the
# worktree is reset to cce0a39b after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run32
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach cce0a39b
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$W" && git log -1 --format='scratch: %h %s' && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
(cd "$R/rev" && sha256sum rev.py extra1.py extra2.py extra3.py)
cd "$R/rev"
echo "##### rev.py"
python3 -I -u rev.py "$W"
for s in extra1 extra2 extra3; do
  echo "##### rev.py with $s.py"
  REV_EXTRA="$R/rev/$s.py" python3 -I -u rev.py "$W"
done
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
