"""Every capitals' code found against the eighth commit's forms, the seventh's, the sixth's and the fifth's, with the
most digits any holds. python3 -I codes-check.py (in the folder of capcodes.txt and ossl-codes.txt)
capcodes.txt: Node's, Fastify's, avvio's, find-my-way's, light-my-request's, undici's, jose's, postgres.js's and the
contract's codes, as the fifth commit gathered them (four of them prefixes the sources finish at run time: undici's
UND_ERR_SOCKS5_REPLY_ and a byte, 0 to 255, is spelled out here). ossl-codes.txt: ossl-codes.py's, reading each
OpenSSL reason written over two lines whole."""
import re
from collections import Counter
raw = set(l.strip() for f in ("capcodes.txt", "ossl-codes.txt") for l in open(f) if l.strip())
raw |= {f"UND_ERR_SOCKS5_REPLY_{n}" for n in range(256)}
shape = re.compile(r'^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
caps = sorted(c for c in raw if shape.match(c))
capitals = re.compile(r'^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
eighth = [capitals, re.compile(r'^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB$')]
seventh = [capitals, re.compile(r'^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$')]
sixth = [capitals]
fifth = [re.compile(r'^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')]
refused = lambda forms: [c for c in caps if not any(f.match(c) for f in forms)]
digits = lambda c: sum(ch.isdigit() for ch in c)
print(len(raw), "codes;", len(caps), "of a capitals' code's shape; the rest:", sorted(c for c in raw if not shape.match(c)))
print("digits in all:", sorted(Counter(map(digits, caps)).items()))
print("seven digits or more:", [c for c in caps if digits(c) >= 7])
print("six digits outside ERR_OSSL_X509_ and ERR_OSSL_X509V3_:", [c for c in caps if digits(c) == 6 and not re.match(r'ERR_OSSL_X509(?:V3)?_', c)])
print("refused by the eighth commit's forms:", refused(eighth))
print("passing by the eighth commit's X509 form only:", [c for c in caps if eighth[1].match(c) and not capitals.match(c)])
print("refused by the seventh commit's forms:", refused(seventh))
print("refused by the sixth commit's form:", refused(sixth))
print("refused by the fifth commit's form:", len(refused(fifth)), "codes")
