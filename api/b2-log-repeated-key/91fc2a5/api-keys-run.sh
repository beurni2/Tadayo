#!/bin/bash
SP=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad
export PATH=/opt/nvm/versions/node/v26.13.0/bin:$PATH
. $SP/dbenv.sh
cd /home/user/tadayo-p9break
bash $SP/s4/pgci.sh
python3 tools/ci/ci_steps.py db-bootstrap > $SP/p9/r1/db-bootstrap-keys.log 2>&1 || { echo bootstrap failed; exit 1; }
bash $SP/p9/r1/api-mistake-keys.sh /home/user/tadayo-p9break $SP
