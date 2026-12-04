#!/bin/bash
set -u
R=/home/user/tadayo-apnskey; F=services/worker/src/apns.ts; D=$(dirname "$0")
cd $R; KEEP=$(sha256sum $F | cut -c1-64)
for P in P1 P7 P11; do
  echo "## $P"; python3 -I $D/plant.py $F $P && grep -n "const SPACES" $F | od -c | grep -c "342\|302" | sed 's/^/non-ascii lines in planted SPACES: /'
  (cd services/worker && npx vitest run --fsModuleCache=false src/apns.test.ts src/start.test.ts 2>&1) | grep -E "×|Tests |Test Files"
  git checkout -- $F; [ "$(sha256sum $F | cut -c1-64)" = "$KEEP" ] && echo "restored OK" || echo "RESTORE MISMATCH"
done
