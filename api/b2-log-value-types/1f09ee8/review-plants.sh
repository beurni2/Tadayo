#!/bin/bash
# The narrow check of the twentieth commit's own harness and plants (rev/harness.py, rev/plants.py, as it left them),
# run against the twenty-first commit's scanner.test.ts in the scratch worktree. The harness restores the worktree with
# git checkout, so the test is put in a local commit first (never pushed); the worktree is reset to 08f23d8 after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run21
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
git -C "$W" checkout -q --detach 08f23d89f191d50ebc7702ae849976600abb6c5a
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
git -C "$W" -c user.name=scratch -c user.email=scratch@localhost commit -q -m "scratch: the twenty-first commit's scanner.test.ts, for the review's harness" tests/src/privacy/scanner.test.ts
git -C "$W" log -2 --format='scratch: %h %s'
(cd "$W" && sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts)
rm -rf "$R/rev/logs"
(cd "$R/rev" && python3 -I -u harness.py self-import-pinned self-import-unpinned self-import-at-bc971ad self-through-module-pinned data-ts-js-regex data-plain-regex-control tsconfig-extends-split tsconfig-split-control transform-identity-escape transform-identity-name transform-line-continuation transform-hex-escape-control regexp-ctor-i-privacy regex-modifier-privacy regex-literal-i-control nothing-control nothing-control-plantconfig)
git -C "$W" reset -q --hard 08f23d89f191d50ebc7702ae849976600abb6c5a
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
