exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/a3.py").read())
PLANTS = {}
PLANTS["harness-binding-armed-typecheck"] = {"edit": {H: edit}, "show": r".", "cmd": ["sh", "-c", "npx tsc -p tsconfig.json --noEmit 2>&1 | tail -5; echo TSC_RC=$?; cd .. && npx eslint tests/src/privacy/harness.ts 2>&1 | tail -8; echo ESLINT_DONE"]}
