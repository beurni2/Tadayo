#!/bin/bash
# The narrow check of the twenty-ninth commit's own harness and plants (rev/plant.py with rev/base.py and rev/a1.py to
# rev/a10.py, rev/a1c.py and rev/a2find.py, as it left them but for the folder they name), run against the thirtieth commit's scanner.test.ts in
# the scratch worktree at the twenty-ninth commit. plant.py restores each file it plants from its own backup, so the
# copied test stays; what a run writes under tests/ is removed after each spec; the worktree is reset to 663bdee after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach 663bdee
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$W" && git log -1 --format='scratch: %h %s' && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
(cd "$R/rev" && sha256sum plant.py base.py a1.py a1c.py a2.py a2find.py a3.py a4.py a5.py a6.py a7.py a8.py a9.py a10.py)
cd "$R/rev"
for s in a1 a1c a2 a2find a3 a4 a5 a6 a7 a8 a9 a10; do
  echo "##### $s.py"
  python3 -I -u plant.py "$R/rev/$s.py"
  # What a run writes under tests/, removed after each.
  if [ -e "$W/tests/src/vitest" ]; then echo "removed tests/src/vitest/"; rm -rf "$W/tests/src/vitest"; fi
done
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
