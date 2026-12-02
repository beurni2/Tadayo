#!/bin/bash
# The narrow check of bc971ad's plants, against the twentieth commit's scanner.test.ts.
P=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/plants
TEL='{"level":50,"time":1,"err":{"type":"Fault","code":"tel_14155550123"},"msg":"request failed"}'
for n in control transform-spaced ext-data ext-JS ext-es6 ext-jsm ext-mjs.bak regex-escape-name regex-noescape-name self-const self-meta-url self-paren self-as pkg-split type-default; do echo "=== $n"; bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run20/plant20.sh $P/$n.sh; done
echo "=== transform-privacy"; bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run20/plant20.sh $P/transform-privacy.sh "" ../vitest.copy.config.ts
echo "=== regex-escape-plugin"; bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run20/plant20.sh $P/regex-escape-plugin.sh "$TEL"
echo "=== regex-plain-plugin"; bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run20/plant20.sh $P/regex-plain-plugin.sh "$TEL"
echo "=== regex-escape-privacy"; bash /tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run20/plant20.sh $P/regex-escape-privacy.sh "$TEL" ../vitest.copy.config.ts
