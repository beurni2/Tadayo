#!/bin/bash
# The names plants on the thirtieth commit's tests, run again after all.sh: the first run (by runs.sh) held two changes
# that widen nothing (binding-name-comment, binding-name-string) to the twenty-ninth commit's tests, a slip in
# names-plants.py's expectations, now fixed. The worktree is at the thirtieth commit, as runs.sh leaves it.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run31
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
until grep -q all-done "$R/all.out" 2>/dev/null; do sleep 30; done
git -C "$W" checkout -q --detach 971ad621
git -C "$W" checkout -q -- .
echo "worktree: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
mv "$R/names-plants-before.log" "$R/names-plants-before-first.log"
NAMES_PLANTS_AT=before python3 -I "$R/names-plants.py" "$W" > "$R/names-plants-before.log" 2>&1
git -C "$W" checkout -q -- tests/src/privacy/ tests/src/temporal-equality.ts packages/domain/src/
echo "after: $(git -C "$W" status --short | tr '\n' ' ')"
echo rerun-done
