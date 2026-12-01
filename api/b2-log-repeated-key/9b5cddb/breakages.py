"""Plant one mistake at a time in the repeated-key check, run the scanner's own tests, expect a failure,
restore and check the file's hash. Prints the tree and the commit first.
python3 breakages.py <worktree> [--check]"""
import subprocess, sys, pathlib, hashlib
repo = pathlib.Path(sys.argv[1])
SCANNER = ("tests/src/privacy/scanner.ts", "tests", "src/privacy/scanner.test.ts")
ENTRIES = [
    # logProblems no longer asks
    ("call-removed", SCANNER, "  if (twice !== undefined) problems.push(", "  if (false && twice !== undefined) problems.push("),
    # keys compared as written, not as JSON reads them
    ("raw-spelling", SCANNER, "        const key = JSON.parse(text.slice(at, end + 1)) as string;", "        const key = text.slice(at + 1, end);"),
    # a string's escapes not skipped: an escaped quote ends it
    ("escapes-not-skipped", SCANNER, "      while (end < text.length && text[end] !== '\"') end += text[end] === \"\\\\\" ? 2 : 1;", "      while (end < text.length && text[end] !== '\"') end += 1;"),
    # after a key, its value read as a key too
    ("value-read-as-key", SCANNER, "        inside.key = key;\n        keyNext = false;\n", "        inside.key = key;\n"),
    # an array's strings read as keys
    ("array-as-object", SCANNER, "keys: mark === \"{\" ? new Set() : undefined,", "keys: new Set(),"),
    # leaving an object doesn't go back to the one around it
    ("no-pop", SCANNER, "      within.pop();\n", "\n"),
    # one set of keys for an object and every object inside it
    ("one-set-for-all", SCANNER, "keys: mark === \"{\" ? new Set() : undefined,", "keys: mark === \"{\" ? (within.find((w) => w.keys !== undefined)?.keys ?? new Set()) : undefined,"),
    # an object's first key not read
    ("first-key-missed", SCANNER, "      keyNext = mark === \"{\";", "      keyNext = false;"),
    # an array's index not counted
    ("index-not-counted", SCANNER, "if (inside !== undefined) inside.index += 1;", "if (inside !== undefined) inside.index += 0;"),
    # a path without an array's index
    ("path-without-index", SCANNER, "`${inside.at}[${String(inside.index)}]`", "`${inside.at}`"),
    # the end guard: JSON.parse has read the text, so a string always ends (expected equivalent)
    ("end-guard-removed", SCANNER, "      while (end < text.length && text[end] !== '\"')", "      while (text[end] !== '\"')"),
]

print(subprocess.run(["git", "-C", str(repo), "log", "-1", "--format=%h %s"], capture_output=True, text=True).stdout.strip())
print("tree", subprocess.run(["git", "-C", str(repo), "rev-parse", "HEAD^{tree}"], capture_output=True, text=True).stdout.strip())
print("status", repr(subprocess.run(["git", "-C", str(repo), "status", "--short"], capture_output=True, text=True).stdout))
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
print("status after", repr(subprocess.run(["git", "-C", str(repo), "status", "--short"], capture_output=True, text=True).stdout))
