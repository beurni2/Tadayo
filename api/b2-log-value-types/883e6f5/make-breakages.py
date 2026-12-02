"""Make run9/breakages.py from run8/breakages.py: the eighth commit's survivors as BEFORE (the review's five loosenings
of its OpenSSL form, each passing a whole phone number), and the plants on the eighth commit's form replaced by plants
on the ninth commit's LONG_OPENSSL_CODES, its four codes written out as a set."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run8/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the seventh commit found (its finding 3), planted in the seventh
          commit's scanner.ts and run against the seventh commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the eighth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the eighth commit found (its finding 1), planted in the eighth commit's
          scanner.ts and run against the eighth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the ninth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')

i = s.index("# The seventh commit's survivors (finding 3):")
j = s.index('LEVEL = ', i)
s = s[:i] + r'''# The eighth commit's survivors (finding 1): its OpenSSL form loosened five ways, each passing a whole phone number.
OSSL8 = "  /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB$/,\n"
BEFORE = [
    ("ossl8-library-any-v", "tests/src/privacy/scanner.ts", OSSL8, OSSL8.replace("^ERR_OSSL_X509(?:V3)?_", "^ERR_OSSL_X509(?:V[0-9]+)?_")),
    ("ossl8-reason-any-v", "tests/src/privacy/scanner.ts", OSSL8, OSSL8.replace("_X509(?:V3)?_LIB$", "_X509(?:V[0-9]+)?_LIB$")),
    ("ossl8-library-any-digits", "tests/src/privacy/scanner.ts", OSSL8, OSSL8.replace("^ERR_OSSL_X509(?:V3)?_", "^ERR_OSSL_X[0-9]+(?:V3)?_")),
    ("ossl8-any-word-for-lib", "tests/src/privacy/scanner.ts", OSSL8, OSSL8.replace("_LIB$/", "_[A-Z0-9]+$/")),
    ("ossl8-word-after-lib", "tests/src/privacy/scanner.ts", OSSL8, OSSL8.replace("_LIB$/", "_LIB(?:_[A-Z0-9]+)?$/")),
]
''' + s[j:]

rep('OSSL = "  /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB$/,\\n"\n',
    'HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"\n'
    'LONG = \'  "ERR_OSSL_X509V3_X509_V3_ROUTINES",\\n]);\'\n')
rep("LENGTH = 'typeof value === \"string\" && value.length <= 64 && ERROR_CODE_FORMS'\n",
    "LENGTH = '  value.length <= 64 &&\\n  (LONG_OPENSSL_CODES'\n")

a = s.index("    # the narrow check of the seventh commit (findings 1 and 3): the OpenSSL form,")
b = s.index('    ("code-65", S, LENGTH')
old = s[a:b]
assert old.count('("ossl-') == 10, old.count('("ossl-')


def beside(form):
    return f"(LONG_OPENSSL_CODES.has(value) || /{form}/.test(value) || ERROR_CODE_FORMS"


s = s[:a] + r'''    # the narrow check of the seventh commit (findings 1 and 3), the OpenSSL form, and of the eighth (finding 1): its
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
    ("long-and-library-any-v", S, HAS, ''' + repr(beside("^ERR_OSSL_X509(?:V[0-9]+)?_X509(?:V3)?_LIB$")) + r'''),
    ("long-and-reason-any-v", S, HAS, ''' + repr(beside("^ERR_OSSL_X509(?:V3)?_X509(?:V[0-9]+)?_LIB$")) + r'''),
    ("long-and-library-any-digits", S, HAS, ''' + repr(beside("^ERR_OSSL_X[0-9]+(?:V3)?_X509(?:V3)?_LIB$")) + r'''),
    ("long-and-any-word-for-lib", S, HAS, ''' + repr(beside("^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_[A-Z0-9]+$")) + r'''),
    ("long-and-word-after-lib", S, HAS, ''' + repr(beside("^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB(?:_[A-Z0-9]+)?$")) + r'''),
    ("long-and-seventh-form", S, HAS, ''' + repr(beside("^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$")) + r'''),
''' + s[b:]
rep("""    # way, dropped or read over the whole code, small letters or . in the reason (made again for the eighth commit's
    # form, below)
""", """    # way, dropped or read over the whole code, small letters or . in the reason (made again for the eighth commit's
    # form, then for the ninth commit's set, below)
""")
open(SP + '/p14/run9/breakages.py', 'w').write(s)
print("written")
