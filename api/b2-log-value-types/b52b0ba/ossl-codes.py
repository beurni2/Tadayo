"""The codes Node 26 gives OpenSSL 3.5's errors (src/crypto/crypto_util.cc: "ERR_" + prefix + lib + reason, the reason
upper-cased with spaces as "_"), from OpenSSL's reason list (crypto/err/openssl.txt), kept where safeError would keep
them (/^[A-Za-z0-9_]{1,64}$/). python3 -I ossl-codes.py <openssl.txt> > ossl-codes.txt"""
import re, sys
MAP = set("SYS BN RSA DH EVP BUF OBJ PEM DSA X509 ASN1 CONF CRYPTO EC SSL BIO PKCS7 X509V3 RAND ENGINE OCSP UI COMP ECDSA "
          "ECDH CMS HMAC USER PKCS12 DSO OSSL_STORE FIPS TS CT ASYNC KDF SM2".split())
KEEP = re.compile(r'^[A-Za-z0-9_]{1,64}$')
codes = set()
for line in open(sys.argv[1]):
    m = re.match(r'^([A-Z0-9_]+?)_R_[A-Z0-9_]+:\d+:(.*)$', line.rstrip('\n'))
    if not m:
        continue
    lib, reason = m.group(1), m.group(2)
    reason = ''.join('_' if c == ' ' else c.upper() for c in reason)
    name = lib + '_' if lib in MAP else ''
    prefix = '' if name == 'SSL_' else 'OSSL_'
    code = f'ERR_{prefix}{name}{reason}'
    if KEEP.match(code):
        codes.add(code)
print('\n'.join(sorted(codes)))
