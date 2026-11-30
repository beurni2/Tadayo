"""Breakages for api/b2-gate-a-half's zone-days test.
Usage: python3 -I breakages.py <repo> <name|all> [--unit|--full|--every|--gate]
Each breakage changes one product file, runs the new test, and restores the file with git checkout. With --unit it
also runs the domain's unit tests; with --full, every other database test file and the domain's unit tests; with
--every, every other suite `ci` runs on the backend: every other database test file, the privacy suite (as
`ci_steps.py privacy` runs it) and every workspace package's unit tests (as `ci_steps.py unit` runs them, without the
database's settings); with --gate, the report's set: --every for new-york-zone and --unit for the other two.
Prints first the tree it runs on (HEAD, and whether anything outside docs/ differs from it), the time and the
machine's load; then one result line per suite; then, after each breakage's restore, whether anything outside docs/
differs from HEAD; and last the time and load again. Run it on a database made like ci's (ci_steps.py db-bootstrap on
a fresh cluster), with Node 26 and pnpm on the path."""
import datetime, hashlib, os, subprocess, sys
from pathlib import Path

repo = Path(sys.argv[1]); which = sys.argv[2]
full = "--full" in sys.argv; unit = "--unit" in sys.argv; every = "--every" in sys.argv; gate = "--gate" in sys.argv
sys.path.insert(0, str(repo / "tools/ci"))
import ci_steps  # noqa: E402
env = dict(os.environ, DATABASE_URL=ci_steps.APP_URL, DATABASE_ADMIN_URL=ci_steps.ADMIN_URL)
plain_env = {key: value for key, value in os.environ.items() if not key.startswith("DATABASE_")}

BREAKAGES = {
    # ADR-008's first wrong way: the close as the reveal plus 18 hours.
    "close-plus-18": ("packages/domain/src/schedule/generate.ts",
        "    const { revealAt, closeAt } = dayInstants(date, zone);",
        "    const { revealAt } = dayInstants(date, zone);\n    const closeAt = revealAt.add({ hours: 18 });"),
    # A doubled 1 AM taken at its second occurrence, as Postgres's AT TIME ZONE does (ADR-008).
    "later-1am": ("packages/domain/src/schedule/generate.ts",
        "    const { revealAt, closeAt } = dayInstants(date, zone);",
        "    const { revealAt } = dayInstants(date, zone);\n    const closeAt = date.add({ days: 1 }).toPlainDateTime(Temporal.PlainTime.from(\"01:00\")).toZonedDateTime(zone, { disambiguation: \"later\" }).toInstant();"),
    # The worker resolving every club's days in New York, whatever the club's zone.
    "new-york-zone": ("packages/domain/src/schedule/make-days.ts",
        "  const zone = clubTimeZone(text(club[\"timezone\"]));",
        "  const zone = clubTimeZone(\"America/New_York\"); void text(club[\"timezone\"]);"),
}

def run(cmd, cwd, run_env=None):
    p = subprocess.run(cmd, cwd=cwd, env=run_env or env, capture_output=True, text=True, timeout=5400)
    tail = [l for l in (p.stdout + p.stderr).splitlines() if "Tests " in l or "Test Files " in l]
    failed = [l.strip() for l in (p.stdout + p.stderr).splitlines() if l.strip().startswith("×") or " FAIL " in l]
    return p.returncode, tail, failed

OUTSIDE_DOCS = [".", ":(exclude)docs"]


def git(*args):
    return subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True, text=True).stdout


def outside_docs():
    """What differs from HEAD outside docs/, tracked or not: empty when the tree's code is HEAD's."""
    return git("status", "--porcelain", "--untracked-files=all", "--", *OUTSIDE_DOCS).strip()


def stamp(word):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    load = " ".join(f"{value:.2f}" for value in os.getloadavg())
    print(f"{word} {now}; load average {load} (1, 5, 15 minutes) on {os.cpu_count()} CPUs", flush=True)


changed = outside_docs()
digest = hashlib.sha256(git("diff", "HEAD", "--", *OUTSIDE_DOCS).encode()).hexdigest()[:16]
print(f"tree: HEAD {git('rev-parse', 'HEAD').strip()}; outside docs/: " + ("none changed" if not changed else f"CHANGED ({digest}): {changed!r}"), flush=True)
stamp("started")
names = list(BREAKAGES) if which == "all" else [which]
for name in names:
    if gate:
        unit, every = name != "new-york-zone", name == "new-york-zone"
    path, old, new = BREAKAGES[name]
    f = repo / path
    text = f.read_text()
    assert text.count(old) == 1, (name, "anchor")
    f.write_text(text.replace(old, new))
    try:
        suites = [("zone-days", ["npx", "vitest", "run", "--config", "vitest.db.config.ts", "src/db/zone-days.test.ts"], repo / "tests")]
        if full:
            suites += [("db (all but zone-days)", ["npx", "vitest", "run", "--config", "vitest.db.config.ts", "--exclude", "src/db/zone-days.test.ts"], repo / "tests"),
                       ("domain unit", ["npx", "vitest", "run"], repo / "packages/domain")]
        if unit:
            suites += [("domain unit", ["npx", "vitest", "run"], repo / "packages/domain")]
        if every:
            suites += [("db (all but zone-days)", ["npx", "vitest", "run", "--config", "vitest.db.config.ts", "--exclude", "src/db/zone-days.test.ts"], repo / "tests"),
                       ("privacy", [sys.executable, "tools/ci/ci_steps.py", "privacy"], repo),
                       ("unit (every package)", [sys.executable, "tools/ci/ci_steps.py", "unit"], repo, plain_env)]
        for label, cmd, cwd, *rest in suites:
            code, tail, failed = run(cmd, cwd, *rest)
            print(f"{name} | {label} | exit {code} | {' / '.join(tail)}", flush=True)
            for line in failed[:12]:
                print(f"    {line[:200]}")
    finally:
        subprocess.run(["git", "checkout", "--", path], cwd=repo, check=True)
    left = outside_docs()
    print(f"restored after {name}: " + ("nothing outside docs/ differs from HEAD" if left == changed else f"DIFFERS: {left!r}"), flush=True)
stamp("finished")
