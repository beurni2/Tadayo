import re,sys
s=open('/home/user/Tadayo/tests/src/privacy/scanner.test.ts').read()
i=s.index('it("refuses a value of a kind the API doesn\'t write under its key')
j=s.index('    // The key each refusal for a kind names', i)
block=s[i:j]
# count top-level entries: lines starting with 6 spaces and [ " or [\n
n=len(re.findall(r'^      \[\s*\n?\s*"', block, re.M))
print("entries", n)
k=s.index('it("refuses a line that writes a key twice')
blk=s[k:s.index('it("reads a key below', k)]
print("notWith in repeated-key", blk.count('notWith('))
