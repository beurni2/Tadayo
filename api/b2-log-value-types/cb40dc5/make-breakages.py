"""Make run8/breakages.py from run7/breakages.py: the seventh commit's survivors as BEFORE (the OpenSSL form's ^
dropped, its _ after the library's name optional), and the plants on the OpenSSL form replaced by plants on the eighth
commit's form, its three codes written out whole."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run7/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the sixth commit found (its findings 3 and 5), planted in the sixth
          commit's scanner.ts (or a site of the domain's) and run against the sixth commit's two test files
          (expected: SURVIVED).
  after:  every mistake, planted in the seventh commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the seventh commit found (its finding 3), planted in the seventh
          commit's scanner.ts and run against the seventh commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the eighth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')

i = s.index("# The sixth commit's survivors:")
j = s.index('LEVEL = ', i)
s = s[:i] + r'''# The seventh commit's survivors (finding 3): its OpenSSL form with ^ dropped, so words before the code pass, and with
# the _ after the library's name optional, so digits joined to it pass.
OSSL7 = "  /^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$/,\n"
BEFORE = [
    ("ossl7-no-caret", "tests/src/privacy/scanner.ts", OSSL7, OSSL7.replace("/^ERR_OSSL_", "/ERR_OSSL_")),
    ("ossl7-underscore-optional", "tests/src/privacy/scanner.ts", OSSL7, OSSL7.replace("X509(?:V3)?_(?!", "X509(?:V3)?_?(?!")),
]
''' + s[j:]

rep('OSSL = "  /^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$/,\\n"\n',
    'OSSL = "  /^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB$/,\\n"\n')

a = s.index("    # name, the six names in Node's map holding a digit,")
b = s.index('    ("code-65", S, LENGTH')
old = s[a:b]
assert old.count('("ossl-') == 13, old.count('("ossl-')
keep = '\n'.join(l for l in old.split('\n') if l.startswith('    ("site-'))
s = s[:a] + r'''    # name, the six names in Node's map holding a digit, Node's prefix or its OSSL_ optional, the count moved either
    # way, dropped or read over the whole code, small letters or . in the reason (made again for the eighth commit's
    # form, below)
''' + keep + r'''
    # the narrow check of the seventh commit (findings 1 and 3): the OpenSSL form, its three codes written out whole,
    # dropped, with a library's name or a reason's lost, with ^ or $ dropped, with any words for its reason or its
    # library, and the seventh commit's form back
    ("ossl-dropped", S, OSSL, ""),
    ("ossl-library-x509v3-only", S, OSSL, OSSL.replace("^ERR_OSSL_X509(?:V3)?_", "^ERR_OSSL_X509V3_")),
    ("ossl-library-x509-only", S, OSSL, OSSL.replace("^ERR_OSSL_X509(?:V3)?_", "^ERR_OSSL_X509_")),
    ("ossl-reason-x509v3-only", S, OSSL, OSSL.replace("_X509(?:V3)?_LIB$", "_X509V3_LIB$")),
    ("ossl-reason-x509-only", S, OSSL, OSSL.replace("_X509(?:V3)?_LIB$", "_X509_LIB$")),
    ("ossl-no-caret", S, OSSL, OSSL.replace("/^ERR_OSSL_", "/ERR_OSSL_")),
    ("ossl-no-dollar", S, OSSL, OSSL.replace("_LIB$/", "_LIB/")),
    ("ossl-any-reason", S, OSSL, OSSL.replace("_X509(?:V3)?_LIB$", "_[A-Z0-9_]+_LIB$")),
    ("ossl-any-library", S, OSSL, OSSL.replace("^ERR_OSSL_X509(?:V3)?_", "^ERR_OSSL_[A-Z0-9_]+_")),
    ("ossl-seventh-form", S, OSSL, OSSL7),
''' + s[b:]
open(SP + '/p14/run8/breakages.py', 'w').write(s)
print("written")
