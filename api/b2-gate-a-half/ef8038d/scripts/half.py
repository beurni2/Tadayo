"""Gate A's api half, as Markdown and as a PDF (docs/plans/api-b2-gate-a-half.md section 5).

Fills half.template.md (beside this script) with zone_table.py's and club_routes.py's output for the commit checked
out in <repo> and `ci`'s run at it, writes <out>/gate-a-api-half.md, turns it into HTML with pandoc and prints the
HTML to <out>/gate-a-api-half.pdf with Playwright's Chromium (pdf.cjs beside this script).

Usage: python3 -I half.py <repo> <short sha> <ci run id> <node job log> <postgres job log> <out>
"""

import pathlib
import subprocess
import sys

here = pathlib.Path(__file__).resolve().parent
repo, sha, run, node_log, postgres_log, out = sys.argv[1:7]
out_dir = pathlib.Path(out)
out_dir.mkdir(parents=True, exist_ok=True)


def run_script(*args: str) -> str:
    return subprocess.run([sys.executable, "-I", *args], check=True, capture_output=True, text=True).stdout


zone_table = run_script(str(here / "zone_table.py"), repo, node_log, postgres_log)
club_routes = run_script(str(here / "club_routes.py"), repo, postgres_log)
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
