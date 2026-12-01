#!/bin/bash
# One whole local privacy run of the round-1 fix in /home/user/Tadayo, on a fresh Postgres 16 made like ci's.
SP=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
. $SP/dbenv.sh
cd /home/user/Tadayo
bash $SP/s4/pgci.sh
python3 tools/ci/ci_steps.py db-bootstrap > $SP/p9/r1/db-bootstrap.log 2>&1 || { echo bootstrap failed; exit 1; }
date -u +%H:%M
git rev-parse --short HEAD
git diff --stat
git diff | sha256sum
python3 tools/ci/ci_steps.py privacy 2>&1 | grep -v "^ *✓" 
echo "exit ${PIPESTATUS[0]}"
