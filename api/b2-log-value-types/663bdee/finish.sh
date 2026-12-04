#!/bin/bash
# all.sh's last two steps again: the container restarted during its privacy run (after pg.log and db-bootstrap), so
# Postgres is remade like ci's and the one whole privacy run is made again.
set -u
cd /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29
bash pgci.sh > pg.log 2>&1
(cd /home/user/Tadayo && export PATH=/opt/nvm/versions/node/v26.13.1/bin:$PATH && python3 tools/ci/ci_steps.py db-bootstrap >> /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run29/pg.log 2>&1)
bash privacy.sh > privacy.log 2>&1
echo finish-done
