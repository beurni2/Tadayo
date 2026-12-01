"""Every capitals' code found (capcodes.txt: Node's, Fastify's, avvio's, find-my-way's, light-my-request's, undici's,
jose's, postgres.js's and the contract's; ossl-codes.txt: Node's OpenSSL codes) against the sixth commit's capitals'
form and the fifth commit's, with the most digits any holds and the longest run. python3 -I codes-check.py"""
import re
from collections import Counter
codes = sorted(set(l.strip() for f in ("capcodes.txt", "ossl-codes.txt") for l in open(f) if l.strip()))
shape = re.compile(r'^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
sixth = re.compile(r'^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
fifth = re.compile(r'^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
caps = [c for c in codes if shape.match(c)]
print(len(codes), "codes;", len(caps), "of a capitals' code's shape; the rest:", [c for c in codes if not shape.match(c)])
digits = lambda c: sum(ch.isdigit() for ch in c)
run = lambda c: max([len(r) for r in re.findall(r'[0-9]+', c)] or [0])
print("digits in all:", sorted(Counter(map(digits, caps)).items()))
print("longest run:", sorted(Counter(map(run, caps)).items()))
print("most digits:", [c for c in caps if digits(c) == max(map(digits, caps))])
print("refused by the sixth commit's form:", [c for c in caps if not sixth.match(c)])
print("refused by the fifth commit's form:", len([c for c in caps if not fifth.match(c)]), "codes, among them",
      [c for c in caps if not fifth.match(c)][:4])
