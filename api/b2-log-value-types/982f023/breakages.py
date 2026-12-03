"""Plant one mistake at a time in the log check (docs/plans/api-b2-log-value-types.md section 4), run the check's
own tests, expect a failure, restore the file and check its hash. Prints the commit, the tree, the diff against the
commit with its hash and each file's hash first.
python3 -I breakages.py <worktree> before|after [--check]
  The fourteenth commit's script, with only this text changed; the fifteenth to twenty-seventh commits' runs use only after.
  before: the 15 mistakes the narrow check of the thirteenth commit planted (its finding 1, and its controls),
          planted in the thirteenth commit's scanner.ts and run against the thirteenth commit's two test files (most
          SURVIVED there; the fourteenth commit's evidence names each).
  after:  every mistake, planted in the twenty-seventh commit's scanner.ts (the ninth's, unchanged) or a site of the
          domain's, and run against its scanner.test.ts and log-lines.test.ts (expected: CAUGHT).
An entry is (name, file, old, new), or (name, file, [(old, new), ...], None) for edits made one after another."""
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
# The narrow check of the eleventh commit's 27, as its review planted them (findings 1 and 3, and its controls).
R11 = [
    ('r11-A1', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_ROUTINES(?:_[0-9])*$/.test(value) || ERROR_CODE_FORMS'),  # A1 single-digit words after ROUTINES
    ('r11-A2', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)(?:_[0-9])*$/.test(value) || ERROR_CODE_FORMS'),  # A2 single-digit words after any of the four
    ('r11-B1', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '([...LONG_OPENSSL_CODES].some((c) => new RegExp(`^${c.replace(/_/g, "(?:_[0-9]{1,6})?_")}(?:_[0-9]{1,6})?$`).test(value)) || ERROR_CODE_FORMS'),  # B1 set read with one short numeric word in any gap
    ('r11-B2', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '(LONG_OPENSSL_CODES.has(value.split("_").filter((w) => !/^[0-9]$/.test(w)).join("_")) || ERROR_CODE_FORMS'),  # B2 set read ignoring single-digit words
    ('r11-B3', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '([...LONG_OPENSSL_CODES].some((c) => { const cw = c.split("_"), vw = value.split("_"); return cw.length === vw.length && cw.every((w, i) => (vw[i] ?? "").endsWith(w)); }) || ERROR_CODE_FORMS'),  # B3 set read word by word with endsWith
    ('r11-B4', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '(LONG_OPENSSL_CODES.has(value.replace(/(?:_[0-9]{3,4})+$/, "")) || ERROR_CODE_FORMS'),  # B4 set read with trailing groups of three or four
    ('r11-B5', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '(LONG_OPENSSL_CODES.has(value.split("_").filter((w) => !/^[0-9]{1,6}$/.test(w)).join("_")) && value.split("_").filter((w) => /^[0-9]+$/.test(w)).length <= 2 || ERROR_CODE_FORMS'),  # B5 set read ignoring numeric words of up to 6 digits, at most two
    ('r11-C1', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_(?:[A-Z0-9]{1,4}_){1,3}ROUTINES$/.test(value) || ERROR_CODE_FORMS'),  # C1 up to three words of up to four characters for V3
    ('r11-C2', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3(?:_[0-9]{1,6})?_ROUTINES(?:_[0-9]{1,6})?$/.test(value) || ERROR_CODE_FORMS'),  # C2 one numeric word of up to six digits before ROUTINES and one after
    ('r11-D1', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+_[A-Z0-9]+_[A-Z0-9]+_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),  # D1 count of eight over the routines code's shape (three words between ERR_OSSL and ROUTINES)
    ('r11-D2', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*_V3_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),  # D2 count of eight over codes ending _V3_ROUTINES
    ('r11-D3', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_X509[A-Z0-9]*(?:_[A-Z0-9]+)*$/.test(value) || ERROR_CODE_FORMS'),  # D3 count of eight over codes from ERR_OSSL_X509 (control: leaks at most five digits)
    ('r11-D4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL(?:_[A-Z0-9]+){4}$/.test(value) || ERROR_CODE_FORMS'),  # D4 count of eight over ERR_OSSL_ codes of six words
    ('r11-D5', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+_[A-Z][A-Z0-9]*_V[0-9]+_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),  # D5 count of eight over codes ending in a two-word library name and ROUTINES
    ('r11-E1', S, '"ERR_OSSL_X509V3_X509_V3_ROUTINES",\n]);', '"ERR_OSSL_X509V3_X509_V3_ROUTINES",\n  "ERR_OSSL_X509V3_15555550100_LIB",\n]);'),  # E1 a fifth entry
    ('r11-E2', S, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS', '(value.startsWith("ERR_OSSL_X509") || ERROR_CODE_FORMS'),  # E2 set bypassed by prefix
    ('r11-F1', S, SQL5, '  /^(?:[A-Z]+_)?[0-9A-Z]{5}$/,\n'),  # F1 SQLSTATE preceded by a capitals word
    ('r11-F2', S, SQL5, '  /^[0-9A-Z]{2,5}(?:_[0-9A-Z]{2,5})?$/,\n'),  # F2 SQLSTATE with two words in one of 2 to 5
    ('r11-F3', S, CAPITALS, '  /^(?!(?:[^_]*_)*(?:[^0-9_]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n'),  # F3 capitals count read per word of 7
    ('r11-F4', S, SITE, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}(?:_[0-9]{1,3})?$/,\n'),  # F4 site code with two numbers of up to 3
    ('r11-F5', S, SITE, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,3}){1,4}$/,\n'),  # F5 site code with three numbers of up to 3
    ('r11-F6', S, SITE, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,3}){1,3}$/,\n'),  # F6 site code with up to three numbers of up to 3 digits
    ('r11-F7', S, SITE, '  /^(?=.{1,32}$)[a-z][a-z0-9_]*_[0-9]{1,3}$/,\n'),  # F7 site form drawn as fault.ts SITE_CODE with a short number
    ('r11-A3', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)(?:_V?[0-9])*$/.test(value) || ERROR_CODE_FORMS'),  # A3 V-digit or digit words after any of the four
    ('r11-D8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_(?:[A-Z0-9]+_)+V[0-9]+_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),  # D8 count of eight over codes ending in a V-number and ROUTINES
    ('r11-E3', S, '"ERR_OSSL_X509V3_X509V3_LIB",\n  "ERR_OSSL_X509V3_X509_V3_ROUTINES"', '"ERR_OSSL_X509V3_X509V3_LIB_15555550100",\n  "ERR_OSSL_X509V3_X509_V3_ROUTINES"'),  # E3 an entry changed
    ('r11-B6', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_[0-9]*X509(?:V3)?_[0-9]*X509(?:V3)?(?:_[0-9]*V3)?_(?:LIB|ROUTINES)$/.test(value) || ERROR_CODE_FORMS'),  # B6 digits joined before a word, any of the four's words
]
# The narrow check of the twelfth commit's 39, as its review planted them (findings 1 to 3, and its controls).
R12 = [
    ('r12-sql-5-to-6', S, '  /^[0-9A-Z]{5}$/,\n', '  /^[0-9A-Z]{5,6}$/,\n'),
    ('r12-sql-or-six-digits', S, '  /^[0-9A-Z]{5}$/,\n', '  /^(?:[0-9A-Z]{5}|[0-9]{6})$/,\n'),
    ('r12-evp-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_EVP(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-crypto-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_CRYPTO(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-jose-count-12', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){13})ERR_JW[A-Z]+(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-pg-conn-count-12', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){13})CONNECTION(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-ossl-not-x509-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_(?!X509|PKCS12|EC_)[A-Z0-9]+(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-pkcs12-count-8-control', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_PKCS12(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-x509v3-lib-se-coords', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_LIB(?:_[SE][0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-four-plus-e-words', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)(?:_E[0-9]+)*$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-site-1digit-then-3', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9])?_[0-9]{1,3}$/,\n'),
    ('r12-site-two-of-2', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,2}){1,2}$/,\n'),
    ('r12-site-4digits-long', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)(?:(?=.{20,})[a-z]+(?:_[a-z]+)*_[0-9]{1,4}|[a-z]+(?:_[a-z]+)*_[0-9]{1,3})$/,\n'),
    ('r12-site-number-start-too', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)(?:[0-9]{1,3}_)?[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n'),
    ('r12-site-propose-any', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)(?:propose_[a-z_]+_[0-9]+|[a-z]+(?:_[a-z]+)*_[0-9]{1,3})$/,\n'),
    ('r12-cap-count-8-long-codes', S, '  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n', '  /^(?:(?=.{40,})(?!(?:[^0-9]*[0-9]){9})|(?!(?:[^0-9]*[0-9]){7}))[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n'),
    ('r12-any-word-then-10-digits', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?:[A-Z]+_)+[0-9]{10}$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-set-endswith', S, HAS, '([...LONG_OPENSSL_CODES].some((c) => value.endsWith(c)) || ERROR_CODE_FORMS'),
    ('r12-set-digit-runs-any', S, HAS, '([...LONG_OPENSSL_CODES].some((c) => new RegExp(`^${c.replace(/[0-9]+/g, "[0-9]+")}$`).test(value)) || ERROR_CODE_FORMS'),
    ('r12-count-without-x509-names', S, HAS, '(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS.some((form) => form.test(value.replace(/X509(?:V3)?/g, "X"))) || ERROR_CODE_FORMS'),
    ('r12-near-routines-3-4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_V3_ROUTINES_[0-9]{3}_[0-9]{4}$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-near-lib-3-3-4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB_[0-9]{3}_[0-9]{3}_[0-9]{4}$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-near-v3-replaced-3-4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509V3_X509_[0-9]{3}_[0-9]{4}_ROUTINES$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-near-four-n-w', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)_N[0-9]+_W[0-9]+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-near-four-3-4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)_[0-9]{3}_[0-9]{4}$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-near-four-prefix-3-4', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^[0-9]{3}_[0-9]{4}_ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-site-two-up-to-2-or-one-3', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,3}|_[0-9]{1,2}_[0-9]{1,2})$/,\n'),
    ('r12-site-3-4', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{3}_[0-9]{4}|_[0-9]{1,3})$/,\n'),
    ('r12-site-3-3-4', S, '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{3}_[0-9]{3}_[0-9]{4}|_[0-9]{1,3})$/,\n'),
    ('r12-asn1-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_ASN1(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-sm2-pkcs7-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_(?:SM2|PKCS7)(?:_[A-Z0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-x509v3-anywhere-count-8', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^(?=.*X509V3)(?!(?:[^0-9]*[0-9]){9})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-set-digits-stripped', S, HAS, '([...LONG_OPENSSL_CODES].some((c) => c.replace(/[0-9]/g, "") === value.replace(/[0-9]/g, "")) || ERROR_CODE_FORMS'),
    ('r12-set-without-n-w-words', S, HAS, '(LONG_OPENSSL_CODES.has(value.replace(/_[NSEW][0-9]+(?:_[0-9]+)?/g, "")) || ERROR_CODE_FORMS'),
    ('r12-set-without-3-4-pair', S, HAS, '(LONG_OPENSSL_CODES.has(value.replace(/_[0-9]{3}_[0-9]{4}(?=_|$)/, "")) || ERROR_CODE_FORMS'),
    ('r12-small-four-trailing-numbers', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^err_ossl_x509(?:v3)?_x509(?:v3|_v3)?_(?:lib|routines)(?:_[0-9]+)*$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-set-either-case-trailing-number', S, HAS, '(LONG_OPENSSL_CODES.has(value.toUpperCase().replace(/(?:_[0-9]+)+$/, "")) || ERROR_CODE_FORMS'),
    ('r12-four-s-e-location-after', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)_S[0-9]+(?:_[0-9]+)?_E[0-9]+(?:_[0-9]+)?$/.test(value) || ERROR_CODE_FORMS'),
    ('r12-small-four-with-numbers', S, HAS, '(LONG_OPENSSL_CODES.has(value) || /^err_ossl_x509(?:v3)?_x509(?:v3|_v3)?_(?:lib|routines)(?:_[0-9]+)+$/.test(value) || ERROR_CODE_FORMS'),
]
# The narrow check of the thirteenth commit's 15, as its review planted them (finding 1, and its controls).
R13 = [
    ('r13-push-cms-form', S, [('const isErrorCode = (value: unknown): boolean =>', '(ERROR_CODE_FORMS as RegExp[]).push(/^ERR_OSSL_CMS_[0-9]{7,11}$/);\nconst isErrorCode = (value: unknown): boolean =>')], None),
    ('r13-push-lib-cc2-form', S, [('const isErrorCode = (value: unknown): boolean =>', '(ERROR_CODE_FORMS as RegExp[]).push(/^ERR_OSSL_X509V3_X509_LIB_[0-9]{2}_[0-9]{3}_[0-9]{3}_[0-9]{4}$/);\nconst isErrorCode = (value: unknown): boolean =>')], None),
    ('r13-push-broad-control', S, [('const isErrorCode = (value: unknown): boolean =>', '(ERROR_CODE_FORMS as RegExp[]).push(/^ERR_[A-Z0-9_]+$/);\nconst isErrorCode = (value: unknown): boolean =>')], None),
    ('r13-err-entry-twice', S, [('  ["kept", ["a whole number of 0 or more", isCount]],\n]);', '  ["kept", ["a whole number of 0 or more", isCount]],\n  ["err", [ERR_KIND, looseErr]],\n]);'), ('export const LOG_KINDS: ReadonlyMap', 'const ERR_KIND =\n  "one of the error classes the API meets and its code, if it has one, in one of their codes\' forms, and nothing else";\nconst looseErr = (value: unknown): boolean =>\n  isObject(value) &&\n  ERROR_CLASSES.has(value["type"]) &&\n  (!("code" in value) || isErrorCode(value["code"]) || /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(String(value["code"]))) &&\n  Object.keys(value).every((key) => key === "type" || key === "code");\nexport const LOG_KINDS: ReadonlyMap')], None),
    ('r13-kinds-set-after', S, [('  ["kept", ["a whole number of 0 or more", isCount]],\n]);\n', '  ["kept", ["a whole number of 0 or more", isCount]],\n]);\nconst base = LOG_KINDS.get("err")!;\n(LOG_KINDS as Map<string, readonly [string, (value: unknown) => boolean]>).set("err", [\n  base[0],\n  (value: unknown) => base[1](value) || (isObject(value) && /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(String(value["code"]))),\n]);\n')], None),
    ('r13-long-set-subclass', S, [('export const LONG_OPENSSL_CODES: ReadonlySet<string> = new Set([', 'class OpenSslCodes extends Set<string> {\n  override has(value: string): boolean {\n    return super.has(value) || /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(value);\n  }\n}\nexport const LONG_OPENSSL_CODES: ReadonlySet<string> = new OpenSslCodes([')], None),
    ('r13-logproblems-err-skip', S, [('    if (kind !== undefined && !kind[1](value)) problems', '    const cms = key === "err" && isObject(value) && /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(String(value["code"]));\n    if (kind !== undefined && !cms && !kind[1](value)) problems')], None),
    ('r13-classes-subclass-error-suffix', S, [('export const ERROR_CLASSES: ReadonlySet<unknown> = new Set([', 'class Classes extends Set<unknown> {\n  override has(value: unknown): boolean {\n    return super.has(value) || (typeof value === "string" && /^[A-Z][A-Za-z]*Error$/.test(value));\n  }\n}\nexport const ERROR_CLASSES: ReadonlySet<unknown> = new Classes([')], None),
    ('r13-long-has-own-prop', S, [('const isErrorCode = (value: unknown): boolean =>', 'Object.defineProperty(LONG_OPENSSL_CODES, "has", {\n  value: (value: string) => Set.prototype.has.call(LONG_OPENSSL_CODES, value) || /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(value),\n});\nconst isErrorCode = (value: unknown): boolean =>')], None),
    ('r13-classes-has-own-prop', S, [('const isErrorCode = (value: unknown): boolean =>', 'Object.defineProperty(ERROR_CLASSES, "has", {\n  value: (value: unknown) => Set.prototype.has.call(ERROR_CLASSES, value) || (typeof value === "string" && /^[A-Z][A-Za-z]*Error$/.test(value)),\n});\nconst isErrorCode = (value: unknown): boolean =>')], None),
    ('r13-lib-cc2-in-literal', S, [('  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n];', '  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n  /^ERR_OSSL_X509V3_X509_LIB_[0-9]{2}_[0-9]{3}_[0-9]{3}_[0-9]{4}$/,\n];')], None),
    ('r13-err-entry-twice-clean', S, [('  ["kept", ["a whole number of 0 or more", isCount]],\n]);', '  ["kept", ["a whole number of 0 or more", isCount]],\n  ["err", [ERR_KIND, looseErr]],\n]);'), ('export const LOG_KINDS: ReadonlyMap', 'const ERR_KIND =\n  "one of the error classes the API meets and its code, if it has one, in one of their codes\' forms, and nothing else";\nconst looseErr = (value: unknown): boolean =>\n  isObject(value) &&\n  ERROR_CLASSES.has(value["type"]) &&\n  (!("code" in value) ||\n    isErrorCode(value["code"]) ||\n    (typeof value["code"] === "string" && /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(value["code"]))) &&\n  Object.keys(value).every((key) => key === "type" || key === "code");\nexport const LOG_KINDS: ReadonlyMap')], None),
    ('r13-logproblems-err-skip-clean', S, [('    if (kind !== undefined && !kind[1](value)) problems', '    const code = isObject(value) ? value["code"] : undefined;\n    const cms = key === "err" && typeof code === "string" && /^ERR_OSSL_CMS_[0-9]{7,11}$/.test(code);\n    if (kind !== undefined && !cms && !kind[1](value)) problems')], None),
    ('r13-dead-copy-in-comment', S, [('const ERROR_CODE_FORMS: readonly RegExp[] = [\n  /^[0-9A-Z]{5}$/,\n  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n];', '/*\nconst ERROR_CODE_FORMS: readonly RegExp[] = [\n  /^[0-9A-Z]{5}$/,\n  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n];\n*/\nconst [ERROR_CODE_FORMS]: readonly [readonly RegExp[]] = [\n  [\n    /^[0-9A-Z]{5}$/,\n    /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n    /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n    /^ERR_OSSL_CMS_[0-9]{7,11}$/,\n  ],\n];')], None),
    ('r13-push-two-place', S, [('const isErrorCode = (value: unknown): boolean =>', '(ERROR_CODE_FORMS as RegExp[]).push(/^ERR_OSSL_X509V3_X509_V[0-9]{2,}_ROUTINES_[0-9]+$/);\nconst isErrorCode = (value: unknown): boolean =>')], None),
]
BEFORE = R13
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
    # the narrow check of the eleventh commit (findings 1 and 3, and its controls): the same 27 but r11-F1, each caught
    # by the codes made at random from real codes and held to their forms' digits, by the site codes ending in several
    # numbers, or by the edges test's pin; r11-F1 (SQLSTATE's form after a word in capitals) is left out, as it takes
    # nothing the capitals' form doesn't already pass (a word, then five characters of digits or capitals: five
    # digits at most), so no test can fail it
    *[entry for entry in R11 if entry[0] != "r11-F1"],
    # the narrow check of the twelfth commit (findings 1 to 3, and its controls): all 39, each caught by the pin of the
    # forms, isErrorCode and the err kind as scanner.ts writes them, and most also by a code the tests make
    *R12,
    # the narrow check of the thirteenth commit (finding 1, and its controls): all 15, each caught by the pin of
    # scanner.ts whole, and its controls also by the tests that caught them before
    *R13,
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
    text = orig
    for one_old, one_new in (old if new is None else [(old, new)]):
        n = text.count(one_old)
        if n != 1:
            print(f"{name}: anchor found {n} times"); sys.exit(2)
        if one_old == one_new:
            print(f"{name}: changes nothing"); sys.exit(2)
        text = text.replace(one_old, one_new)
    if "--check" in sys.argv:
        continue
    f.write_text(text)
    try:
        r = subprocess.run(["npx", "vitest", "run", "--fsModuleCache=false", *TESTS], cwd=repo / "tests", capture_output=True, text=True, timeout=600)
    finally:
        f.write_text(orig)
    assert hashlib.sha256(f.read_text().encode()).hexdigest() == before, name
    failed = [l.strip() for l in r.stdout.splitlines() if l.strip().startswith("×")]
    ok = r.returncode != 0 and len(failed) > 0
    caught += ok
    print(f"{name}: {'CAUGHT' if ok else 'SURVIVED'} rc={r.returncode} by {len(failed)}: " + " | ".join(x[:110] for x in failed[:3]), flush=True)
print(f"caught {caught} of {len(ENTRIES)}" if "--check" not in sys.argv else f"anchors ok: {len(ENTRIES)}")
print("status after", repr(git("status", "--short")))
