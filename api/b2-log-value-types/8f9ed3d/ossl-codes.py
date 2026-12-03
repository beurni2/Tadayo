"""The codes Node 26.13.1 (the API's Node: .nvmrc, and the image the root Dockerfile builds) gives OpenSSL 3.5.9's errors (its
deps/openssl/openssl/VERSION.dat) and its certificate checks, kept where safeError would keep them
(/^[A-Za-z0-9_]{1,64}$/). 26.13.1's crypto_util.cc is 26.13.0's byte for byte; its crypto_tls.cc and ncrypto.cc
differ from 26.13.0's, but keep the ERR_SSL_ line and X509Pointer::ErrorCode's names, and the list made from either
tag's sources is the same. python3 -I ossl-codes.py <openssl.txt> <err.c> <crypto_util.cc> <crypto_tls.cc> <ncrypto.cc>
> ossl-codes.txt
Node names an OpenSSL error in two places, both from the reason string ERR_reason_error_string gives, upper-cased with
spaces as "_":
- src/crypto/crypto_util.cc error::Decorate (every crypto call that throws): "ERR_" + prefix + lib + reason; lib the
  raising library's name and "_" where Node's map (the V(...) lines) holds it, else ""; prefix "OSSL_", or "" for SSL.
- src/crypto/crypto_tls.cc TLSWrap's read error (a TLS socket whose read fails): "ERR_SSL_" + reason, whatever
  library raised the error at the head of OpenSSL's queue.
The reason strings (crypto/err/err.c ERR_reason_error_string: the raising library's own string for the reason, else
the general one, else none): each library's own reasons (crypto/err/openssl.txt, LIB_R_NAME:number:text, a long text
on the next line); the general reasons any library may raise (err.c ERR_str_reasons); and, for reason 0, the raising
library's own name (err.c ERR_str_libraries, "X509 V3 routines"), since its library string is filed under reason 0.
Each is crossed here with every library of Node's map and with one outside it (Decorate), and taken once after
ERR_SSL_ (TLSWrap). A system error has no reason string, so no code. Not modelled: strings a provider outside OpenSSL's
own loads at run time, and reason numbers OpenSSL raises with no string (no code).
deps/ncrypto/ncrypto.cc X509Pointer::ErrorCode: a certificate check's code (CERT_HAS_EXPIRED), or UNSPECIFIED."""
import re, sys
txt, errc, util, tls, ncr = sys.argv[1:6]
MAP = re.findall(r'^\s*V\(([A-Z0-9_]+)\)', open(util).read(), re.M)
assert len(MAP) == 37 and 'X509V3' in MAP, MAP
assert 'code_string(), ("ERR_SSL_" + code).c_str()' in open(tls).read()
KEEP = re.compile(r'^[A-Za-z0-9_]{1,64}$')
up = lambda r: ''.join('_' if c == ' ' else c.upper() for c in r)


def name(lib, reason):
    l = lib + '_' if lib in MAP else ''
    return f"ERR_{'' if l == 'SSL_' else 'OSSL_'}{l}{up(reason)}"


# A reason whose text is long is written over two lines: "LIB_R_NAME:number:\" and then the text after a tab.
lines = open(txt).read().replace('\\\n\t', '').replace('\\\n', '').split('\n')
codes, own = set(), []
for line in lines:
    m = re.match(r'^([A-Z0-9_]+?)_R_[A-Z0-9_]+:\d+:(.*)$', line)
    if m:
        assert '\\' not in m.group(2) and m.group(2), line
        own.append((m.group(1), m.group(2)))
        codes.add(name(m.group(1), m.group(2)))
src = open(errc).read()
table = src[src.index('ERR_str_reasons[] = {'):]
table = table[:table.index('};')]
general = re.findall(r'\{\s*ERR_R_[A-Z0-9_]+,\s*((?:"[^"]*"\s*)+)\}', table)
general = [''.join(re.findall(r'"([^"]*)"', g)) for g in general]
assert len(general) == 39, len(general)
for reason in general:
    for lib in MAP + ['OUTSIDE_THE_MAP']:
        codes.add(name(lib, reason))
libs = src[src.index('ERR_str_libraries[] = {'):]
libs = libs[:libs.index('};')]
libs = re.findall(r'\{\s*ERR_PACK\(ERR_LIB_([A-Z0-9_]+),\s*0,\s*0\),\s*"([^"]*)"\s*\}', libs)
assert len(libs) == 43, len(libs)
for lib, text in libs:
    codes.add(name(lib, text))
reasons = sorted({r for _, r in own} | set(general) | {t for _, t in libs})
for reason in reasons:
    codes.add('ERR_SSL_' + up(reason))
body = open(ncr).read()
body = body[body.index('const char* X509Pointer::ErrorCode('):]
body = body[:body.index('return "UNSPECIFIED";')]
certs = re.findall(r'^\s*CASE\(([A-Z0-9_]+)\)', body, re.M)
assert len(certs) == 28, len(certs)
codes.update(certs + ['UNSPECIFIED'])
kept = sorted(c for c in codes if KEEP.match(c))
print('\n'.join(kept))
print(f"{len(own)} reasons of libraries' own, {len(general)} general reasons crossed with {len(MAP) + 1} libraries, "
      f"{len(libs)} libraries' names as reason 0; {len(reasons)} reason strings after ERR_SSL_; "
      f"{len(certs) + 1} certificate checks' codes; {len(kept)} codes kept of {len(codes)}", file=sys.stderr)
