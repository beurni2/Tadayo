#!/bin/bash
# One whole local privacy run of the twenty-seventh commit's files: Postgres 16 made like ci's (pgci.sh, then db-bootstrap).
# The header holds the time, the commit, the tree's changes and the three files' hashes. vitest's file module cache is
# removed first, as ci's run starts without one.
cd /home/user/Tadayo
export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH
date -u +%H:%M
git log -1 --format=%h
git status --short -- tests
sha256sum tests/src/privacy/scanner.ts tests/src/privacy/scanner.test.ts tests/src/privacy/log-lines.test.ts
rm -rf node_modules/.vitest-cache && echo "vitest's file module cache removed"
python3 tools/ci/ci_steps.py privacy 2>&1
echo "exit $?"
date -u +%H:%M
