#!/bin/bash
# One whole local privacy run of this branch's code: Postgres 16 made like ci's (pgci.sh, then db-bootstrap).
# The header holds the time, the commit, the diff's stat and hash, and the two files' hashes.
cd /home/user/Tadayo
. /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/dbenv.sh
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
date -u +%H:%M
git log -1 --format=%h
git diff --stat -- tests
git diff -- tests | sha256sum
sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts
python3 tools/ci/ci_steps.py privacy 2>&1
echo "exit $?"
date -u +%H:%M
