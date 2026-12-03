"""How many of the twenty-seventh commit's codes each planted mistake of the last two reviews would pass: the 20,000 made
at random (made-codes.json) and the 1,104 the refused-values test makes around the four (near-codes.json), dumped from
the tests as they run. A mistake that passes none of them is caught only by the pin of the forms as scanner.ts writes
them (or by a hand-written case, which this doesn't count). The regular expressions are the reviews' (r11-plants*.json,
r12-plants*.json), read by Python's re (the same syntax for these); the plants written as code are written again here.
python3 -I margin.py (in run23)"""
import json, re
made = [c for c, _ in json.load(open('made-codes.json'))]
near = [c for c, _ in json.load(open('near-codes.json'))['near']]
FOUR = ["ERR_OSSL_X509_X509V3_LIB", "ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_X509V3_LIB", "ERR_OSSL_X509V3_X509_V3_ROUTINES"]
def js(r):
    r = r.strip().rstrip(',')
    assert r.startswith('/') and r.endswith('/'), r
    return re.compile(r[1:-1])
CAP = js("/^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/")
SQL = js("/^[0-9A-Z]{5}$/")
SITE = js("/^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/")
def now(v): return len(v) <= 64 and (v in FOUR or any(f.match(v) for f in (CAP, SQL, SITE)))
assert not any(now(c) for c in made + near), "the check passes a code made"
B1 = [re.compile('^' + c.replace('_', '(?:_[0-9]{1,6})?_') + '(?:_[0-9]{1,6})?$') for c in FOUR]
def has(v): return v in FOUR
code_plants = {
    # the narrow check of the eleventh commit's, written as code
    "B1": lambda v: any(r.match(v) for r in B1),
    "B2": lambda v: '_'.join(w for w in v.split('_') if not re.fullmatch('[0-9]', w)) in FOUR,
    "B3": lambda v: any(len(c.split('_')) == len(v.split('_')) and all(x.endswith(w) for x, w in zip(v.split('_'), c.split('_'))) for c in FOUR),
    "B4": lambda v: re.sub(r'(?:_[0-9]{3,4})+$', '', v) in FOUR,
    "B5": lambda v: '_'.join(w for w in v.split('_') if not re.fullmatch('[0-9]{1,6}', w)) in FOUR and len([w for w in v.split('_') if re.fullmatch('[0-9]+', w)]) <= 2,
    "E1": lambda v: v == "ERR_OSSL_X509V3_15555550100_LIB",
    "E2": lambda v: v.startswith("ERR_OSSL_X509"),
    "E3": lambda v: v == "ERR_OSSL_X509V3_X509V3_LIB_15555550100",
    # the narrow check of the twelfth commit's, written as code
    "set-endswith": lambda v: any(v.endswith(c) for c in FOUR),
    "set-digit-runs-any": lambda v: any(re.fullmatch(re.sub('[0-9]+', '[0-9]+', c), v) for c in FOUR),
    "count-without-x509-names": lambda v: bool(CAP.match(re.sub('X509(?:V3)?', 'X', v))) or bool(SQL.match(re.sub('X509(?:V3)?', 'X', v))) or bool(SITE.match(re.sub('X509(?:V3)?', 'X', v))),
    "set-digits-stripped": lambda v: any(re.sub('[0-9]', '', c) == re.sub('[0-9]', '', v) for c in FOUR),
    "set-without-n-w-words": lambda v: re.sub(r'_[NSEW][0-9]+(?:_[0-9]+)?', '', v) in FOUR,
    "set-without-3-4-pair": lambda v: re.sub(r'_[0-9]{3}_[0-9]{4}(?=_|$)', '', v, count=1) in FOUR,
    "set-either-case-trailing-number": lambda v: re.sub(r'(?:_[0-9]+)+$', '', v.upper()) in FOUR,
}
rows = []
for f in ('r11-plants.json', 'r11-plants2.json'):
    for name, kind, old, new, _ in json.load(open(f)):
        key = name.split(' ')[0]
        test = code_plants.get(key) or (lambda v, r=js(new): bool(r.match(v)))
        rows.append(('r11-' + key, test, name))
for i in range(1, 6):
    for name, old, new in json.load(open(f'r12-plants{i}.json')):
        if name in code_plants: test = code_plants[name]
        elif new.startswith('BESIDE:'): test = lambda v, r=js(new[len('BESIDE:'):]): bool(r.match(v))
        else: test = lambda v, r=js(new): bool(r.match(v))
        rows.append(('r12-' + name, test, name))
for key, test, name in rows:
    m = sum(1 for c in made if len(c) <= 64 and test(c)); n = sum(1 for c in near if len(c) <= 64 and test(c))
    print(f"{key}: {m} of {len(made)} made at random, {n} of {len(near)} made around the four would pass ({name})")
