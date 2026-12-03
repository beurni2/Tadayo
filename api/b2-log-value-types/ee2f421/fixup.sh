#!/bin/bash
# After all.sh: the twenty-seventh commit's two changes that widen nothing held, on the commit before, to what that
# commit does (each fails the names test alone there), so names-plants-before.log is run again; review-plants.sh run
# again, removing what a run writes under tests/ after each spec (the review's own plant.py leaves vitest's results under
# tests/src/vitest/ after its cacheDir plant); and dump.sh, the code checks and two-place.sh run again in the clean
# worktree.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run28
W=/home/user/tadayo-vtbreak
cd "$R"
rm -rf "$W/tests/src/vitest"
git -C "$W" checkout -q --detach 982f023 && git -C "$W" checkout -q -- . && echo "worktree: $(git -C "$W" status --short | tr '\n' ' ')"
NAMES_PLANTS_AT=before python3 -I "$R/names-plants.py" "$W" > "$R/names-plants-before.log" 2>&1
git -C "$W" checkout -q -- tests/src/privacy/ tests/src/temporal-equality.ts packages/domain/src/
bash review-plants.sh > review-plants.log 2>&1
bash dump.sh > dump.log 2>&1
{ sha256sum made-codes.json near-codes.json; python3 -I near-check.py; } > near-check.log 2>&1
{ sha256sum made-codes.json near-codes.json; python3 -I margin.py; } > margin.log 2>&1
bash two-place.sh /home/user/tadayo-vtbreak /home/user/Tadayo > two-place.log 2>&1
echo "worktree after: $(git -C "$W" log -1 --format=%h) $(git -C "$W" status --short | tr '\n' ' ')"
echo fixup-done
