#!/bin/bash
# The narrow check of the twenty-first commit's own harness and plants (rev/harness.py, rev/plants.py, rev/ev/pins.mjs,
# as it left them), run against the twenty-second commit's scanner.test.ts in the scratch worktree. The harness restores
# the worktree with git checkout, so the test is put in a local commit first (never pushed); the worktree is reset to
# 1f09ee8 after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run22
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach 1f09ee8dc2a0934d0141ca1d7c77e07b06e5e2ad
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
git -C "$W" -c user.name=scratch -c user.email=scratch@localhost commit -q -m "scratch: the twenty-second commit's scanner.test.ts, for the review's harness" tests/src/privacy/scanner.test.ts
git -C "$W" log -2 --format='scratch: %h %s'
(cd "$W" && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
rm -rf "$R/rev/logs"
(cd "$R/rev" && python3 -I -u harness.py nothing-control cjs-exports-self cjs-module-exports-self ssr-exports-self ssr-dynamic-import-self self-through-tests-built-path pkg-main-escape tsconfig-baseurl-split tsconfig-configdir-split tsconfig-split-control regexp-const-pattern-i regexp-alias-i regexp-ctor-i-control type-default-named)
git -C "$W" reset -q --hard 1f09ee8dc2a0934d0141ca1d7c77e07b06e5e2ad
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
