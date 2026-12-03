#!/bin/bash
# The narrow check of the twenty-fifth commit's own harness and plants (rev/plant.py with rev/spec1.py to rev/spec5.py,
# as it left them but for the folder they name), run against the twenty-sixth commit's scanner.test.ts in the scratch
# worktree at the twenty-fifth commit. plant.py restores each file it plants from its own backup, so the copied test
# stays; the worktree is reset to fe8eb61 after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run26
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach fe8eb61
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$W" && git log -1 --format='scratch: %h %s' && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
(cd "$R/rev" && sha256sum plant.py spec1.py spec2.py spec3.py spec4.py spec5.py)
cd "$R/rev"
for s in spec1 spec2 spec3 spec4 spec5; do
  echo "##### $s.py"
  python3 -I -u plant.py "$R/rev/$s.py"
done
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
