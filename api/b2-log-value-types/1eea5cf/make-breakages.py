"""Make run10/breakages.py from run9/breakages.py: the ninth commit's survivors as BEFORE (the review's five ways of
taking a code near ERR_OSSL_X509V3_X509_V3_ROUTINES, each passing a whole phone number, and three more of the same kind:
the set read in either case, a code with digits joined to its end, a word inside it), and the same eight added to
AFTER, planted in the tenth commit."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run9/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the eighth commit found (its finding 1), planted in the eighth commit's
          scanner.ts and run against the eighth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the ninth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the ninth commit found (its finding 1), and three more of their kind,
          planted in the ninth commit's scanner.ts and run against the ninth commit's two test files (expected:
          SURVIVED).
  after:  every mistake, planted in the tenth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')

i = s.index("# The eighth commit's survivors (finding 1):")
j = s.index('LEVEL = ', i)
s = s[:i] + s[j:]


def beside(form):
    return f"(LONG_OPENSSL_CODES.has(value) || /{form}/.test(value) || ERROR_CODE_FORMS"


NEAR = [
    ("near-routines-word-after", beside("^ERR_OSSL_X509V3_X509_V3_ROUTINES(?:_[A-Z0-9]+)?$")),
    ("near-routines-any-v", beside("^ERR_OSSL_X509V3_X509_V[0-9]+_ROUTINES$")),
    ("near-routines-any-last-word", beside("^ERR_OSSL_X509V3_X509_V3_[A-Z0-9]+$")),
    ("near-any-library-routines", beside("^ERR_OSSL_(?:[A-Z0-9]+_)+ROUTINES$")),
    ("near-set-read-loosely", '(LONG_OPENSSL_CODES.has(value.replace(/_V[0-9]+_ROUTINES$/, "_V3_ROUTINES")) || ERROR_CODE_FORMS'),
    ("near-set-either-case", "(LONG_OPENSSL_CODES.has(value.toUpperCase()) || ERROR_CODE_FORMS"),
    ("near-routines-digits-joined", beside("^ERR_OSSL_X509V3_X509_V3_ROUTINES[0-9]*$")),
    ("near-routines-word-inside", beside("^ERR_OSSL_X509V3_(?:[A-Z0-9]+_)?X509_V3_ROUTINES$")),
]
near = ''.join(f'    ({n!r}, "tests/src/privacy/scanner.ts", HAS, {v!r}),\n' for n, v in NEAR)
rep('LEVEL = ', '''HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"
# The ninth commit's survivors (finding 1): a code near ERR_OSSL_X509V3_X509_V3_ROUTINES taken, five ways the review
# planted (a word after it, any V, any last word, any library's name before ROUTINES, the set read loosely), and three
# more of their kind (the set read in either case, digits joined to its end, a word inside it).
NEAR = [
''' + near + ''']
BEFORE = NEAR
LEVEL = ''')
rep('HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"\nLONG = ', 'LONG = ')
rep('''    ("code-65", S, LENGTH''', '''    # the narrow check of the ninth commit (finding 1): the same eight, each caught by the codes made from the four
    *NEAR,
    ("code-65", S, LENGTH''')
open(SP + '/p14/run10/breakages.py', 'w').write(s)
print("written")
