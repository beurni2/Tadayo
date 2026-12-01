"""Plant one mistake at a time in the repeated-key check, run the scanner's own tests, expect a failure,
restore and check the file's hash. Prints the tree and the commit first.
Rounds 1 to 3 of PR #174's review: the first 11 entries, then (a), (a') and (b) from round 1's F1, the
mistakes in reading keys below a line's top level (F2), round 2's S1 and N1 (the review of 91fc2a5), and the three
the fresh check of aede47f planted (its nit 3). The header prints the diff against the commit and its hash.
This copy runs only round 3's three entries, against the test file of aede47f (before round 3's cases), to show
each survived there. python3 breakages-before.py <worktree> [--check]"""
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
    # F1 (a): a backslash skips the next character only before a quote
    ("backslash-only-before-quote", SCANNER, "      while (end < text.length && text[end] !== '\"') end += text[end] === \"\\\\\" ? 2 : 1;", "      while (end < text.length && text[end] !== '\"') end += text[end] === \"\\\\\" && text[end + 1] === '\"' ? 2 : 1;"),
    # F1 (a'): a quote ends the string unless a backslash is just before it
    ("quote-after-backslash", SCANNER, "      while (end < text.length && text[end] !== '\"') end += text[end] === \"\\\\\" ? 2 : 1;", "      while (end < text.length && !(text[end] === '\"' && text[end - 1] !== \"\\\\\")) end += 1;"),
    # F1 (b): an array's end doesn't go back to the container around it
    ("bracket-not-popping", SCANNER, "    } else if (mark === \"}\" || mark === \"]\") {\n      within.pop();", "    } else if (mark === \"}\" || mark === \"]\") {\n      if (mark === \"}\") within.pop();"),
    # F2: keys below the top level not read at all
    ("keys-not-read", SCANNER, "  for (const [key, at] of innerKeys(entry)) read(", "  for (const [key, at] of innerKeys(null)) read("),
    # F2: a key not looked at for text people wrote
    ("keys-texts-skipped", SCANNER, "read(key, `in a key of ${at}`, facts.texts.holds(key, false));", "read(key, `in a key of ${at}`, false);"),
    # F2: only the objects one level below the top read
    ("keys-one-level", SCANNER, "      yield* innerKeys(child, `${at}.${key}`, false);", "      if (top) yield* innerKeys(child, `${at}.${key}`, false);"),
    # F2: an array's objects not read
    ("keys-arrays-skipped", SCANNER, "    for (const [index, item] of value.entries()) yield* innerKeys(item, `${at}[${String(index)}]`, false);", "    return;"),
    # F2: an array's index left out of the path
    ("keys-path-without-index", SCANNER, "yield* innerKeys(item, `${at}[${String(index)}]`, false);", "yield* innerKeys(item, at, false);"),
    # F2: the problem names the key itself, not the object that holds it
    ("keys-path-of-key", SCANNER, "      if (!top) yield [key, at];", "      if (!top) yield [key, `${at}.${key}`];"),
    # round 2, S1 (M13): a key yielded only when its value is a plain value
    ("keys-only-of-plain-values", SCANNER, "      if (!top) yield [key, at];", "      if (!top && (typeof child !== \"object\" || child === null)) yield [key, at];"),
    # round 2, S1 (M6): a key read as a random id is (only a whole text, or a run of 12)
    ("keys-read-as-random", SCANNER, "read(key, `in a key of ${at}`, facts.texts.holds(key, false));", "read(key, `in a key of ${at}`, facts.texts.holdsInRandom(key));"),
    # round 2, S1 (M1): an array inside an array not read
    ("keys-nested-arrays-skipped", SCANNER, "    for (const [index, item] of value.entries()) yield* innerKeys(item, `${at}[${String(index)}]`, false);", "    for (const [index, item] of value.entries()) if (!Array.isArray(item)) yield* innerKeys(item, `${at}[${String(index)}]`, false);"),
    # round 2, N1 (M17): an object two levels below an array read as an array, its keys never compared
    ("repeat-nested-arrays-skipped", SCANNER, "      within.push({ keys: mark === \"{\" ? new Set() : undefined, at: here(), key: \"\", index: 0 });", "      within.push({ keys: mark === \"{\" && (within.length < 2 || within.at(-2)?.keys !== undefined) ? new Set() : undefined, at: here(), key: \"\", index: 0 });"),
    # round 3 (the fresh check of aede47f, nit 3): a key whose value is an array not read
    ("keys-array-values-skipped", SCANNER, "      if (!top) yield [key, at];", "      if (!top && !Array.isArray(child)) yield [key, at];"),
    # round 3: an array's objects all named at its first place
    ("keys-index-constant", SCANNER, "yield* innerKeys(item, `${at}[${String(index)}]`, false);", "yield* innerKeys(item, `${at}[0]`, false);"),
    # round 3: the places of an array inside an array not counted
    ("repeat-inner-index-not-counted", SCANNER, "        if (inside !== undefined) inside.index += 1;", "        if (inside !== undefined && within.at(-2)?.keys !== undefined) inside.index += 1;"),
]
ENTRIES = ENTRIES[-3:]

print(subprocess.run(["git", "-C", str(repo), "log", "-1", "--format=%h %s"], capture_output=True, text=True).stdout.strip())
print("tree", subprocess.run(["git", "-C", str(repo), "rev-parse", "HEAD^{tree}"], capture_output=True, text=True).stdout.strip())
diff = subprocess.run(["git", "-C", str(repo), "diff"], capture_output=True, text=True).stdout
print(subprocess.run(["git", "-C", str(repo), "diff", "--stat"], capture_output=True, text=True).stdout.rstrip())
print("diff sha256", hashlib.sha256(diff.encode()).hexdigest())
for name in ("tests/src/privacy/scanner.ts", "tests/src/privacy/scanner.test.ts"):
    print(name, "sha256", hashlib.sha256((repo / name).read_bytes()).hexdigest())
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
