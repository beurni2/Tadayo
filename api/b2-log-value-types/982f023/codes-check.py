"""Every capitals' code found against the twenty-seventh commit's forms (the ninth's: scanner.ts unchanged since), the eighth's, the seventh's, the sixth's and the
fifth's, with the most digits any holds. python3 -I codes-check.py (in the folder of capcodes.txt and ossl-codes.txt)
capcodes.txt: Node's, Fastify's, avvio's, find-my-way's, light-my-request's, undici's, jose's, postgres.js's and the
contract's codes, as the fifth commit gathered them (four of them prefixes the sources finish at run time: undici's
UND_ERR_SOCKS5_REPLY_ and a byte, 0 to 255, is spelled out here). ossl-codes.txt: ossl-codes.py's (Node 26.13.1's sources, the same list as 26.13.0's), with both places
Node names an OpenSSL error (crypto_util.cc Decorate, crypto_tls.cc TLSWrap) and the libraries' names as reason 0."""
import re
from collections import Counter
raw = set(l.strip() for f in ("capcodes.txt", "ossl-codes.txt") for l in open(f) if l.strip())
raw |= {f"UND_ERR_SOCKS5_REPLY_{n}" for n in range(256)}
shape = re.compile(r'^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
caps = sorted(c for c in raw if shape.match(c))
capitals = re.compile(r'^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')
LONG = {"ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509_X509V3_LIB", "ERR_OSSL_X509V3_X509V3_LIB",
        "ERR_OSSL_X509V3_X509_V3_ROUTINES"}
ninth = [capitals, re.compile('^(?:' + '|'.join(sorted(LONG)) + ')$')]
eighth = [capitals, re.compile(r'^ERR_OSSL_X509(?:V3)?_X509(?:V3)?_LIB$')]
seventh = [capitals, re.compile(r'^ERR_OSSL_X509(?:V3)?_(?!(?:[^0-9]*[0-9]){7})[A-Z0-9]+(?:_[A-Z0-9]+)*$')]
sixth = [capitals]
fifth = [re.compile(r'^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$')]
refused = lambda forms: [c for c in caps if not any(f.match(c) for f in forms)]
digits = lambda c: sum(ch.isdigit() for ch in c)
print(len(raw), "codes;", len(caps), "of a capitals' code's shape; the rest:", sorted(c for c in raw if not shape.match(c)))
print("digits in all:", sorted(Counter(map(digits, caps)).items()))
print("seven digits or more:", [c for c in caps if digits(c) >= 7])
print("six digits:", [c for c in caps if digits(c) == 6])
print("the four codes of LONG_OPENSSL_CODES written out whole, each a real code:", sorted(LONG & set(caps)) == sorted(LONG))
print("refused by the twenty-seventh commit's forms (the ninth's):", refused(ninth))
print("refused by the eighth commit's forms:", refused(eighth))
print("refused by the seventh commit's forms:", refused(seventh))
print("refused by the sixth commit's form:", refused(sixth))
print("refused by the fifth commit's form:", len(refused(fifth)), "codes")
