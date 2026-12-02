#!/bin/bash
# The twenty-first commit's runs, resumed after a container restart (all.sh had finished the tests first and the names plants before): runs.sh, dump.sh and the code checks, two-place.sh, then Postgres remade like ci's and one whole privacy run.
set -u
cd /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run21
bash runs-resume.sh > runs-resume.out 2>&1
bash dump.sh > dump.log 2>&1
{ sha256sum made-codes.json near-codes.json; python3 -I near-check.py; } > near-check.log 2>&1
{ sha256sum made-codes.json near-codes.json; python3 -I margin.py; } > margin.log 2>&1
bash two-place.sh /home/user/tadayo-vtbreak /home/user/Tadayo > two-place.log 2>&1
python3 -I codes-check.py > codes-check.log 2>&1
bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/s4/pgci.sh > pg.log 2>&1
(cd /home/user/Tadayo && . /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/dbenv.sh && export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH && python3 tools/ci/ci_steps.py db-bootstrap >> /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run21/pg.log 2>&1)
bash privacy.sh > privacy.log 2>&1
echo all-done
