"""Make run14/breakages.py from run13/breakages.py: the narrow check of the thirteenth commit's 15 planted mistakes
(its p1.json to p5.json, kept here as r13-plants1.json to r13-plants5.json, as the review wrote them: a form pushed
onto ERROR_CODE_FORMS through a cast, a second err entry or a set() on LOG_KINDS, an own `has` on LONG_OPENSSL_CODES or
ERROR_CLASSES, a case skipped in logProblems' loop, the forms left in a comment beside a live copy, and its controls:
a broad form pushed, a Set subclass, a form inside the array) as BEFORE, planted in the thirteenth commit, and the
same 15 added to AFTER, planted in the fourteenth. Some take two edits, so an entry may carry a list of edits."""
import json
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
R = SP + '/p14/run14/'
s = open(SP + '/p14/run13/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the 39 mistakes the narrow check of the twelfth commit planted (its findings 1 to 3, and its controls),
          planted in the twelfth commit's scanner.ts and run against the twelfth commit's two test files (some
          SURVIVED there; the log names each).
  after:  every mistake, planted in the thirteenth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the 15 mistakes the narrow check of the thirteenth commit planted (its finding 1, and its controls),
          planted in the thirteenth commit's scanner.ts and run against the thirteenth commit's two test files (most
          SURVIVED there; the log names each).
  after:  every mistake, planted in the fourteenth commit's scanner.ts (or a site of the domain's) and run against its
          scanner.test.ts and log-lines.test.ts (expected: CAUGHT).
An entry is (name, file, old, new), or (name, file, [(old, new), ...], None) for edits made one after another."""''')
lines = []
for i in range(1, 6):
    for plant in json.load(open(R + f'r13-plants{i}.json')):
        assert all(e['file'] == 'tests/src/privacy/scanner.ts' for e in plant['edits'])
        edits = [(e['old'], e['new']) for e in plant['edits']]
        lines.append(f'    ({"r13-" + plant["name"]!r}, S, {edits!r}, None),\n')
assert len(lines) == 15, len(lines)
rep('BEFORE = R12\n', '# The narrow check of the thirteenth commit\'s 15, as its review planted them (finding 1, and its controls).\nR13 = [\n' + ''.join(lines) + ']\nBEFORE = R13\n')
rep('''    *R12,
''', '''    *R12,
    # the narrow check of the thirteenth commit (finding 1, and its controls): all 15, each caught by the pin of
    # scanner.ts whole, and its controls also by the tests that caught them before
    *R13,
''')
rep('''    n = orig.count(old)
    if n != 1:
        print(f"{name}: anchor found {n} times"); sys.exit(2)
    if old == new:
        print(f"{name}: changes nothing"); sys.exit(2)
    if "--check" in sys.argv:
        continue
    f.write_text(orig.replace(old, new))''', '''    text = orig
    for one_old, one_new in (old if new is None else [(old, new)]):
        n = text.count(one_old)
        if n != 1:
            print(f"{name}: anchor found {n} times"); sys.exit(2)
        if one_old == one_new:
            print(f"{name}: changes nothing"); sys.exit(2)
        text = text.replace(one_old, one_new)
    if "--check" in sys.argv:
        continue
    f.write_text(text)''')
open(R + 'breakages.py', 'w').write(s)
print("written")
