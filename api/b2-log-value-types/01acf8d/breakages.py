"""Plant one mistake at a time in the value kinds of the log check (docs/plans/api-b2-log-value-types.md
section 4), run the scanner's own tests, expect a failure, restore the file and check its hash. Prints the
commit, the tree, the diff against the commit with its hash and each file's hash first.
python3 -I breakages.py <worktree> [--check]"""
import subprocess, sys, pathlib, hashlib
repo = pathlib.Path(sys.argv[1])
S = "tests/src/privacy/scanner.ts"
ANY = "() => true"
ENTRIES = [
    # the call removed: no value's kind is asked
    ("call-removed", S, "if (kind !== undefined && !kind[1](value))", "if (false && kind !== undefined && !kind[1](value))"),
    # each kind made to accept anything, one at a time
    ("level-any", S, "(value: unknown) => PINO_LEVELS.has(value)]],", f"{ANY}]],"),
    ("time-any", S, '["time", ["a whole number of 0 or more", isCount]],', f'["time", ["a whole number of 0 or more", {ANY}]],'),
    ("msg-any", S, '["msg", ["a string", isText]],', f'["msg", ["a string", {ANY}]],'),
    ("op-any", S, '["op", ["a string", isText]],', f'["op", ["a string", {ANY}]],'),
    ("preflight-any", S, '["preflight", ["a string", isText]],', f'["preflight", ["a string", {ANY}]],'),
    ("status-any", S, "(value: unknown) => Number.isInteger(value) && (value as number) >= 100 && (value as number) <= 599,", f"{ANY},"),
    ("ms-any", S, '["ms", ["a whole number of 0 or more", isCount]],', f'["ms", ["a whole number of 0 or more", {ANY}]],'),
    ("err-any", S, "      (value: unknown) =>\n        isObject(value) &&\n", "      (value: unknown) =>\n        true ||\n        isObject(value) &&\n"),
    ("trouble-any", S, '["trouble", ["a string", isText]],', f'["trouble", ["a string", {ANY}]],'),
    ("kept-any", S, '["kept", ["a whole number of 0 or more", isCount]],', f'["kept", ["a whole number of 0 or more", {ANY}]],'),
    # a whole number not required: any number of 0 or more for ms
    ("ms-fraction", S, '["ms", ["a whole number of 0 or more", isCount]],', '["ms", ["a whole number of 0 or more", (value: unknown) => typeof value === "number" && value >= 0]],'),
    # a negative count accepted
    ("kept-negative", S, '["kept", ["a whole number of 0 or more", isCount]],', '["kept", ["a whole number of 0 or more", (value: unknown) => Number.isSafeInteger(value)]],'),
    # the status's range dropped
    ("status-no-range", S, "(value: unknown) => Number.isInteger(value) && (value as number) >= 100 && (value as number) <= 599,", "(value: unknown) => Number.isInteger(value),"),
    # pino's levels not checked: any number
    ("level-any-number", S, "(value: unknown) => PINO_LEVELS.has(value)]],", '(value: unknown) => typeof value === "number"]],'),
    # err's extra keys accepted
    ("err-extra-keys", S, ' &&\n        Object.keys(value).every((key) => key === "type" || key === "code"),', ","),
    # err's code not checked
    ("err-code-unchecked", S, '        (!("code" in value) || typeof value["code"] === "string") &&\n', ""),
    # err without type accepted
    ("err-type-optional", S, '        typeof value["type"] === "string" &&\n', '        (!("type" in value) || typeof value["type"] === "string") &&\n'),
    # kept left out of LOG_KEYS
    ("kept-not-a-key", S, '  "trouble",\n  "kept",\n]);', '  "trouble",\n]);'),
    # the problem names the value instead of its key
    ("problem-names-value", S, "problems.push(`a value at $.${key} that isn't ${kind[0]}`)", "problems.push(`a value at $.${JSON.stringify(value)} that isn't ${kind[0]}`)"),
]

def git(*args):
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True).stdout
print(git("log", "-1", "--format=%h %s").strip())
print("tree", git("rev-parse", "HEAD^{tree}").strip())
diff = git("diff")
print(git("diff", "--stat").rstrip())
print("diff sha256", hashlib.sha256(diff.encode()).hexdigest())
for name in (S, "tests/src/privacy/scanner.test.ts"):
    print(name, "sha256", hashlib.sha256((repo / name).read_bytes()).hexdigest())
print("status", repr(git("status", "--short")))
caught = 0
for name, path, old, new in ENTRIES:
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
        r = subprocess.run(["npx", "vitest", "run", "src/privacy/scanner.test.ts"], cwd=repo / "tests", capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before, name
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0 and len(failed) > 0
    caught += ok
    print(f"{name}: {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode} by {len(failed)}: " + " | ".join(x[:110] for x in failed[:3]), flush=True)
print(f"caught {caught} of {len(ENTRIES)}" if "--check" not in sys.argv else f"anchors ok: {len(ENTRIES)}")
print("status after", repr(git("status", "--short")))
