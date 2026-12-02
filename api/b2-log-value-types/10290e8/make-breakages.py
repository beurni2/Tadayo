"""Make run7/breakages.py from run6/breakages.py: the sixth commit's survivors as BEFORE, and the plants of the narrow
check of the sixth commit added to AFTER (the site form's later words, a site code put together, the OpenSSL form)."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run6/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the fifth commit found (its finding 3), planted in the fifth commit's
          scanner.ts and run against the fifth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the sixth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the sixth commit found (its findings 3 and 5), planted in the sixth
          commit's scanner.ts (or a site of the domain's) and run against the sixth commit's two test files
          (expected: SURVIVED).
  after:  every mistake, planted in the seventh commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')

i = s.index("# The fifth commit's own anchors.")
j = s.index('LEVEL = ', i)
s = s[:i] + r'''# The sixth commit's survivors: the site form's later words taking digits (finding 3), and a site code put together,
# which the walk read as its first string (finding 5).
ACCEPT6 = 'throw new InputFault("accept_invitation_1", "clubs: the caller is an account id");'
SITE6 = "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"
BEFORE = [
    ("site-later-words-digits", "tests/src/privacy/scanner.ts", SITE6, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z0-9]+)*_[0-9]{1,3}$/,\n"),
    ("site-put-together", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT6, ACCEPT6.replace('"accept_invitation_1"', '"accept_invitation_1" + String(1)')),
]
''' + s[j:]

rep('\nSITE = ', '\nOSSL = "  /^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$/,\\n"\nSITE = ')

b = s.index('    ("code-65", S, LENGTH')
s = s[:b] + r'''    # the narrow check of the sixth commit: the site form's later words taking digits (finding 3), a site code put
    # together (finding 5), and each mistake in the OpenSSL form (finding 1): dropped, a library's name lost, any
    # name, the six names in Node's map holding a digit, Node's prefix or its OSSL_ optional, the count moved either
    # way, dropped or read over the whole code, small letters or . in the reason
    ("site-later-words-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z0-9]+)*_[0-9]{1,3}$/,\n"),
    ("site-put-together", "packages/domain/src/clubs/accept-invitation.ts", ACCEPT, ACCEPT.replace('"accept_invitation_1"', '"accept_invitation_1" + String(1)')),
    ("ossl-dropped", S, OSSL, ""),
    ("ossl-x509v3-only", S, OSSL, OSSL.replace("X509(?:V3)?_", "X509V3_")),
    ("ossl-x509-only", S, OSSL, OSSL.replace("X509(?:V3)?_", "X509_")),
    ("ossl-any-library", S, OSSL, OSSL.replace("X509(?:V3)?_", "[A-Z0-9]+_")),
    ("ossl-six-libraries", S, OSSL, OSSL.replace("X509(?:V3)?_", "(?:ASN1|PKCS7|PKCS12|SM2|X509|X509V3)_")),
    ("ossl-prefix-optional", S, OSSL, OSSL.replace("^ERR_OSSL_X509", "^(?:ERR_OSSL_)?X509")),
    ("ossl-OSSL-optional", S, OSSL, OSSL.replace("^ERR_OSSL_X509", "^ERR_(?:OSSL_)?X509")),
    ("ossl-7-digits", S, OSSL, OSSL.replace("{7}", "{8}")),
    ("ossl-5-digits", S, OSSL, OSSL.replace("{7}", "{6}")),
    ("ossl-no-count", S, OSSL, OSSL.replace("(?!(?:[^0-9]*[0-9]){7})", "")),
    ("ossl-count-whole-code", S, OSSL, "  /^(?!(?:[^0-9]*[0-9]){7})ERR_OSSL_X509(?:V3)?_[A-Z0-9]+(?:_[A-Z0-9]+)*$/,\n"),
    ("ossl-reason-either-case", S, OSSL, OSSL.replace("[A-Z0-9]+(?:_[A-Z0-9]+)*$", "[A-Za-z0-9]+(?:_[A-Za-z0-9]+)*$")),
    ("ossl-reason-takes-dot", S, OSSL, OSSL.replace("[A-Z0-9]+(?:_[A-Z0-9]+)*$", "[A-Z0-9.]+(?:_[A-Z0-9.]+)*$")),
''' + s[b:]
open(SP + '/p14/run7/breakages.py', 'w').write(s)
print("written")
