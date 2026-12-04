exec(open("/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/run30/rev/a3.py").read())
MTOP = ('\nif (logProblems(' + _json.dumps(BAD) + ', { texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).length === 0)\n'
        '  throw new Error("MATRIX-PROBE: the planted line passes the check in the matrix\'s process");\n'
        'else throw new Error("MATRIX-PROBE: refused in the matrix\'s process");\n')
CMD2 = ["env", "DATABASE_URL=postgres://nobody@127.0.0.1:9/none", "npx", "vitest", "run", "--fsModuleCache=false", "src/privacy/matrix.test.ts"]
PLANTS = {}
PLANTS["harness-binding-armed+matrix-top"] = {"edit": {H: edit, M: lambda t: t + MTOP}, "show": r"^Error: MATRIX-PROBE", "cmd": CMD2}
PLANTS["control-matrix-top"] = {"edit": {M: lambda t: t + MTOP}, "show": r"^Error: MATRIX-PROBE", "cmd": CMD2}
