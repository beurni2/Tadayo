"""Plant one mistake at a time in the log check (docs/plans/api-b2-log-value-types.md section 4), run the check's
own tests, expect a failure, restore the file and check its hash. Prints the commit, the tree, the diff against the
commit with its hash and each file's hash first.
python3 -I breakages.py <worktree> before|after [--check]
  before: the survivors the narrow check of the tenth commit found (its finding 1, and its aside), planted in the
          tenth commit's scanner.ts and run against the tenth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the eleventh commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""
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
HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"
# The ninth commit's survivors (finding 1): a code near ERR_OSSL_X509V3_X509_V3_ROUTINES taken, five ways the review
# planted (a word after it, any V, any last word, any library's name before ROUTINES, the set read loosely), and three
# more of their kind (the set read in either case, digits joined to its end, a word inside it).
NEAR = [
    ('near-routines-word-after', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_ROUTINES(?:_[A-Z0-9]+)?$/.test(value) || ERROR_CODE_FORMS'),
    ('near-routines-any-v', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V[0-9]+_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('near-routines-any-last-word', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_[A-Z0-9]+$/.test(value) || ERROR_CODE_FORMS'),
    ('near-any-library-routines', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_(?:[A-Z0-9]+_)+ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('near-set-read-loosely', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value.replace(/_V[0-9]+_ROUTINES$/, "_V3_ROUTINES")) || ERROR_CODE_FORMS'),
    ('near-set-either-case', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value.toUpperCase()) || ERROR_CODE_FORMS'),
    ('near-routines-digits-joined', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_ROUTINES[0-9]*$/.test(value) || ERROR_CODE_FORMS'),
    ('near-routines-word-inside', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_(?:[A-Z0-9]+_)?X509_V3_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
]
SQL5 = "  /^[0-9A-Z]{5}$/,\n"
# The tenth commit's survivors (finding 1, and its aside): a code near one of the four taken, with a person's digits
# split in short runs or of seven, joined to an inner word, or under a count of eight over codes ending as the four do;
# and SQLSTATE's form chained by _.
SPLIT = [
    ('split-short-digit-words-before-routines', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3(?:_[0-9]{1,6})*_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-short-words-after-routines', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_ROUTINES(?:_[A-Z0-9]{1,6})*$/.test(value) || ERROR_CODE_FORMS'),
    ('split-digits-joined-after-x509', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509[0-9]*_V3_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-digits-joined-after-x509v3', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3[0-9]*_X509_V3_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-digits-joined-after-v3', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3[0-9]*_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-set-without-numeric-words-of-six', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value.split("_").filter((w) => !/^[0-9]{1,6}$/.test(w)).join("_")) || ERROR_CODE_FORMS'),
    ('split-set-without-trailing-short-groups', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value.replace(/(?:_[0-9]{1,4})+$/, "")) || ERROR_CODE_FORMS'),
    ('split-count-eight-any-routines', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+(?:_[A-Z0-9]+)*_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-count-eight-any-lib', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+(?:_[A-Z0-9]+)*_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ('split-set-short-digit-words-in-every-gap', "tests/src/privacy/scanner.ts", HAS, '([...LONG_OPENSSL_CODES].some((c) => new RegExp(`^${c.replace(/_/g, "_(?:[0-9]{1,4}_)*")}$`).test(value)) || ERROR_CODE_FORMS'),
    ('split-one-word-of-seven-digits-after', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)(?:_[0-9]{1,7})?$/.test(value) || ERROR_CODE_FORMS'),
    ('split-count-eight-by-ending', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*_(?:LIB|ROUTINES)$/.test(value) || ERROR_CODE_FORMS'),
    ('split-short-digit-words-before-lib', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?(?:_[0-9]{1,6})*_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ('split-digits-joined-after-a-library', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?[0-9]*_X509(?:V3)?_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ('split-short-words-inside-routines', "tests/src/privacy/scanner.ts", HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_(?:[A-Z0-9]{1,4}_){1,4}ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('split-sqlstate-chained', "tests/src/privacy/scanner.ts", SQL5, '  /^[0-9A-Z]{5}(?:_[0-9A-Z]{5})*$/,\n'),
]
BEFORE = SPLIT
LEVEL = "(value: unknown) => PINO_LEVELS.has(value)]],"
MSG = '["msg", ["one of the messages the API writes", (value: unknown) => LOG_MESSAGES.has(value)]],'
OP = '["op", ["one of the contract\'s operation ids", (value: unknown) => OPERATION_IDS.has(value)]],'
PRE = '["preflight", ["one of the contract\'s operation ids", (value: unknown) => OPERATION_IDS.has(value)]],'
TROUBLE = "      (value: unknown) => TROUBLES.has(value),"
ERR_TYPE = '        ERROR_CLASSES.has(value["type"]) &&\n'
ERR_CODE = '        (!("code" in value) || isErrorCode(value["code"])) &&\n'
SQLSTATE = "  /^[0-9A-Z]{5}$/,\n"
CAPITALS = "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"
ACCEPT = 'throw new InputFault("accept_invitation_1", "clubs: the caller is an account id");'
LONG = '  "ERR_OSSL_X509V3_X509_V3_ROUTINES",\n]);'
SITE = "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"
PINO = 'export const PINO_KEYS: ReadonlySet<string> = new Set(["level", "time", "msg"]);'
LENGTH = '  value.length <= 64 &&\n  (LONG_OPENSSL_CODES'
TIE = "    else if (own !== undefined && !own.has(key) && !PINO_KEYS.has(key))"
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
    ("ms-fraction", S, MS, MS.replace("isCount", '(value: unknown) => typeof value === "number" && value >= 0')),
    ("kept-negative", S, KEPT, KEPT.replace("isCount", "(value: unknown) => Number.isSafeInteger(value)")),
    ("status-no-range", S, STATUS, "(value: unknown) => Number.isInteger(value),"),
    ("level-any-number", S, LEVEL, '(value: unknown) => typeof value === "number"]],'),
    ("err-extra-keys", S, ' &&\n        Object.keys(value).every((key) => key === "type" || key === "code"),', ","),
    ("err-code-unchecked", S, ERR_CODE, ""),
    ("err-type-optional", S, ERR_TYPE, '        (!("type" in value) || ERROR_CLASSES.has(value["type"])) &&\n'),
    # kept left out of the failure counts' line, so of LOG_KEYS
    ("kept-not-a-key", S, '  ["failure not counted", new Set(["err", "kept"])],', '  ["failure not counted", new Set(["err"])],'),
    ("problem-names-value", S, "problems.push(`a value at $.${key} that isn't ${kind[0]}`)", "problems.push(`a value at $.${JSON.stringify(value)} that isn't ${kind[0]}`)"),
    # the first review's slips (S1)
    ("status-fraction", S, STATUS, '(value: unknown) => typeof value === "number" && value >= 100 && value <= 599,'),
    ("time-any-number", S, TIME, TIME.replace("isCount", '(value: unknown) => typeof value === "number"')),
    ("op-objects", S, OP, OP.replace("OPERATION_IDS.has(value)", "OPERATION_IDS.has(value) || isObject(value)")),
    ("msg-objects", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", "LOG_MESSAGES.has(value) || isObject(value)")),
    ("preflight-numbers", S, PRE, PRE.replace("OPERATION_IDS.has(value)", 'OPERATION_IDS.has(value) || typeof value === "number"')),
    ("kept-strings", S, KEPT, KEPT.replace("isCount", '(value: unknown) => isCount(value) || typeof value === "string"')),
    # the narrowing undone (the first review, S3)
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
    # the narrow check of the first review's fixes
    ("msg-any-string", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string"')),
    ("msg-any-case", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string" && [...LOG_MESSAGES].some((m) => String(m).toLowerCase() === value.toLowerCase())')),
    ("msg-starts-with", S, MSG, MSG.replace("LOG_MESSAGES.has(value)", 'typeof value === "string" && [...LOG_MESSAGES].some((m) => value.startsWith(String(m)))')),
    ("closing-message-dropped", S, '  ["request aborted - refusing to accept new requests as server is closing", new Set(["reqId"])],\n', ""),
    ("error-message-dropped", S, '  ["error", new Set(["reqId", "err"])],\n', ""),
    ("op-ids-with-paths", S, IDS, IDS_PATHS),
    # the narrow check of the third commit: a message added to the list (S2); a key tied to no message, a key added to
    # a message's line, no message allowed (S1); a class added to the list, a class of the API's dropped, and a code
    # form loosened or drawn tighter than the API's codes (S3, S4)
    ("message-added", S, '  ["database slow", new Set(["reqId"])],\n', '  ["database slow", new Set(["reqId"])],\n  ["storage path", new Set(["reqId"])],\n'),
    ("keys-not-tied", S, TIE, "    else if (false)"),
    ("kept-on-the-request-line", S, '  ["request", new Set(["reqId", "op", "preflight", "status", "ms"])],', '  ["request", new Set(["reqId", "op", "preflight", "status", "ms", "kept"])],'),
    ("reqid-on-the-counts-line", S, '  ["failure not counted", new Set(["err", "kept"])],', '  ["failure not counted", new Set(["reqId", "err", "kept"])],'),
    ("no-message-allowed", S, '  if (!("msg" in entry)) problems.push("a line with no message");\n', ""),
    ("class-added", S, '  "StorageUnavailable",\n]);', '  "StorageUnavailable",\n  "Widget",\n]);'),
    ("class-name-added", S, '  "StorageUnavailable",\n]);', '  "StorageUnavailable",\n  "Priya",\n]);'),
    ("postgres-class-dropped", S, '  "PostgresError",\n', ""),
    ("code-takes-dash", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9-]*(?:_[A-Z0-9-]+)*$/,\n"),
    ("code-takes-plus", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z+][A-Z0-9+]*(?:_[A-Z0-9]+)*$/,\n"),
    ("code-takes-at", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9@]*(?:_[A-Z0-9]+)*$/,\n"),
    ("code-takes-small-letters", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)*$/,\n"),
    ("code-from-a-digit", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z0-9][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("sqlstate-4-to-6", S, SQLSTATE, "  /^[0-9A-Z]{4,6}$/,\n"),
    ("sqlstate-dropped", S, SQLSTATE, ""),
    ("site-code-33", S, SITE, "  /^(?=.{1,33}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-31", S, SITE, "  /^(?=.{1,31}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-no-number", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*$/,\n"),
    ("site-code-takes-dash", S, SITE, "  /^(?=.{1,32}$)[a-z-]+(?:_[a-z-]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-takes-at", S, SITE, "  /^(?=.{1,32}$)[a-z@]+(?:_[a-z@]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-takes-plus", S, SITE, "  /^(?=.{1,32}$)[a-z+]+(?:_[a-z+]+)*_[0-9]{1,3}$/,\n"),
    # the narrow check of the fourth commit: its finding 2's survivors on the new forms, each loosening of the new
    # forms (finding 1), each drawn tighter than the real codes, the classes added (nit 3) and pino's keys (nit 4)
    ("sqlstate-any-case", S, SQLSTATE, "  /^[0-9A-Z]{5}$/i,\n"),
    ("site-any-case", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/i,\n"),
    ("capitals-any-case", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/i,\n"),
    ("capitals-take-dot", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9.]*(?:_[A-Z0-9.]+)*$/,\n"),
    ("site-takes-dot", S, SITE, "  /^(?=.{1,32}$)[a-z.]+(?:_[a-z.]+)*_[0-9]{1,3}$/,\n"),
    ("capitals-take-space", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9 ]*(?:_[A-Z0-9 ]+)*$/,\n"),
    ("site-takes-space", S, SITE, "  /^(?=.{1,32}$)[a-z ]+(?:_[a-z ]+)*_[0-9]{1,3}$/,\n"),
    ("site-takes-slash", S, SITE, "  /^(?=.{1,32}$)[a-z/]+(?:_[a-z/]+)*_[0-9]{1,3}$/,\n"),
    ("site-takes-colon", S, SITE, "  /^(?=.{1,32}$)[a-z:]+(?:_[a-z:]+)*_[0-9]{1,3}$/,\n"),
    ("capitals-double-or-end-underscore", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]*)*$/,\n"),
    ("site-double-underscore", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_+[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-no-underscore-before-number", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_?[0-9]{1,3}$/,\n"),
    ("site-number-optional", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,3})?$/,\n"),
    ("site-digit-in-a-word", S, SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9]*(?:_[a-z0-9]+)*_[0-9]{1,3}$/,\n"),
    ("site-number-4-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,4}$/,\n"),
    ("site-number-any-length", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]+$/,\n"),
    ("site-number-2-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,2}$/,\n"),
    ("capitals-any-digits", S, CAPITALS, "  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-3-digits", S, CAPITALS, "  /^(?!.*[0-9]{4})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-1-digit", S, CAPITALS, "  /^(?!.*[0-9]{2})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-word-from-a-letter", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z][A-Z0-9]*)*$/,\n"),
    ("suppressed-class-dropped", S, '  "SuppressedError",\n', ""),
    ("abort-class-dropped", S, '  "AbortError",\n', ""),
    ("timeout-class-dropped", S, '  "TimeoutError",\n', ""),
    ("negotiate-class-dropped", S, '  "NegotiateProtocolVersion",\n', ""),
    ("function-call-class-dropped", S, '  "FunctionCallResponse",\n', ""),
    ("pino-keys-gain-op", S, PINO, PINO.replace('"msg"]', '"msg", "op"]')),
    ("pino-keys-gain-preflight", S, PINO, PINO.replace('"msg"]', '"msg", "preflight"]')),
    # the narrow check of the fifth commit: its finding 3 on the new form, the digit cap moved either way or back to
    # the fifth commit's rule, and a site the walk must refuse (a number of four digits, a digit in a word, a code
    # that isn't written out)
    ("capitals-first-letter-either-case", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Za-z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-later-words-either-case", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Za-z0-9]+)*$/,\n"),
    ("site-later-words-either-case", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-zA-Z]+)*_[0-9]{1,3}$/,\n"),
    ("capitals-7-digits", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){8})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-5-digits", S, CAPITALS, "  /^(?!(?:[^0-9]*[0-9]){6})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-no-three-in-a-row", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("site-at-four-digits", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT, ACCEPT.replace('"accept_invitation_1"', '"accept_invitation_1000"')),
    ("site-digit-in-a-word", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT, ACCEPT.replace('"accept_invitation_1"', '"accept_invitation2_1"')),
    ("site-not-written-out", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT, ACCEPT.replace('"accept_invitation_1"', '["accept", "invitation", "1"].join("_")')),
    # the narrow check of the sixth commit: the site form's later words taking digits (finding 3), a site code put
    # together (finding 5), and each mistake in the OpenSSL form (finding 1): dropped, a library's name lost, any
    # name, the six names in Node's map holding a digit, Node's prefix or its OSSL_ optional, the count moved either
    # way, dropped or read over the whole code, small letters or . in the reason (made again for the eighth commit's
    # form, then for the ninth commit's set, below)
    ("site-later-words-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z0-9]+)*_[0-9]{1,3}$/,\n"),
    ("site-put-together", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT, ACCEPT.replace('"accept_invitation_1"', '"accept_invitation_1" + String(1)')),
    # the narrow check of the seventh commit (findings 1 and 3), the OpenSSL form, and of the eighth (finding 1): its
    # four codes written out as a set (LONG_OPENSSL_CODES), each dropped, one added, the set unread, any code from
    # ERR_OSSL_X509 taken, the review's five loosenings of the eighth commit's form taken beside the set, and the
    # seventh commit's form beside it
    ("long-dropped-x509-x509v3", S, '  "ERR_OSSL_X509_X509V3_LIB",\n', ""),
    ("long-dropped-x509v3-x509", S, '  "ERR_OSSL_X509V3_X509_LIB",\n', ""),
    ("long-dropped-x509v3-x509v3", S, '  "ERR_OSSL_X509V3_X509V3_LIB",\n', ""),
    ("long-dropped-routines", S, LONG, "]);"),
    ("long-added", S, LONG, '  "ERR_OSSL_X509V3_X509_V3_ROUTINES",\n  "ERR_OSSL_X509V3_X509V3_X509_LIB",\n]);'),
    ("long-unread", S, HAS, "(ERROR_CODE_FORMS"),
    ("long-any-from-x509", S, HAS, '(value.startsWith("ERR_OSSL_X509") || ERROR_CODE_FORMS'),
    ("long-and-library-any-v", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V[0-9]+)?_X509(?:V3)?_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ("long-and-reason-any-v", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V[0-9]+)?_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ("long-and-library-any-digits", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X[0-9]+(?:V3)?_X509(?:V3)?_LIB$/.test(value) || ERROR_CODE_FORMS'),
    ("long-and-any-word-for-lib", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_[A-Z0-9]+$/.test(value) || ERROR_CODE_FORMS'),
    ("long-and-word-after-lib", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB(?:_[A-Z0-9]+)?$/.test(value) || ERROR_CODE_FORMS'),
    ("long-and-seventh-form", S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$/.test(value) || ERROR_CODE_FORMS'),
    # the narrow check of the ninth commit (finding 1): the same eight, each caught by the codes made from the four
    *NEAR,
    # the narrow check of the tenth commit (finding 1, and its aside): the same sixteen, each caught by the codes made
    # from the four with a person's digits in other shapes, joined to each word and in place of the middle, and by the
    # phone number in two runs of five
    *SPLIT,
    ("code-65", S, LENGTH, LENGTH.replace("<= 64", "<= 65")),
    ("code-63", S, LENGTH, LENGTH.replace("<= 64", "<= 63")),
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
