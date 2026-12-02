"""How many of the twelfth commit's 20,000 codes made at random (made-codes.json, dumped from the test as it runs) each
of the 27 mistakes the narrow check of the eleventh commit planted would pass, so how wide a margin each is caught by.
The regular expressions are the review's (r11-plants*.json), read by Python's re (the same syntax for these); the
plants written as code are written again here. python3 -I margin.py (in run12)"""
import json, re
codes = [c for c, _ in json.load(open('made-codes.json'))]
FOUR = ["ERR_OSSL_X509_X509V3_LIB", "ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_X509V3_LIB", "ERR_OSSL_X509V3_X509_V3_ROUTINES"]
def rx(r): return re.compile(r.strip().rstrip(',').strip('/').rsplit('/', 0)[0])
def js(r):
    r = r.strip().rstrip(',')
    assert r.startswith('/') and r.endswith('/'), r
    return re.compile(r[1:-1])
CAP = js("/^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/")
SQL = js("/^[0-9A-Z]{5}$/")
SITE = js("/^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/")
def now(v): return len(v) <= 64 and (v in FOUR or any(f.match(v) for f in (CAP, SQL, SITE)))
assert not any(now(c) for c in codes), "the check passes a code made"
B1 = [re.compile('^' + c.replace('_', '(?:_[0-9]{1,6})?_') + '(?:_[0-9]{1,6})?$') for c in FOUR]
code_plants = {
    "B1": lambda v: any(r.match(v) for r in B1),
    "B2": lambda v: '_'.join(w for w in v.split('_') if not re.fullmatch('[0-9]', w)) in FOUR,
    "B3": lambda v: any(len(c.split('_')) == len(v.split('_')) and all(x.endswith(w) for x, w in zip(v.split('_'), c.split('_'))) for c in FOUR),
    "B4": lambda v: re.sub(r'(?:_[0-9]{3,4})+$', '', v) in FOUR,
    "B5": lambda v: '_'.join(w for w in v.split('_') if not re.fullmatch('[0-9]{1,6}', w)) in FOUR and len([w for w in v.split('_') if re.fullmatch('[0-9]+', w)]) <= 2,
    "E1": lambda v: v == "ERR_OSSL_X509V3_15555550100_LIB",
    "E2": lambda v: v.startswith("ERR_OSSL_X509"),
    "E3": lambda v: v == "ERR_OSSL_X509V3_X509V3_LIB_15555550100",
}
rows = []
for f in ('r11-plants.json', 'r11-plants2.json'):
    for name, kind, old, new, _ in json.load(open(f)):
        key = name.split(' ')[0]
        if key in code_plants: test = code_plants[key]
        elif kind == 'beside': r = js(new); test = lambda v, r=r: bool(r.match(v))
        else: r = js(new); test = lambda v, r=r: bool(r.match(v))
        n = sum(1 for c in codes if len(c) <= 64 and test(c))
        rows.append((key, n, name))
for key, n, name in rows: print(f"{key}: {n} of {len(codes)} codes made would pass ({name})")
print("least:", min((n, k) for k, n, _ in rows if k not in ('E1', 'E3', 'F1')))
