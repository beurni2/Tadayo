"""Make run12/breakages.py from run11/breakages.py: the narrow check of the eleventh commit's 27 planted mistakes (its
r11-plants.json and r11-plants2.json, as the review wrote them: loosenings drawn just below the eleventh commit's eight
shapes of a person's digits, counts scoped to other codes, the set read loosely, an entry changed or added, the set
bypassed, SQLSTATE's and the site form widened) as BEFORE, planted in the eleventh commit, and the same 27 added to
AFTER, planted in the twelfth."""
import json
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
R = SP + '/p14/run12/'
s = open(SP + '/p14/run11/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the tenth commit found (its finding 1, and its aside), planted in the
          tenth commit's scanner.ts and run against the tenth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the eleventh commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the 27 mistakes the narrow check of the eleventh commit planted (its findings 1 and 3, and its controls),
          planted in the eleventh commit's scanner.ts and run against the eleventh commit's two test files (most
          SURVIVED there; the log names each).
  after:  every mistake, planted in the twelfth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')
HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"
OLD = {"HAS": "HAS", "CAP": "CAPITALS", "SQL": "SQL5", "SITE": "SITE"}
lines = []
for f in ("r11-plants.json", "r11-plants2.json"):
    for name, kind, old, new, _leaks in json.load(open(R + f)):
        if kind == "beside":
            new = HAS.replace("|| ERROR_CODE_FORMS", f"|| {new}.test(value) || ERROR_CODE_FORMS")
        slug = "r11-" + name.split(" ")[0]
        lines.append(f'    ({slug!r}, S, {OLD[old] if old in OLD else repr(old)}, {new!r}),  # {name}\n')
assert len(lines) == 27
rep('BEFORE = SPLIT\n', '')
rep('AFTER = [\n', '# The narrow check of the eleventh commit\'s 27, as its review planted them (findings 1 and 3, and its controls).\nR11 = [\n' + ''.join(lines) + ']\nBEFORE = R11\nAFTER = [\n')
rep('''    *SPLIT,
    ("code-65", S, LENGTH''', '''    *SPLIT,
    # the narrow check of the eleventh commit (findings 1 and 3, and its controls): the same 27 but r11-F1, each caught
    # by the codes made at random from real codes and held to their forms' digits, by the site codes ending in several
    # numbers, or by the edges test's pin; r11-F1 (SQLSTATE's form after a word in capitals) is left out, as it takes
    # nothing the capitals' form doesn't already pass (a word, then five characters of digits or capitals: five
    # digits at most), so no test can fail it
    *[entry for entry in R11 if entry[0] != "r11-F1"],
    ("code-65", S, LENGTH''')
open(R + 'breakages.py', 'w').write(s)
print("written")
