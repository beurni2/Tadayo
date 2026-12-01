"""Plant one mistake at a time in the value kinds of the log check (docs/plans/api-b2-log-value-types.md
section 4), run the check's own tests, expect a failure, restore the file and check its hash. Prints the
commit, the tree, the diff against the commit with its hash and each file's hash first.
python3 -I breakages.py <worktree> before|after [--check]
  before: the narrow check's survivor (its nit 7: the operation ids holding the contract's paths too), planted in
          the second commit's scanner.ts and run against the second commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the third commit's scanner.ts and run against its scanner.test.ts and
          log-lines.test.ts (expected: CAUGHT)."""
import subprocess, sys, pathlib, hashlib
repo = pathlib.Path(sys.argv[1])
which = sys.argv[2]
S = "tests/src/privacy/scanner.ts"
ANY = "() => true"
STATUS = "(value: unknown) => Number.isInteger(value) && (value as number) >= 100 && (value as number) <= 599,"
TIME = '["time", ["a whole number of 0 or more", isCount]],'
MS = '["ms", ["a whole number of 0 or more", isCount]],'
KEPT = '["kept", ["a whole number of 0 or more", isCount]],'
IDS = "new Set(OPERATIONS.map((operation) => operation.id));"
IDS_PATHS = "new Set(OPERATIONS.flatMap((operation) => [operation.id, operation.path]));"
BEFORE = [
    ("op-ids-with-paths", S, IDS, IDS_PATHS),
]
LEVEL = "(value: unknown) => PINO_LEVELS.has(value)]],"
MSG = '["msg", ["one of the messages the API writes", (value: unknown) => LOG_MESSAGES.has(value)]],'
OP = '["op", ["one of the contract\'s operation ids", (value: unknown) => OPERATION_IDS.has(value)]],'
PRE = '["preflight", ["one of the contract\'s operation ids", (value: unknown) => OPERATION_IDS.has(value)]],'
TROUBLE = "      (value: unknown) => TROUBLES.has(value),"
ERR_TYPE = '        typeof value["type"] === "string" &&\n        ERROR_TYPE.test(value["type"]) &&\n'
ERR_CODE = '        (!("code" in value) || (typeof value["code"] === "string" && ERROR_CODE.test(value["code"]))) &&\n'
AFTER = [
    # the call removed: no value's kind is asked
    ("call-removed", S, "if (kind !== undefined && !kind[1](value))", "if (false && kind !== undefined && !kind[1](value))"),
    # each kind made to accept anything, one at a time
    ("level-any", S, LEVEL, f"{ANY}]],"),
    ("time-any", S, TIME, TIME.replace("isCount", ANY)),
    ("msg-any", S, MSG, MSG.replace("(value: unknown) => LOG_MESSAGES.has(value)", ANY)),
    ("op-any", S, OP, OP.replace("(value: unknown) => OPERATION_IDS.has(value)", ANY)),
    ("preflight-any", S, PRE, PRE.replace("(value: unknown) => OPERATION_IDS.has(value)", ANY)),
    ("status-any", S, STATUS, f"{ANY},"),
    ("ms-any", S, MS, MS.replace("isCount", ANY)),
    ("err-any", S, "      (value: unknown) =>\n        isObject(value) &&\n", "      (value: unknown) =>\n        true ||\n        isObject(value) &&\n"),
    ("trouble-any", S, TROUBLE, f"      {ANY},"),
    ("kept-any", S, KEPT, KEPT.replace("isCount", ANY)),
    # a whole number not required: any number of 0 or more for ms
    ("ms-fraction", S, MS, MS.replace("isCount", '(value: unknown) => typeof value === "number" && value >= 0')),
    # a negative count accepted
    ("kept-negative", S, KEPT, KEPT.replace("isCount", "(value: unknown) => Number.isSafeInteger(value)")),
    # the status's range dropped
    ("status-no-range", S, STATUS, "(value: unknown) => Number.isInteger(value),"),
    # pino's levels not checked: any number
    ("level-any-number", S, LEVEL, '(value: unknown) => typeof value === "number"]],'),
    # err's extra keys accepted
    ("err-extra-keys", S, ' &&\n        Object.keys(value).every((key) => key === "type" || key === "code"),', ","),
    # err's code not checked
    ("err-code-unchecked", S, ERR_CODE, ""),
    # err without type accepted
    ("err-type-optional", S, ERR_TYPE, '        (!("type" in value) || (typeof value["type"] === "string" && ERROR_TYPE.test(value["type"]))) &&\n'),
    # kept left out of LOG_KEYS
    ("kept-not-a-key", S, '  "trouble",\n  "kept",\n]);', '  "trouble",\n]);'),
    # the problem names the value instead of its key
    ("problem-names-value", S, "problems.push(`a value at $.${key} that isn't ${kind[0]}`)", "problems.push(`a value at $.${JSON.stringify(value)} that isn't ${kind[0]}`)"),
    # the first review's six slips (S1)
    ("status-fraction", S, STATUS, '(value: unknown) => typeof value === "number" && value >= 100 && value <= 599,'),
    ("time-any-number", S, TIME, TIME.replace("isCount", '(value: unknown) => typeof value === "number"')),
    ("op-objects", S, OP, OP.replace("OPERATION_IDS.has(value)", "OPERATION_IDS.has(value) || isObject(value)")),
    ("msg-objects", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", "LOG_MESSAGES.has(value) || isObject(value)")),
    ("preflight-numbers", S, PRE, PRE.replace("OPERATION_IDS.has(value)", 'OPERATION_IDS.has(value) || typeof value === "number"')),
    ("kept-strings", S, KEPT, KEPT.replace("isCount", '(value: unknown) => isCount(value) || typeof value === "string"')),
    # the narrowing undone (the first review, S3): any string for an operation id, a preflight, a trouble,
    # an error's class or code
    ("op-any-string", S, OP, OP.replace("OPERATION_IDS.has(value)", 'typeof value === "string"')),
    ("preflight-any-string", S, PRE, PRE.replace("OPERATION_IDS.has(value)", 'typeof value === "string"')),
    ("trouble-any-string", S, TROUBLE, '      (value: unknown) => typeof value === "string",'),
    ("err-type-any-string", S, ERR_TYPE, '        typeof value["type"] === "string" &&\n'),
    ("err-code-any-string", S, ERR_CODE, '        (!("code" in value) || typeof value["code"] === "string") &&\n'),
    # a kind drawn tighter than the API writes (the first review, N1): refuses real lines
    ("count-above-zero", S, "Number.isSafeInteger(value) && (value as number) >= 0;", "Number.isSafeInteger(value) && (value as number) > 0;"),
    ("level-50-dropped", S, "new Set([10, 20, 30, 40, 50, 60]);", "new Set([10, 20, 30, 40, 60]);"),
    ("status-from-101", S, STATUS, STATUS.replace(">= 100", ">= 101")),
    ("status-to-598", S, STATUS, STATUS.replace("<= 599", "<= 598")),
    ("trouble-word-dropped", S, '"malformed", "empty", "paused"]);', '"malformed", "empty"]);'),
    ("err-type-two-letters", S, "/^[A-Za-z][A-Za-z0-9_]{0,63}$/;", "/^[A-Za-z][A-Za-z0-9_]{1,63}$/;"),
    ("err-code-63", S, "/^[A-Za-z0-9_]{1,64}$/;", "/^[A-Za-z0-9_]{1,63}$/;"),
    # the narrow check of the first review's fixes: a message held to any string, any case of one of the list's,
    # or anything that starts with one; a message of the list dropped; and the operation ids holding the paths too
    ("msg-any-string", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string"')),
    ("msg-any-case", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string" && [...LOG_MESSAGES].some((m) => String(m).toLowerCase() === value.toLowerCase())')),
    ("msg-starts-with", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string" && [...LOG_MESSAGES].some((m) => value.startsWith(String(m)))')),
    ("closing-message-dropped", S, '  "request aborted - refusing to accept new requests as server is closing",\n', ""),
    ("error-message-dropped", S, '  "request failed",\n  "error",\n', '  "request failed",\n'),
    ("op-ids-with-paths", S, IDS, IDS_PATHS),
]
ENTRIES = BEFORE if which == "before" else AFTER
TESTS = ["src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]

def git(*args):
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True).stdout
print(which, "| tests:", " ".join(TESTS))
print(git("log", "-1", "--format=%h %s").strip())
print("tree", git("rev-parse", "HEAD^{tree}").strip())
diff = git("diff")
print(git("diff", "--stat").rstrip())
print("diff sha256", hashlib.sha256(diff.encode()).hexdigest())
for name in [S] + ["tests/" + t for t in TESTS]:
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
    if old == new:
        print(f"{name}: changes nothing"); sys.exit(2)
    if "--check" in sys.argv:
        continue
    f.write_text(orig.replace(old, new))
    try:
        r = subprocess.run(["npx", "vitest", "run", *TESTS], cwd=repo / "tests", capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before, name
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0 and len(failed) > 0
    caught += ok
    print(f"{name}: {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode} by {len(failed)}: " + " | ".join(x[:110] for x in failed[:3]), flush=True)
print(f"caught {caught} of {len(ENTRIES)}" if "--check" not in sys.argv else f"anchors ok: {len(ENTRIES)}")
print("status after", repr(git("status", "--short")))
