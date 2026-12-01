# The probe, applied to tests/src/privacy/matrix.test.ts in a detached scratch worktree of main at f00705b
# and never committed (docs/plans/api-b2-log-request-id.md section 6). Run there with PROBE_OUT set.
SP=/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad; mkdir -p $SP/rqprobe && python3 - <<'EOF'
p='tests/src/privacy/matrix.test.ts'
s=open(p).read()
a='const logFacts = { texts: new Needles([], { cuts: true }), keptBack: new Needles(), secrets: new Needles() };'
assert s.count(a)==1
s=s.replace(a,a+'\nconst PROBE_TEXTS = new Set<string>();')
b='for (const text of [...worldTexts(known.world), ...known.viewer.texts]) logFacts.texts.add(text);'
assert s.count(b)==1
s=s.replace(b,'for (const text of [...worldTexts(known.world), ...known.viewer.texts]) { logFacts.texts.add(text); PROBE_TEXTS.add(text); }')
c='for (const text of textsOf(spec)) logFacts.texts.add(text);'
assert s.count(c)==1
s=s.replace(c,'for (const text of textsOf(spec)) { logFacts.texts.add(text); PROBE_TEXTS.add(text); }')
d='    expect(wrong.slice(0, 40)).toEqual([]);\n    expect(logAnswers).toBeGreaterThan(0);'
assert s.count(d)==1
probe='''    {
      const fs = await import("node:fs");
      const whole = [...PROBE_TEXTS].filter((t) => /^[A-Za-z0-9_-]{6,16}$/.test(t));
      const runs = [...PROBE_TEXTS].filter((t) => t.length > 12 && /[A-Za-z0-9_-]{12}/.test(t)).map((t) => t.slice(0, 80) + " len=" + String(t.length));
      const ids = logLines.map((l) => { try { return (JSON.parse(l) as { reqId?: unknown }).reqId; } catch { return undefined; } }).filter((v) => typeof v === "string") as string[];
      const lens = [...new Set(ids.map((v) => v.length))];
      fs.writeFileSync(process.env["PROBE_OUT"] ?? "/dev/null", JSON.stringify({ texts: PROBE_TEXTS.size, whole, runs: runs.slice(0, 200), runsCount: runs.length, reqIds: ids.length, distinct: new Set(ids).size, lens, wrong: wrong.slice(0, 40) }, null, 1));
    }
'''
s=s.replace(d,probe+d)
s=s.replace('it("wrote one request line for every request, and no line holds content, a kept-back value or a token", () => {','it("wrote one request line for every request, and no line holds content, a kept-back value or a token", async () => {')
open(p,'w').write(s)
EOF
git diff --stat
