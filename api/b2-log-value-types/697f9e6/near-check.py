"""The codes the eleventh commit's refused-values test makes around the four codes of LONG_OPENSSL_CODES, made here
as scanner.test.ts makes them, checked against every real code (capcodes.txt, ossl-codes.txt, undici's SOCKS replies):
none may be one, or the test would demand a real code refused. Prints the count of distinct codes made (before the
test leaves out those it lists by hand) and any real one. python3 -I near-check.py (in the folder of the lists)"""
import re
LONG = ["ERR_OSSL_X509_X509V3_LIB", "ERR_OSSL_X509V3_X509_LIB", "ERR_OSSL_X509V3_X509V3_LIB",
        "ERR_OSSL_X509V3_X509_V3_ROUTINES"]
PERSONS = ["15555550100", "15_55_55_50_10_0", "155555_50100", "15555_50100", "5550100", "TEL_5550100",
           "N37_7_W122_4", "N37_7749_W122_4194"]
made = []
for code in LONG:
    words = code.split("_")
    last = words[-1]
    for d in PERSONS:
        made += ["_".join(d if i == at else w for i, w in enumerate(words)) for at in range(len(words))]
        made += [code[:m.start()] + d + code[m.end():] for m in re.finditer(r"[0-9]+", code)]
        made += ["_".join(words[:at] + [d] + words[at:]) for at in range(len(words) + 1)]
        made += ["_".join(w + d if i == at else w for i, w in enumerate(words)) for at in range(len(words))]
        made += ["_".join(["ERR", "OSSL", d, last])]
    made.append(code.lower())
distinct = list(dict.fromkeys(made))
real = set(l.strip() for f in ("capcodes.txt", "ossl-codes.txt") for l in open(f) if l.strip())
real |= {f"UND_ERR_SOCKS5_REPLY_{n}" for n in range(256)}
print(len(made), "made,", len(distinct), "distinct")
print("real codes among them:", sorted(set(distinct) & real))
print("each holds seven digits or more or is a code in small letters:",
      all(sum(c.isdigit() for c in v) >= 7 or v == v.lower() for v in distinct))
