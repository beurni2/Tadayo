exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run25/rev/spec-pct.py").read().split("def pkg(")[0])
W = WIDEN.replace('"#x"', '"file://' + WT + '/tests/src/privacy/sc%61nner.ts"')
PLANTS = {
  "pct-direct-import": {"new": {"tests/src/privacy/widen.ts": W}, "edit": {LL: lambda t: BY_NAME + t}},
  "pct-direct-import+probe": {"new": {"tests/src/privacy/widen.ts": W}, "edit": {LL: lambda t: BY_NAME + t + PROBE}},
}
