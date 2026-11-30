"""Breakages for api/b2-gate-a-half's zone-days test. Usage: python3 -I breakages.py <repo> <name|all> [--full|--unit]
Each breakage changes one product file, runs the new test (and, with --full, the whole database suite and the
domain's unit tests; with --unit, the domain's unit tests), and restores the file with git checkout. Prints one result
line per suite. Run it on a database made like ci's (ci_steps.py db-bootstrap), with Node 26 on the path."""
import os, subprocess, sys
from pathlib import Path

repo = Path(sys.argv[1]); which = sys.argv[2]; full = "--full" in sys.argv; unit = "--unit" in sys.argv
sys.path.insert(0, str(repo / "tools/ci"))
import ci_steps  # noqa: E402
env = dict(os.environ, DATABASE_URL=ci_steps.APP_URL, DATABASE_ADMIN_URL=ci_steps.ADMIN_URL)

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

def run(cmd, cwd):
    p = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True, timeout=3000)
    tail = [l for l in (p.stdout + p.stderr).splitlines() if "Tests " in l or "Test Files " in l]
    failed = [l.strip() for l in (p.stdout + p.stderr).splitlines() if l.strip().startswith("×") or " FAIL " in l]
    return p.returncode, tail, failed

names = list(BREAKAGES) if which == "all" else [which]
for name in names:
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
        for label, cmd, cwd in suites:
            code, tail, failed = run(cmd, cwd)
            print(f"{name} | {label} | exit {code} | {' / '.join(tail)}")
            for line in failed[:12]:
                print(f"    {line[:200]}")
    finally:
        subprocess.run(["git", "checkout", "--", path], cwd=repo, check=True)
print("restored:", subprocess.run(["git", "status", "--short", "packages/domain/src/schedule"], cwd=repo, capture_output=True, text=True).stdout.strip() or "clean")
