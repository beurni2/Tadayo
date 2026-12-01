"""Plant one mistake at a time in a line the API writes only on a path the privacy matrix never takes, run
log-lines.test.ts, print the problems it reports, restore the file and check its hash.
python3 -I api-mistakes.py <worktree> before|after
  before: the third commit's three new mistakes, run against the second commit's check and log-lines.test.ts
          (expected: SURVIVED).
  after:  all six, run against the third commit's check and log-lines.test.ts (expected: CAUGHT)."""
import subprocess, sys, pathlib, hashlib, re
repo = pathlib.Path(sys.argv[1])
which = sys.argv[2]
ALL = [
    ("trouble-as-message", "services/api/src/session.ts",
     'request.log.error({ trouble: error.trouble }, "sign-in keys unavailable");',
     'request.log.error({ trouble: error.message }, "sign-in keys unavailable");'),
    ("kept-as-codes", "services/api/src/failure-count.ts",
     'log.warn({ err: error, kept }, "failure not counted");',
     'log.warn({ err: error, kept: [...batch.keys()] }, "failure not counted");'),
    ("op-as-error-message", "services/api/src/app.ts",
     'request.log.error({ err: error }, "request failed");',
     'request.log.error({ err: error, op: (error as Error).message }, "request failed");'),
    # the third commit's: a message built from a value (the narrow check's finding 2), and safeError keeping a class
    # or a code one character longer than the check allows (its nit 6)
    ("message-from-a-value", "services/api/src/health.ts",
     'if (outcome === "late") request.log.warn("database slow");',
     'if (outcome === "late") request.log.warn(`database slow after ${String(HEALTH_MS)} ms`);'),
    ("class-past-64", "services/api/src/logging.ts",
     "const ERROR_TYPE = /^[A-Za-z][A-Za-z0-9_]{0,63}$/;",
     "const ERROR_TYPE = /^[A-Za-z][A-Za-z0-9_]{0,64}$/;"),
    ("code-past-64", "services/api/src/logging.ts",
     "const ERROR_CODE = /^[A-Za-z0-9_]{1,64}$/;",
     "const ERROR_CODE = /^[A-Za-z0-9_]{1,65}$/;"),
]
ENTRIES = ALL[3:] if which == "before" else ALL
def git(*args):
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True).stdout
print(which)
print(git("log", "-1", "--format=%h %s").strip())
for name in ["tests/src/privacy/scanner.ts", "tests/src/privacy/log-lines.test.ts"] + sorted({e[1] for e in ENTRIES}):
    print(name, "sha256", hashlib.sha256((repo / name).read_bytes()).hexdigest())
print("status", repr(git("status", "--short")))
caught = 0
for name, path, old, new in ENTRIES:
    f = repo / path
    orig = f.read_text()
    before = hashlib.sha256(orig.encode()).hexdigest()
    assert orig.count(old) == 1, name
    f.write_text(orig.replace(old, new))
    try:
        r = subprocess.run(["npx", "vitest", "run", "src/privacy/log-lines.test.ts"], cwd=repo / "tests", capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before, name
    problems = sorted(set(re.findall(r'^\+\s+"(line \d+: [^"]*)"', r.stdout + r.stderr, re.M)))
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0 and len(failed) > 0
    caught += ok
    print(f"{name} ({path}): {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode}, {len(failed)} failed")
    for p in problems:
        print("   ", p)
print(f"caught {caught} of {len(ENTRIES)}")
print("status after", repr(git("status", "--short")))
