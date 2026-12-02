"""Make run13/breakages.py from run12/breakages.py: the narrow check of the twelfth commit's 39 planted mistakes (its
r12-plants1.json to r12-plants5.json, as the review wrote them: counts scoped to a family of codes none of the seeds is
from, forms taking exactly a phone number's or a location's groups after one of the four, the four in small letters
with numbers after them, site forms taking several or exact numbers, SQLSTATE's form taking six, the set read loosely,
and its controls) as BEFORE, planted in the twelfth commit, and the same 39 added to AFTER, planted in the
thirteenth."""
import json
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
R = SP + '/p14/run13/'
s = open(SP + '/p14/run12/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the 27 mistakes the narrow check of the eleventh commit planted (its findings 1 and 3, and its controls),
          planted in the eleventh commit's scanner.ts and run against the eleventh commit's two test files (most
          SURVIVED there; the log names each).
  after:  every mistake, planted in the twelfth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the 39 mistakes the narrow check of the twelfth commit planted (its findings 1 to 3, and its controls),
          planted in the twelfth commit's scanner.ts and run against the twelfth commit's two test files (some
          SURVIVED there; the log names each).
  after:  every mistake, planted in the thirteenth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''')
HAS = "(LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS"
lines = []
for i in range(1, 6):
    for name, old, new in json.load(open(R + f'r12-plants{i}.json')):
        if old == "HAS":
            old = HAS
        if new.startswith("BESIDE:"):
            new = HAS.replace("|| ERROR_CODE_FORMS", f"|| {new[len('BESIDE:'):]}.test(value) || ERROR_CODE_FORMS")
        lines.append(f'    ({"r12-" + name!r}, S, {"HAS" if old == HAS else repr(old)}, {new!r}),\n')
assert len(lines) == 39, len(lines)
rep('BEFORE = R11\n', '# The narrow check of the twelfth commit\'s 39, as its review planted them (findings 1 to 3, and its controls).\nR12 = [\n' + ''.join(lines) + ']\nBEFORE = R12\n')
rep('''    *[entry for entry in R11 if entry[0] != "r11-F1"],
''', '''    *[entry for entry in R11 if entry[0] != "r11-F1"],
    # the narrow check of the twelfth commit (findings 1 to 3, and its controls): all 39, each caught by the pin of the
    # forms, isErrorCode and the err kind as scanner.ts writes them, and most also by a code the tests make
    *R12,
''')
open(R + 'breakages.py', 'w').write(s)
print("written")
