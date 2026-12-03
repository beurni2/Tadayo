#!/bin/bash
# The narrow check of the twenty-second commit's own harness and plants (rev/harness.py, rev/plants22.py,
# rev/plants22b.py, rev/ev/pins.mjs, as it left them), run against the twenty-third commit's scanner.test.ts in the
# scratch worktree. The harness restores the worktree with git checkout, so the test is put in a local commit first
# (never pushed); the worktree is reset to 8f9ed3d after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run23
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach 8f9ed3d68060408af7922ecc2e0c273c49e64978
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
git -C "$W" -c user.name=scratch -c user.email=scratch@localhost commit -q -m "scratch: the twenty-third commit's scanner.test.ts, for the review's harness" tests/src/privacy/scanner.test.ts
git -C "$W" log -2 --format='scratch: %h %s'
(cd "$W" && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
rm -rf "$R/rev/logs"
(cd "$R/rev" && PLANTS=plants22b.py python3 -I -u harness.py nothing-control this-tag-self this-tag-namespace2 top-this-worker operations-load tsconfig-ts-control tsconfig-js-split tsconfig-js-split-ext tsconfig-backslash-split tsconfig-absolute-split tsconfig-dotdot-split pkg-imports-ts-control pkg-imports-js-split pkg-imports-dotdot-split)
git -C "$W" reset -q --hard 8f9ed3d68060408af7922ecc2e0c273c49e64978
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
