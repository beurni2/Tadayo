# Usage: plant.py FILE NAME ; plants are defined here with BS standing for a backslash, so no escape is converted.
import sys
BS = chr(92)
def u(h): return BS + "u" + h
OLD_SPACES = "const SPACES = /[" + BS + "s" + u("200b") + "-" + u("200d") + u("2060") + "]+/g;"
NO_BOM = "const SPACES = /[" + BS+"t"+BS+"n"+BS+"v"+BS+"f"+BS+"r " + u("00a0") + u("1680") + u("2000") + "-" + u("200a") + u("2028") + u("2029") + u("202f") + u("205f") + u("3000") + u("200b") + "-" + u("200d") + u("2060") + "]+/g;"
NO_NBSP = "const SPACES = /[" + BS+"t"+BS+"n"+BS+"v"+BS+"f"+BS+"r " + u("1680") + u("2000") + "-" + u("200a") + u("2028") + u("2029") + u("202f") + u("205f") + u("3000") + u("feff") + u("200b") + "-" + u("200d") + u("2060") + "]+/g;"
PLANTS = {
  "P1": (OLD_SPACES, NO_BOM),
  "P7": (OLD_SPACES, OLD_SPACES.replace("/g;", "/;")),
  "P11": (OLD_SPACES, NO_NBSP),
}
path, name = sys.argv[1:3]
old, new = PLANTS[name]
s = open(path, encoding="utf-8").read()
assert s.count(old) == 1, (name, s.count(old))
open(path, "w", encoding="utf-8").write(s.replace(old, new))
print("planted", name, "->", new.encode("unicode_escape").decode()[:200])
