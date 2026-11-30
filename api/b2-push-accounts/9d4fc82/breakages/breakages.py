"""Planted mistakes for api/b2-push-accounts (docs/plans/api-b2-push-accounts.md, section 6).
Usage: python3 -I breakages.py <repo> <name|all> [--check]
Each mistake changes one product file in <repo> (a detached scratch worktree at the commit under test), runs the
suites named for it, and restores the file with git checkout. A mistake is caught when a suite fails and its output
holds the words registered for it below. Prints the tree it runs on, the time and load, one line per suite, the
registered words found or missing, and after each restore whether anything outside docs/ differs from HEAD.
Run it on a database made like ci's (ci_steps.py db-bootstrap on a fresh cluster), with Node 26 on the path."""
import datetime, os, subprocess, sys
from pathlib import Path

repo = Path(sys.argv[1]); which = sys.argv[2]; check_only = "--check" in sys.argv
sys.path.insert(0, str(repo / "tools/ci"))
import ci_steps  # noqa: E402
db_env = dict(os.environ, DATABASE_URL=ci_steps.APP_URL, DATABASE_ADMIN_URL=ci_steps.ADMIN_URL)
plain_env = {k: v for k, v in os.environ.items() if not k.startswith("DATABASE_")}

PUSH = "services/worker/src/push.ts"
START = "services/worker/src/start.ts"
WORKER_UNIT = ("worker push+start", ["npx", "vitest", "run", "src/push.test.ts", "src/start.test.ts"], "services/worker", plain_env)
DB_PUSH = ("db worker-push", ["npx", "vitest", "run", "--config", "vitest.db.config.ts", "src/db/worker-push.test.ts"], "tests", db_env)

# name: (file, old, new, suites, words that must appear in a failing suite's output)
BREAKAGES = {
    "plan-keeps-every-reader": (PUSH,
        "    const listed = await listedReaders(tx, readers, accounts);",
        "    const listed = readers; void listedReaders;",
        [DB_PUSH], ["plans only the readers it lists"]),
    # The plan narrows twice: the SQL reads only the readers' rows, and the filter walks only the readers. Widening both
    # is the mistake of section 6, item 2; each alone is a check that the other still narrows (SURVIVES below).
    "plan-keeps-every-listed-account": (PUSH,
        "    SELECT id, auth_subject::pg_catalog.text AS subject FROM app.users\n"
        "     WHERE id = ANY(${tx.array([...readers])}::pg_catalog.text[])`;\n"
        "  const subjects = new Map(rows.map((row) => [row.id, row.subject]));\n"
        "  return readers.filter((id) => {",
        "    SELECT id, auth_subject::pg_catalog.text AS subject FROM app.users`;\n"
        "  const subjects = new Map(rows.map((row) => [row.id, row.subject]));\n"
        "  void readers;\n"
        "  return [...subjects.keys()].filter((id) => {",
        [DB_PUSH], ["plans only the readers it lists"]),
    "plan-filter-alone-removed": (PUSH,
        "  return readers.filter((id) => {",
        "  void readers;\n  return [...subjects.keys()].filter((id) => {",
        [DB_PUSH], []),
    "plan-sql-narrowing-alone-removed": (PUSH,
        "    SELECT id, auth_subject::pg_catalog.text AS subject FROM app.users\n"
        "     WHERE id = ANY(${tx.array([...readers])}::pg_catalog.text[])`;",
        "    SELECT id, auth_subject::pg_catalog.text AS subject FROM app.users`;",
        [DB_PUSH], []),
    "plan-counts-nobody-left-out": (PUSH,
        "    return { planned, limited: readers.length - listed.length, unresolved };",
        "    return { planned, limited: 0, unresolved };",
        [DB_PUSH], ["plans only the readers it lists", "plans nothing for a day none of whose readers"]),
    "decision-unchecked": (PUSH,
        "    if (account?.subject == null || !accounts.has(account.subject)) return skip(\"limited\");",
        "    void account;",
        [DB_PUSH], ["skips, as limited, a delivery planned for an account the list no longer names"]),
    "decision-checks-sends-only": (PUSH,
        "    if (account?.subject == null || !accounts.has(account.subject)) return skip(\"limited\");",
        "    if (decision.kind === \"send\" && (account?.subject == null || !accounts.has(account.subject))) return skip(\"limited\");",
        [DB_PUSH], ["skips, as limited, a delivery the list no longer names that would have been held"]),
    "decision-checks-list-before-close": (PUSH,
        "    if (dayClosed(row.close_at, now)) return skip(\"closed\");",
        "    if (account?.subject == null || !accounts.has(account.subject)) return skip(\"limited\");\n"
        "    if (dayClosed(row.close_at, now)) return skip(\"closed\");",
        [DB_PUSH], ["leaves the domain's own codes to a delivery the list no longer names"]),
    "decision-checks-list-before-domain": (PUSH,
        "    const decision = decideReveal(loaded.facts, now);",
        "    if (account?.subject == null || !accounts.has(account.subject)) return skip(\"limited\");\n"
        "    const decision = decideReveal(loaded.facts, now);",
        [DB_PUSH], ["leaves the domain's own codes to a delivery the list no longer names"]),
    "parser-keeps-case": (PUSH,
        "  const ids = value.split(\",\").map((id) => id.trim().toLowerCase());",
        "  const ids = value.split(\",\").map((id) => id.trim());",
        [WORKER_UNIT, DB_PUSH], ["takes one id, or several separated by commas", "plans only the readers it lists"]),
    "parser-no-bound": (PUSH,
        "  if (ids.length > PUSH_ACCOUNTS_MAX || !ids.every((id) => AUTH_ID.test(id))) {",
        "  if (!ids.every((id) => AUTH_ID.test(id))) {",
        [WORKER_UNIT], ["takes as many as a club holds, six, and no more", "TADAYO_PUSH_ACCOUNTS is missing or isn't one to six ids"]),
    "parser-drops-empty-entries": (PUSH,
        "  const ids = value.split(\",\").map((id) => id.trim().toLowerCase());",
        "  const ids = value.split(\",\").map((id) => id.trim().toLowerCase()).filter((id) => id !== \"\");",
        [WORKER_UNIT], ["refuses anything but UUIDs separated by commas"]),
    "refusal-holds-value": (PUSH,
        "      \"worker: TADAYO_PUSH_ACCOUNTS lists one to six Supabase Auth user ids, separated by commas\",",
        "      `worker: TADAYO_PUSH_ACCOUNTS lists one to six Supabase Auth user ids, separated by commas: ${value}`,",
        [WORKER_UNIT], ["refuses anything but UUIDs separated by commas", "TADAYO_PUSH_ACCOUNTS is missing or isn't one to six ids"]),
    "start-never-reads-list": (START,
        "    pushWith = { key, accounts: pushAccountsFor(env.TADAYO_PUSH_ACCOUNTS) };",
        "    pushWith = { key, accounts: new Set<string>() }; void pushAccountsFor;",
        [WORKER_UNIT], ["TADAYO_PUSH_ACCOUNTS is missing or isn't one to six ids"]),
    "start-reads-list-with-none": (START,
        "  if (pushSettingFor(env.TADAYO_PUSH) === \"apns\") {",
        "  pushAccountsFor(env.TADAYO_PUSH_ACCOUNTS);\n  if (pushSettingFor(env.TADAYO_PUSH) === \"apns\") {",
        [WORKER_UNIT], ["with TADAYO_PUSH none, reads no TADAYO_PUSH_ACCOUNTS"]),
}

