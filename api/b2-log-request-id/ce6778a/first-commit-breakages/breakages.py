"""Plant one mistake at a time in tests/src/privacy/scanner.ts, run scanner.test.ts, expect a failure, restore."""
import subprocess, sys, pathlib, hashlib
repo = pathlib.Path(sys.argv[1])
f = repo / "tests/src/privacy/scanner.ts"
ENTRIES = [
    ("random-search-as-before", "      SHORTEST_RUN,\n    );\n    return held;", "      SHORTEST_TEXT,\n    );\n    return held;"),
    ("random-without-runs", "    if (this.#byRun !== undefined)\n      for (let at = 0;", "    if (this.#byRun !== undefined && shortest === SHORTEST_TEXT)\n      for (let at = 0;"),
    ("random-twelve-left-out", "if (form.length >= shortest && lower.startsWith", "if (form.length > shortest && lower.startsWith"),
    ("random-whole-left-out", "    if (this.#forms.has(lower) && take(lower)) return;", "    if (shortest === SHORTEST_TEXT && this.#forms.has(lower) && take(lower)) return;"),
    ("random-inside-left-out", "    if (this.#byInside !== undefined && lower.length >= SHORTEST_CUT)", "    if (this.#byInside !== undefined && lower.length >= SHORTEST_CUT && shortest === SHORTEST_TEXT)"),
    ("form-check-removed", "  if (\"reqId\" in entry && !random) problems.push", "  if (false && \"reqId\" in entry && !random) problems.push"),
    ("form-loosened", "export const REQUEST_ID = /^[A-Za-z0-9_-]{16}$/;", "export const REQUEST_ID = /^[A-Za-z0-9_-]{16,}$/;"),
    ("random-for-any-string-id", "  const random = typeof id === \"string\" && REQUEST_ID.test(id);\n  if (\"reqId\" in entry && !random)", "  const random = typeof id === \"string\";\n  if (\"reqId\" in entry && !(typeof id === \"string\" && REQUEST_ID.test(id)))"),
    ("random-for-every-value", "const wrote = random && at === \"$.reqId\" ?", "const wrote = random ?"),
    ("random-for-every-key-named-like-it", "const wrote = random && at === \"$.reqId\" ?", "const wrote = random && at.endsWith(\"Id\") || at === \"$.trouble\" ?"),
]
orig = f.read_text()
before = hashlib.sha256(orig.encode()).hexdigest()
caught = 0
for name, old, new in ENTRIES:
    n = orig.count(old)
    if n != 1:
        print(f"{name}: anchor found {n} times"); sys.exit(2)
    if "--check" in sys.argv:
        continue
    f.write_text(orig.replace(old, new))
    try:
        r = subprocess.run(["npx", "vitest", "run", "src/privacy/scanner.test.ts"], cwd=repo / "tests", capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0
    caught += ok
    print(f"{name}: {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode} by {len(failed)}: " + " | ".join(x[:110] for x in failed[:3]), flush=True)
print(f"caught {caught} of {len(ENTRIES)}" if "--check" not in sys.argv else f"anchors ok: {len(ENTRIES)}")
