"""Every capitals' code found against the seventh commit's forms, the sixth's and the fifth's, with the most digits any
holds. python3 -I codes-check.py (in the folder of capcodes.txt and ossl-codes.txt)
capcodes.txt: Node's, Fastify's, avvio's, find-my-way's, light-my-request's, undici's, jose's, postgres.js's and the
contract's codes, as the fifth commit gathered them (four of them prefixes the sources finish at run time: undici's
UND_ERR_SOCKS5_REPLY_ and a byte, 0 to 255, is spelled out here). ossl-codes.txt: ossl-codes.py's."""
import re
from collections import Counter
raw = set(l.strip() for f in ("capcodes.txt", "ossl-codes.txt") for l in open(f) if l.strip())
raw |= {f"UND_ERR_SOCKS5_REPLY_{n}" for n in range(256)}
shape = re.compile(r'^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
caps = sorted(c for c in raw if shape.match(c))
LIBS = "X509|X509V3"
seventh = [re.compile(r'^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$'),
           re.compile(r'^ERR_OSSL_(?:' + LIBS + r')_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$')]
sixth = re.compile(r'^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
fifth = re.compile(r'^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
print(len(raw), "codes;", len(caps), "of a capitals' code's shape; the rest:", sorted(c for c in raw if not shape.match(c)))
m = re.findall(r'^\s*V\(([A-Z0-9_]+)\)', open("dl/crypto_util.v26.13.0.cc").read(), re.M)
digits = lambda c: sum(ch.isdigit() for ch in c)
print("digits in all:", sorted(Counter(map(digits, caps)).items()))
print("seven digits or more:", [c for c in caps if digits(c) >= 7])
print("refused by the seventh commit's forms:", [c for c in caps if not any(f.match(c) for f in seventh)])
print("passing by the OpenSSL form only:", [c for c in caps if seventh[1].match(c) and not seventh[0].match(c)])
lib = lambda c: next((l for l in sorted(m, key=len, reverse=True) if c.startswith(f"ERR_OSSL_{l}_")), None)
print("most digits with the library's name set aside:", max(digits(c[len(f"ERR_OSSL_{lib(c)}_"):]) if lib(c) else digits(c) for c in caps))
print("most digits in a code from a library whose name holds digits, by library:", {l: max(digits(c) for c in caps if lib(c) == l) for l in sorted(set(filter(None, map(lib, caps)))) if re.search(r'[0-9]', l)})
print("refused by the sixth commit's form:", [c for c in caps if not sixth.match(c)])
print("refused by the fifth commit's form:", len([c for c in caps if not fifth.match(c)]), "codes")
# Node's map: which of its library names hold a digit
m = re.findall(r'^\s*V\(([A-Z0-9_]+)\)', open("dl/crypto_util.v26.13.0.cc").read(), re.M)
print("Node's library names holding a digit:", sorted(l for l in m if re.search(r'[0-9]', l)), "; the form's:", sorted(LIBS.split("|")))