# Each alone leaves the plan's other narrowing in place, so every suite should pass: a failure here means the two
# layers aren't independent, as the plan's section 6 says they are.
SURVIVES = {"plan-filter-alone-removed", "plan-sql-narrowing-alone-removed"}

def git(*args):
    return subprocess.run(["git", *args], cwd=repo, check=True, capture_output=True, text=True).stdout

def outside_docs():
    return git("status", "--porcelain", "--untracked-files=all", "--", ".", ":(exclude)docs").strip()

def stamp(word):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    load = " ".join(f"{v:.2f}" for v in os.getloadavg())
    print(f"{word} {now}; load average {load} (1, 5, 15 minutes) on {os.cpu_count()} CPUs", flush=True)

for name, (path, old, new, _suites, _words) in BREAKAGES.items():
    count = (repo / path).read_text().count(old)
    if count != 1:
        sys.exit(f"anchor of {name} found {count} times in {path}")
if check_only:
    print(f"{len(BREAKAGES)} anchors found once each"); sys.exit(0)

before = outside_docs()
print(f"tree: HEAD {git('rev-parse', 'HEAD').strip()}; outside docs/: " + ("none changed" if not before else f"CHANGED: {before!r}"), flush=True)
stamp("started")
caught_all = True
for name in (list(BREAKAGES) if which == "all" else [which]):
    path, old, new, suites, words = BREAKAGES[name]
    f = repo / path
    text = f.read_text()
    f.write_text(text.replace(old, new))
    outputs = []; failed_any = False
    try:
        for label, cmd, cwd, env in suites:
            p = subprocess.run(cmd, cwd=repo / cwd, env=env, capture_output=True, text=True, timeout=3600)
            out = p.stdout + p.stderr
            outputs.append(out)
            failed_any |= p.returncode != 0
            tail = [l.strip() for l in out.splitlines() if "Tests " in l or "Test Files " in l]
            print(f"{name} | {label} | exit {p.returncode} | {' / '.join(tail)}", flush=True)
            for l in [l.strip() for l in out.splitlines() if l.strip().startswith("×") or " FAIL " in l][:8]:
                print(f"    {l[:220]}")
    finally:
        subprocess.run(["git", "checkout", "--", path], cwd=repo, check=True)
    joined = "\n".join(outputs)
    missing = [w for w in words if w not in joined]
    if name in SURVIVES:
        caught_all &= not failed_any
        print(f"{name}: " + ("SURVIVES, as expected: the other narrowing still holds" if not failed_any else "FAILED, NOT EXPECTED: the two narrowings aren't independent"), flush=True)
    else:
        caught = failed_any and not missing
        caught_all &= caught
        print(f"{name}: {'CAUGHT' if caught else 'NOT CAUGHT'}" + (f" (missing: {missing})" if missing else "") + ("" if failed_any else " (every suite passed)"), flush=True)
    left = outside_docs()
    print(f"restored after {name}: " + ("nothing outside docs/ differs from HEAD" if left == before else f"DIFFERS: {left!r}"), flush=True)
stamp("finished")
print("all as expected: every mistake caught, every one-layer removal survived" if caught_all else "SOME NOT AS EXPECTED")
