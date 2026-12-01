"""Make run6/breakages.py from run5/breakages.py: the fifth commit's survivors as BEFORE, the capitals' form's new
anchor in every AFTER plant, and the plants of the narrow check of the fifth commit added to AFTER."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run5/breakages.py').read()
OLDLOOK = '(?!.*[0-9]{3})'
NEWLOOK = '(?!(?:[^0-9]*[0-9]){7})'


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the fourth commit found (its finding 2 and nit 4), planted in the fourth
          commit's scanner.ts and run against the fourth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the fifth commit's scanner.ts and run against its scanner.test.ts and
          log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the fifth commit found (its finding 3), planted in the fifth commit's
          scanner.ts and run against the fifth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the sixth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')

i = s.index("# The fourth commit's own anchors.")
j = s.index('LEVEL = ', i)
s = s[:i] + r'''# The fifth commit's own anchors.
OLD_CAPITALS = "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"
OLD_SITE = "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"
BEFORE = [
    ("capitals-first-letter-either-case", S, OLD_CAPITALS, "  /^(?!.*[0-9]{3})[A-Za-z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-later-words-either-case", S, OLD_CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Za-z0-9]+)*$/,\n"),
    ("site-later-words-either-case", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-zA-Z]+)*_[0-9]{1,3}$/,\n"),
]
''' + s[j:]

# Every capitals' plant takes the new form's digit cap in place of the fifth commit's rule.
a = s.index('AFTER = [')
s = s[:a] + s[a:].replace(OLDLOOK, NEWLOOK)
s = s.replace('\nCAPITALS = "  /^' + NEWLOOK, '\nCAPITALS = "  /^' + NEWLOOK)  # (the anchor above AFTER, below)
rep('\nSITE = ', '\nACCEPT = \'throw new InputFault("accept_invitation_1", "clubs: the caller is an account id");\'\nSITE = ')
rep('\nCAPITALS = "  /^' + OLDLOOK + '[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\\n"',
    '\nCAPITALS = "  /^' + NEWLOOK + '[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\\n"')

b = s.index('    ("code-65", S, LENGTH')
s = s[:b] + r'''    # the narrow check of the fifth commit: its finding 3 on the new form, the digit cap moved either way or back to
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
''' + s[b:]
open(SP + '/p14/run6/breakages.py', 'w').write(s)
print("written")
