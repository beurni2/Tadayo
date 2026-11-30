"""Gate A's api half, as Markdown and as a PDF (docs/plans/api-b2-gate-a-half.md section 5).

Fills half.template.md (beside this script) with zone_table.py's and club_routes.py's output for the commit checked
out in <repo> and `ci`'s run at it, writes <out>/gate-a-api-half.md, turns it into HTML with pandoc and prints the
HTML to <out>/gate-a-api-half.pdf with Playwright's Chromium (pdf.cjs beside this script).

The template's own sentences say what the logs show, so it writes nothing unless they still do:
- <repo> is at <short sha>, and both job logs name that commit;
- zone_table.py and club_routes.py each print without refusing (club_routes.py refuses unless every role of the
  matrix shows its cells and a passing test, the privacy step's totals have nothing failed, and each club route was
  asked), and neither print holds a FAILED, a NOT FOUND or a NO;
- the run's only 5xx answers are getHome's six 500s (section 3);
- the planted mistakes' log (breakages.py's output) names one commit whose files outside docs/ are <short sha>'s, with
  nothing outside docs/ changed, and shows each mistake caught by exactly the zones section 2 names, the New York one
  passing every other suite, and nothing outside docs/ left changed after each mistake's restore.

Usage: python3 -I half.py <repo> <short sha> <ci run id> <node job log> <postgres job log> <breakages log> <out>
"""

import json
import pathlib
import re
import subprocess
import sys

here = pathlib.Path(__file__).resolve().parent
repo, sha, run, node_log, postgres_log, breakages_log, out = sys.argv[1:8]
out_dir = pathlib.Path(out)
out_dir.mkdir(parents=True, exist_ok=True)


def run_script(*args: str) -> str:
    done = subprocess.run([sys.executable, "-I", *args], capture_output=True, text=True)
    if done.returncode != 0:
        sys.exit(f"half.py: {pathlib.Path(args[0]).name} refused:\n{done.stderr.strip()}")
    return done.stdout


# The commit the report names: <repo>'s HEAD, and the commit both ci logs checked out.
head = subprocess.run(["git", "-C", repo, "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()
if not head.startswith(sha) or len(sha) < 7:
    sys.exit(f"half.py: {repo} is at {head}, not {sha}")
for log in (node_log, postgres_log):
    if head not in pathlib.Path(log).read_text(errors="replace"):
        sys.exit(f"half.py: {log} doesn't name {head}: not the run at {sha}")


zone_table = run_script(str(here / "zone_table.py"), repo, node_log, postgres_log)
club_routes = run_script(str(here / "club_routes.py"), repo, postgres_log)
for name, printed in (("zone_table.py", zone_table), ("club_routes.py", club_routes)):
    for word in ("FAILED", "NOT FOUND", ": NO"):
        if word in printed:
            sys.exit(f"half.py: {name} printed {word!r}; the report's text says every result passed")

# Section 3: getHome's six 500s are the run's only 5xx answers.
ansi = re.compile(r"\x1b\[[0-9;]*m")
prefix = "the API's requests by operation and status: "
tally_lines = [line.split(prefix, 1)[1] for line in ansi.sub("", pathlib.Path(postgres_log).read_text(errors="replace")).splitlines() if prefix in line]
assert len(tally_lines) == 1, "one tally line"
tally = json.loads(tally_lines[0])
server_errors = {op: {status: n for status, n in by.items() if status.startswith("5")} for op, by in tally.items()}
server_errors = {op: by for op, by in server_errors.items() if by}
if server_errors != {"getHome": {"500": 6}}:
    sys.exit(f"half.py: the run's 5xx answers are {server_errors}, not getHome's six 500s that section 3 explains")

# Section 2's planted mistakes, as breakages.py logged them: the zones each one's zone-days run failed, and the exit of
# every other suite it ran.
ZONES = {"Europe/London", "America/New_York", "Australia/Lord_Howe", "Antarctica/Troll", "America/Santiago", "Africa/Ouagadougou"}
EXPECTED = {
    "close-plus-18": {"America/Santiago"},
    "later-1am": {"Europe/London", "America/New_York", "Antarctica/Troll"},
    "new-york-zone": ZONES - {"America/New_York"},
}
results: dict[str, dict[str, int]] = {}
failing: dict[str, set[str]] = {}
current = None
log_lines = pathlib.Path(breakages_log).read_text().splitlines()
# The tree the mistakes ran on: a commit whose files outside docs/ are the report's commit's, nothing else changed.
tree = [re.match(r"^tree: HEAD ([0-9a-f]{40}); outside docs/: none changed$", line) for line in log_lines if line.startswith("tree: ")]
if len(tree) != 1 or tree[0] is None:
    sys.exit("half.py: the breakages log doesn't name one commit with nothing outside docs/ changed")
same = subprocess.run(["git", "-C", repo, "diff", "--quiet", tree[0].group(1), "HEAD", "--", ".", ":(exclude)docs"])
if same.returncode != 0:
    sys.exit(f"half.py: the mistakes ran on {tree[0].group(1)}, whose files outside docs/ aren't {sha}'s")
for line in log_lines:
    if (match := re.match(r"^(\S+) \| (.+?) \| exit (\d+) \|", line)):
        current = (match.group(1), match.group(2))
        results.setdefault(match.group(1), {})[match.group(2)] = int(match.group(3))
    elif current and current[1] == "zone-days" and (zone := re.match(r"^\s+× in (\S+),", line)):
        failing.setdefault(current[0], set()).add(zone.group(1))
for name, zones in EXPECTED.items():
    if results.get(name, {}).get("zone-days") != 1 or failing.get(name) != zones:
        sys.exit(f"half.py: {name} failed zone-days in {sorted(failing.get(name, set()))}, not {sorted(zones)}")
others = {suite: code for suite, code in results["new-york-zone"].items() if suite != "zone-days"}
if set(others) != {"db (all but zone-days)", "privacy", "unit (every package)"} or any(others.values()):
    sys.exit(f"half.py: with new-york-zone, the other suites ran {others}, not every suite passing")
for name in EXPECTED:
    restored = [line for line in log_lines if line.startswith(f"restored after {name}: ")]
    if restored != [f"restored after {name}: nothing outside docs/ differs from HEAD"]:
        sys.exit(f"half.py: the breakages log doesn't show the tree restored after {name}")

(out_dir / "zone-table.md").write_text(zone_table)
(out_dir / "club-routes.md").write_text(club_routes)
# The report's own headings are level 1; the club report's level 2 sit under section 3.
club_routes = club_routes.replace("\n## ", "\n### ").replace("## ", "### ", 1)
text = (
    (here / "half.template.md")
    .read_text()
    .replace("{{SHA}}", sha)
    .replace("{{CI_RUN}}", run)
    .replace("{{ZONE_TABLE}}", zone_table.strip())
    .replace("{{CLUB_ROUTES}}", club_routes.strip())
)
assert "{{" not in text, "a placeholder is left"
markdown = out_dir / "gate-a-api-half.md"
markdown.write_text(text)
html = out_dir / "gate-a-api-half.html"
subprocess.run(
    ["pandoc", str(markdown), "--standalone", "--embed-resources", "--css", str(here / "half.css"),
     "--metadata", "lang=en", "-o", str(html)],
    check=True,
)
subprocess.run(["node", str(here / "pdf.cjs"), str(html), str(out_dir / "gate-a-api-half.pdf")], check=True)
print(f"wrote {markdown}, {html} and {out_dir / 'gate-a-api-half.pdf'}")
