"""Make run11/breakages.py from run10/breakages.py: the tenth commit's survivors as BEFORE (the review's fifteen ways of
taking a code near one of the four codes of LONG_OPENSSL_CODES, each passing a person's digits split or short, joined to
an inner word, or under a count of eight over codes ending as the four do, and its aside, SQLSTATE's form chained by _),
and the same sixteen added to AFTER, planted in the eleventh commit."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run10/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the ninth commit found (its finding 1), and three more of their kind,
          planted in the ninth commit's scanner.ts and run against the ninth commit's two test files (expected:
          SURVIVED).
  after:  every mistake, planted in the tenth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the tenth commit found (its finding 1, and its aside), planted in the
          tenth commit's scanner.ts and run against the tenth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the eleventh commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')


def beside(form):
    return f"(LONG_OPENSSL_CODES.has(value) || /{form}/.test(value) || ERROR_CODE_FORMS"


SPLIT = [
    ("split-short-digit-words-before-routines", "HAS", beside("^ERR_OSSL_X509V3_X509_V3(?:_[0-9]{1,6})*_ROUTINES$")),
    ("split-short-words-after-routines", "HAS", beside("^ERR_OSSL_X509V3_X509_V3_ROUTINES(?:_[A-Z0-9]{1,6})*$")),
    ("split-digits-joined-after-x509", "HAS", beside("^ERR_OSSL_X509V3_X509[0-9]*_V3_ROUTINES$")),
    ("split-digits-joined-after-x509v3", "HAS", beside("^ERR_OSSL_X509V3[0-9]*_X509_V3_ROUTINES$")),
    ("split-digits-joined-after-v3", "HAS", beside("^ERR_OSSL_X509V3_X509_V3[0-9]*_ROUTINES$")),
    ("split-set-without-numeric-words-of-six", "HAS", '(LONG_OPENSSL_CODES.has(value.split("_").filter((w) => !/^[0-9]{1,6}$/.test(w)).join("_")) || ERROR_CODE_FORMS'),
    ("split-set-without-trailing-short-groups", "HAS", '(LONG_OPENSSL_CODES.has(value.replace(/(?:_[0-9]{1,4})+$/, "")) || ERROR_CODE_FORMS'),
    ("split-count-eight-any-routines", "HAS", beside("^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+(?:_[A-Z0-9]+)*_ROUTINES$")),
    ("split-count-eight-any-lib", "HAS", beside("^(?!(?:[^0-9]*[0-9]){9})ERR_OSSL_[A-Z0-9]+(?:_[A-Z0-9]+)*_LIB$")),
    ("split-set-short-digit-words-in-every-gap", "HAS", '([...LONG_OPENSSL_CODES].some((c) => new RegExp(`^${c.replace(/_/g, "_(?:[0-9]{1,4}_)*")}$`).test(value)) || ERROR_CODE_FORMS'),
    ("split-one-word-of-seven-digits-after", "HAS", beside("^ERR_OSSL_X509(?:V3)?_X509(?:V3|_V3)?_(?:LIB|ROUTINES)(?:_[0-9]{1,7})?$")),
    ("split-count-eight-by-ending", "HAS", beside("^(?!(?:[^0-9]*[0-9]){9})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*_(?:LIB|ROUTINES)$")),
    ("split-short-digit-words-before-lib", "HAS", beside("^ERR_OSSL_X509(?:V3)?_X509(?:V3)?(?:_[0-9]{1,6})*_LIB$")),
    ("split-digits-joined-after-a-library", "HAS", beside("^ERR_OSSL_X509(?:V3)?[0-9]*_X509(?:V3)?_LIB$")),
    ("split-short-words-inside-routines", "HAS", beside("^ERR_OSSL_X509V3_X509_(?:[A-Z0-9]{1,4}_){1,4}ROUTINES$")),
    ("split-sqlstate-chained", "SQL5", "  /^[0-9A-Z]{5}(?:_[0-9A-Z]{5})*$/,\n"),
]
split = ''.join(f'    ({n!r}, "tests/src/privacy/scanner.ts", {o}, {v!r}),\n' for n, o, v in SPLIT)
rep('BEFORE = NEAR\n', '''SQL5 = "  /^[0-9A-Z]{5}$/,\\n"
# The tenth commit's survivors (finding 1, and its aside): a code near one of the four taken, with a person's digits
# split in short runs or of seven, joined to an inner word, or under a count of eight over codes ending as the four do;
# and SQLSTATE's form chained by _.
SPLIT = [
''' + split + ''']
BEFORE = SPLIT
''')
rep('''    *NEAR,
    ("code-65", S, LENGTH''', '''    *NEAR,
    # the narrow check of the tenth commit (finding 1, and its aside): the same sixteen, each caught by the codes made
    # from the four with a person's digits in other shapes, joined to each word and in place of the middle, and by the
    # phone number in two runs of five
    *SPLIT,
    ("code-65", S, LENGTH''')
open(SP + '/p14/run11/breakages.py', 'w').write(s)
print("written")
