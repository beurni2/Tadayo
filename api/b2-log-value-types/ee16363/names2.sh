#!/bin/bash
# The names plants run again, after all.sh, with names-plants.py as published: its first run (in runs.sh) read a plant
# whose probe failed as one that passed, and ran the isolate plant in an order that left it inert. Before (the scratch
# worktree at the fifteenth commit, dd3bd60) and after (the sixteenth commit's three files copied in); each leaves the
# worktree as it found it.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run16
W=/home/user/tadayo-vtbreak
M=/home/user/Tadayo
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
until grep -q all-done "$R/all.out"; do sleep 20; done
reset() { git -C "$W" checkout -q -- tests/src/privacy/ tests/src/temporal-equality.ts packages/domain/src/; git -C "$W" status --short; }
reset
python3 -I "$R/names-plants.py" "$W" > "$R/names-plants-before.log" 2>&1; reset
cp "$M/tests/src/privacy/scanner.ts" "$M/tests/src/privacy/scanner.test.ts" "$M/tests/src/privacy/log-lines.test.ts" "$W/tests/src/privacy/"
python3 -I "$R/names-plants.py" "$W" > "$R/names-plants.log" 2>&1; reset
echo names-done
