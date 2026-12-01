"""Plant one mistake at a time, run the file's own tests, expect a failure, restore and check the file's hash.
python3 breakages.py <worktree> [--check]"""
import subprocess, sys, pathlib, hashlib
repo = pathlib.Path(sys.argv[1])
SCANNER = ("tests/src/privacy/scanner.ts", "tests", "src/privacy/scanner.test.ts")
LOGGING = ("services/api/src/logging.ts", "services/api", "src/logging.test.ts")
LP = "    const wrote = random && at === \"$.reqId\" ? facts.texts.holdsInRandom(value) : facts.texts.holds(value, false);"
ENTRIES = [
    # the random search itself (Needles.holdsInRandom)
    ("random-search-as-before", SCANNER, "      SHORTEST_RUN,\n    );\n    return held;", "      SHORTEST_TEXT,\n    );\n    return held;"),
    ("random-from-eleven", SCANNER, "      SHORTEST_RUN,\n    );\n    return held;", "      SHORTEST_RUN - 1,\n    );\n    return held;"),
    ("random-from-a-cut", SCANNER, "      SHORTEST_RUN,\n    );\n    return held;", "      SHORTEST_CUT,\n    );\n    return held;"),
    ("random-without-runs", SCANNER, "    if (this.#byRun !== undefined)\n      for (let at = 0;", "    if (this.#byRun !== undefined && shortest === SHORTEST_TEXT)\n      for (let at = 0;"),
    ("random-twelve-left-out", SCANNER, "if (form.length >= shortest && lower.startsWith", "if (form.length > shortest && lower.startsWith"),
    ("random-whole-left-out", SCANNER, "    if (this.#forms.has(lower) && take(lower)) return;", "    if (shortest === SHORTEST_TEXT && this.#forms.has(lower) && take(lower)) return;"),
    ("random-inside-left-out", SCANNER, "    if (this.#byInside !== undefined && lower.length >= SHORTEST_CUT)", "    if (this.#byInside !== undefined && lower.length >= SHORTEST_CUT && shortest === SHORTEST_TEXT)"),
    # the id's form and its maker (logProblems)
    ("form-check-removed", SCANNER, "  if (\"reqId\" in entry && !formed) problems.push", "  if (false && \"reqId\" in entry && !formed) problems.push"),
    ("form-loosened", SCANNER, "export const REQUEST_ID = /^[A-Za-z0-9_-]{16}$/;", "export const REQUEST_ID = /^[A-Za-z0-9_-]{16,}$/;"),
    ("form-of-any-value", SCANNER, "  const formed = typeof id === \"string\" && REQUEST_ID.test(id);", "  const formed = REQUEST_ID.test(String(id));"),
    ("made-check-removed", SCANNER, "  const random = typeof id === \"string\" && formed && facts.made.has(id);", "  const random = typeof id === \"string\" && formed;"),
    ("made-refusal-removed", SCANNER, "  else if (\"reqId\" in entry && !random)\n", "  else if (false && \"reqId\" in entry && !random)\n"),
    ("random-for-any-string-id", SCANNER, "  const random = typeof id === \"string\" && formed && facts.made.has(id);", "  const random = typeof id === \"string\";"),
    # where the random search applies
    ("random-for-every-value", SCANNER, LP, LP.replace("random && at === \"$.reqId\" ?", "random ?")),
    ("random-for-a-nested-id", SCANNER, LP, LP.replace("at === \"$.reqId\"", "at.endsWith(\"reqId\")")),
    ("random-for-every-key-named-like-it", SCANNER, LP, LP.replace("random && at === \"$.reqId\" ?", "(random && at.endsWith(\"Id\")) || at === \"$.trouble\" ?")),
    # the kept-back values and the tokens, still looked for inside the id in full
    ("kept-back-through-random", SCANNER, "    if (facts.keptBack.holds(value, true))", "    if (random && at === \"$.reqId\" ? facts.keptBack.holdsInRandom(value) : facts.keptBack.holds(value, true))"),
    ("tokens-through-random", SCANNER, "    if (facts.secrets.holds(value, true))", "    if (random && at === \"$.reqId\" ? facts.secrets.holdsInRandom(value) : facts.secrets.holds(value, true))"),
    ("tokens-skipped-for-the-id", SCANNER, "    if (facts.secrets.holds(value, true))", "    if (!(random && at === \"$.reqId\") && facts.secrets.holds(value, true))"),
    # the id's alphabet, and short texts (the second review of PR #173, R4)
    ("form-without-dash-and-underscore", SCANNER, "export const REQUEST_ID = /^[A-Za-z0-9_-]{16}$/;", "export const REQUEST_ID = /^[A-Za-z0-9]{16}$/;"),
    ("form-with-a-space", SCANNER, "export const REQUEST_ID = /^[A-Za-z0-9_-]{16}$/;", "export const REQUEST_ID = /^[A-Za-z0-9_ -]{16}$/;"),
    ("random-short-inside", SCANNER, "    this.#scan(\n      value,\n      false,\n", "    this.#scan(\n      value,\n      true,\n"),
    # the API's generator: a caller's header of the id's own form taken as the id
    ("header-of-the-form-taken", LOGGING, "    genReqId: requestId,", "    genReqId: (req) => {\n      const header = req.headers[\"x-request-id\"];\n      return typeof header === \"string\" && /^[A-Za-z0-9_-]{16}$/.test(header) ? header : requestId();\n    },"),
    # the second review of PR #173, R2: a header of another name, and a counter of the id's form
    ("header-of-another-name", LOGGING, "    requestIdHeader: false,", "    requestIdHeader: \"x-trace-id\","),
    ("counter-of-the-form", LOGGING, "export function requestId(): string {\n  return randomBytes(12).toString(\"base64url\");", "let counted = 0;\nexport function requestId(): string {\n  counted += 1;\n  return String(counted).padStart(16, \"0\");"),
]

caught = 0
for name, (path, cwd, test), old, new in ENTRIES:
    f = repo / path
    orig = f.read_text()
    before = hashlib.sha256(orig.encode()).hexdigest()
    n = orig.count(old)
    if n != 1:
        print(f"{name}: anchor found {n} times"); sys.exit(2)
    if "--check" in sys.argv:
        continue
    f.write_text(orig.replace(old, new))
    try:
        r = subprocess.run(["npx", "vitest", "run", test], cwd=repo / cwd, capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0
    caught += ok
    print(f"{name}: {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode} by {len(failed)}: " + " | ".join(x[:110] for x in failed[:3]), flush=True)
print(f"caught {caught} of {len(ENTRIES)}" if "--check" not in sys.argv else f"anchors ok: {len(ENTRIES)}")
