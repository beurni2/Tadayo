#!/bin/bash
# The narrow check of the twenty-third commit's own plants and harness (rev/names-plants-wt2.py, which runs
# rev/myplants2.py, with rev/pins.mjs, as it left them: the evidence's names-plants.py with --fsModuleCache=false added
# and its plants appended), run against the twenty-fourth commit's scanner.test.ts in the scratch worktree at the
# twenty-third commit. The harness restores each file it plants from its own backup, so the copied test stays; the
# worktree is reset to a69ea1e after.
set -u
R=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run24
W=/home/user/tadayo-vtbreak
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
git -C "$W" checkout -q --detach a69ea1e0eef5e06d0764a0103247b658215c2a36
cp /home/user/Tadayo/tests/src/privacy/scanner.test.ts "$W/tests/src/privacy/"
(cd "$R/rev" && sha256sum names-plants-wt2.py myplants2.py pins.mjs)
(cd "$R/rev" && python3 -I -u names-plants-wt2.py "$W" control \
  r23-pkg-fill-dotdot r23-tsc-fill-dotdot r23-pkg-fill-dotdot-js r23-pkg-jsx r23-tsc-jsx r23-pkg-trailing-slash \
  r23-tsc-trailing-slash r23-pkg-empty-query r23-pkg-file-url r23-tsc-proc-cwd r23-ctor-worker r23-tsc-fill-dotdot-db \
  r23-pkg-fill-dotdot-db r23-config-extensions r23-pkg-backslash-segment r23-tsc-backslash-segment tsconfig-backslash-split \
  r23-needles-method r23-class-static-block)
git -C "$W" checkout -q -- .
echo "after: $(git -C "$W" log -1 --format=%h) status: $(git -C "$W" status --short | tr '\n' ' ')"
find "$W/tests" -path "$W/tests/node_modules" -prune -o -type d -empty -print
