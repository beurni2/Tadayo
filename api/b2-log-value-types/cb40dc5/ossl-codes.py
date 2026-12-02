"""The codes Node 26.13.0 gives OpenSSL 3.5.9's errors and its certificate checks, kept where safeError would keep them
(/^[A-Za-z0-9_]{1,64}$/). python3 -I ossl-codes.py <openssl.txt> <err.c> <crypto_util.cc> <ncrypto.cc> > ossl-codes.txt
- Node's src/crypto/crypto_util.cc names an OpenSSL error "ERR_" + prefix + lib + reason: the reason upper-cased with
  spaces as "_"; lib the raising library's name and "_" where its map (the V(...) lines) holds it, else ""; prefix
  "OSSL_", or "" for SSL. A system error has no reason string, so no code.
- The reasons: each library's own (crypto/err/openssl.txt, LIB_R_NAME:number:text, a long text on the next line), and the general ones any library
  may raise (crypto/err/err.c ERR_str_reasons, ERR_R_NAME), which ERR_reason_error_string falls back to; these are
  crossed here with every library of Node's map and with a library outside it.
- deps/ncrypto/ncrypto.cc X509Pointer::ErrorCode: a certificate check's code (CERT_HAS_EXPIRED), or UNSPECIFIED."""
import re, sys
txt, errc, util, ncr = sys.argv[1:5]
MAP = re.findall(r'^\s*V\(([A-Z0-9_]+)\)', open(util).read(), re.M)
assert len(MAP) == 37 and 'X509V3' in MAP, MAP
KEEP = re.compile(r'^[A-Za-z0-9_]{1,64}$')
up = lambda r: ''.join('_' if c == ' ' else c.upper() for c in r)


def name(lib, reason):
    l = lib + '_' if lib in MAP else ''
    return f"ERR_{'' if l == 'SSL_' else 'OSSL_'}{l}{up(reason)}"


# A reason whose text is long is written over two lines: "LIB_R_NAME:number:\" and then the text after a tab (72 of
# them in OpenSSL 3.5.9's file); the seventh commit's list read such a reason as "\" and lost it.
lines = open(txt).read().replace('\\\n\t', '').replace('\\\n', '').split('\n')
codes, own, general = set(), 0, []
for line in lines:
    m = re.match(r'^([A-Z0-9_]+?)_R_[A-Z0-9_]+:\d+:(.*)$', line)
    if m:
        own += 1
        assert '\\' not in m.group(2) and m.group(2), line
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
body = open(ncr).read()
body = body[body.index('const char* X509Pointer::ErrorCode('):]
body = body[:body.index('return "UNSPECIFIED";')]
certs = re.findall(r'^\s*CASE\(([A-Z0-9_]+)\)', body, re.M)
assert len(certs) == 28, len(certs)
codes.update(certs + ['UNSPECIFIED'])
kept = sorted(c for c in codes if KEEP.match(c))
print('\n'.join(kept))
print(f"{own} reasons of libraries' own, {len(general)} general reasons crossed with {len(MAP) + 1} libraries, "
      f"{len(certs) + 1} certificate checks' codes; {len(kept)} codes kept of {len(codes)}", file=sys.stderr)
