"""The twenty-seventh commit's codes made at random (made-codes.json) and around the four (near-codes.json), dumped from
the tests as they run, checked against every real code (capcodes.txt, ossl-codes.txt, the site codes, undici's SOCKS replies): none may be one, or the test would
demand a real code refused. Also checks the rule the test holds them to against the real codes: no real code holds
seven digits or more but the four of LONG_OPENSSL_CODES, and none in small letters holds four or more.
python3 -I near-check.py (in the folder of the lists)"""
import json, re
made = [c for c, _ in json.load(open("made-codes.json"))]
near = [c for c, _ in json.load(open("near-codes.json"))["near"]]
real = set()
for f in ("capcodes.txt", "ossl-codes.txt", "sitecodes-src.txt"):
    real |= {l.strip() for l in open(f) if l.strip()}
real |= {f"UND_ERR_SOCKS5_REPLY_{n}" for n in range(256)}
FOUR = {"ERR_OSSL_X509_X509V3_LIB", "ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_X509V3_LIB", "ERR_OSSL_X509V3_X509_V3_ROUTINES"}
digits = lambda v: len(re.sub(r"[^0-9]", "", v))
past = lambda v: digits(v) >= (4 if re.search(r"[a-z]", v) else 7)
print(len(made), "made,", len(set(made)), "distinct")
print("real codes among them:", sorted(set(made) & real))
print("each past its form's digits and none of the four:", all(past(c) and c not in FOUR for c in made))
print(len(near), "made around the four by the refused-values test,", len(set(near)), "distinct")
print("real codes among them:", sorted(set(near) & real))
print("each past its form's digits and none of the four:", all(past(c) and c not in FOUR for c in near))
print("real codes past their form's digits, but the four:", sorted(c for c in real if past(c) and c not in FOUR))
print("the four among the real codes:", sorted(FOUR & real) == sorted(FOUR))
