"""Make run5/breakages.py from run4/breakages.py: the fourth commit's survivors as BEFORE, the new forms' anchors,
and the plants of the narrow check of the fourth commit added to AFTER."""
SP = '/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad'
s = open(SP + '/p14/run4/breakages.py').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:70])
    s = s.replace(a, b)


rep('''  before: the survivors the narrow check of the third commit found (its S2 and S3), planted in the third commit's
          scanner.ts and run against the third commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the fourth commit's scanner.ts and run against its scanner.test.ts and
          log-lines.test.ts (expected: CAUGHT)."""''', '''  before: the survivors the narrow check of the fourth commit found (its finding 2 and nit 4), planted in the fourth
          commit's scanner.ts and run against the fourth commit's two test files (expected: SURVIVED).
  after:  every mistake, planted in the fifth commit's scanner.ts and run against its scanner.test.ts and
          log-lines.test.ts (expected: CAUGHT)."""''')
rep('\nCAPITALS = "  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\\n"',
    '\nCAPITALS = "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\\n"')
rep('\nSITE = "  /^(?=.{1,32}$)[a-z][a-z0-9_]*_[0-9]+$/,\\n"',
    '\nSITE = "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\\n"'
    '\nPINO = \'export const PINO_KEYS: ReadonlySet<string> = new Set(["level", "time", "msg"]);\'')

i = s.index("# The third commit's own anchors.")
j = s.index('LEVEL = ', i)
s = s[:i] + r'''# The fourth commit's own anchors.
OLD_SQLSTATE = "  /^[0-9A-Z]{5}$/,\n"
OLD_CAPITALS = "  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"
OLD_SITE = "  /^(?=.{1,32}$)[a-z][a-z0-9_]*_[0-9]+$/,\n"
OLD_PINO = 'const PINO_KEYS: ReadonlySet<string> = new Set(["level", "time", "msg"]);'
BEFORE = [
    ("sqlstate-any-case", S, OLD_SQLSTATE, "  /^[0-9A-Z]{5}$/i,\n"),
    ("site-any-case", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_]*_[0-9]+$/i,\n"),
    ("capitals-take-dot", S, OLD_CAPITALS, "  /^[A-Z][A-Z0-9.]*(?:_[A-Z0-9.]+)*$/,\n"),
    ("site-takes-dot", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_.]*_[0-9]+$/,\n"),
    ("capitals-take-space", S, OLD_CAPITALS, "  /^[A-Z][A-Z0-9 ]*(?:_[A-Z0-9 ]+)*$/,\n"),
    ("site-takes-space", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_ ]*_[0-9]+$/,\n"),
    ("site-takes-slash", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_/]*_[0-9]+$/,\n"),
    ("site-takes-colon", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_:]*_[0-9]+$/,\n"),
    ("capitals-double-or-end-underscore", S, OLD_CAPITALS, "  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]*)*$/,\n"),
    ("site-no-underscore-before-number", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_]*_?[0-9]+$/,\n"),
    ("site-number-optional", S, OLD_SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9_]*(?:_[0-9]+)?$/,\n"),
    ("pino-keys-gain-op", S, OLD_PINO, OLD_PINO.replace('"msg"]', '"msg", "op"]')),
]
''' + s[j:]

a = s.index('    ("code-takes-dash", S, CAPITALS')
b = s.index('    ("code-65", S, LENGTH')
s = s[:a] + r'''    ("code-takes-dash", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9-]*(?:_[A-Z0-9-]+)*$/,\n"),
    ("code-takes-plus", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z+][A-Z0-9+]*(?:_[A-Z0-9]+)*$/,\n"),
    ("code-takes-at", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9@]*(?:_[A-Z0-9]+)*$/,\n"),
    ("code-takes-small-letters", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)*$/,\n"),
    ("code-from-a-digit", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z0-9][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("sqlstate-4-to-6", S, SQLSTATE, "  /^[0-9A-Z]{4,6}$/,\n"),
    ("sqlstate-dropped", S, SQLSTATE, ""),
    ("site-code-33", S, SITE, "  /^(?=.{1,33}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-31", S, SITE, "  /^(?=.{1,31}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-no-number", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*$/,\n"),
    ("site-code-takes-dash", S, SITE, "  /^(?=.{1,32}$)[a-z-]+(?:_[a-z-]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-takes-at", S, SITE, "  /^(?=.{1,32}$)[a-z@]+(?:_[a-z@]+)*_[0-9]{1,3}$/,\n"),
    ("site-code-takes-plus", S, SITE, "  /^(?=.{1,32}$)[a-z+]+(?:_[a-z+]+)*_[0-9]{1,3}$/,\n"),
    # the narrow check of the fourth commit: its finding 2's survivors on the new forms, each loosening of the new
    # forms (finding 1), each drawn tighter than the real codes, the classes added (nit 3) and pino's keys (nit 4)
    ("sqlstate-any-case", S, SQLSTATE, "  /^[0-9A-Z]{5}$/i,\n"),
    ("site-any-case", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/i,\n"),
    ("capitals-any-case", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/i,\n"),
    ("capitals-take-dot", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9.]*(?:_[A-Z0-9.]+)*$/,\n"),
    ("site-takes-dot", S, SITE, "  /^(?=.{1,32}$)[a-z.]+(?:_[a-z.]+)*_[0-9]{1,3}$/,\n"),
    ("capitals-take-space", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9 ]*(?:_[A-Z0-9 ]+)*$/,\n"),
    ("site-takes-space", S, SITE, "  /^(?=.{1,32}$)[a-z ]+(?:_[a-z ]+)*_[0-9]{1,3}$/,\n"),
    ("site-takes-slash", S, SITE, "  /^(?=.{1,32}$)[a-z/]+(?:_[a-z/]+)*_[0-9]{1,3}$/,\n"),
    ("site-takes-colon", S, SITE, "  /^(?=.{1,32}$)[a-z:]+(?:_[a-z:]+)*_[0-9]{1,3}$/,\n"),
    ("capitals-double-or-end-underscore", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z0-9]*)*$/,\n"),
    ("site-double-underscore", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_+[a-z]+)*_[0-9]{1,3}$/,\n"),
    ("site-no-underscore-before-number", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_?[0-9]{1,3}$/,\n"),
    ("site-number-optional", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*(?:_[0-9]{1,3})?$/,\n"),
    ("site-digit-in-a-word", S, SITE, "  /^(?=.{1,32}$)[a-z][a-z0-9]*(?:_[a-z0-9]+)*_[0-9]{1,3}$/,\n"),
    ("site-number-4-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,4}$/,\n"),
    ("site-number-any-length", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]+$/,\n"),
    ("site-number-2-digits", S, SITE, "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,2}$/,\n"),
    ("capitals-any-digits", S, CAPITALS, "  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-3-digits", S, CAPITALS, "  /^(?!.*[0-9]{4})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-1-digit", S, CAPITALS, "  /^(?!.*[0-9]{2})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,\n"),
    ("capitals-word-from-a-letter", S, CAPITALS, "  /^(?!.*[0-9]{3})[A-Z][A-Z0-9]*(?:_[A-Z][A-Z0-9]*)*$/,\n"),
    ("suppressed-class-dropped", S, '  "SuppressedError",\n', ""),
    ("abort-class-dropped", S, '  "AbortError",\n', ""),
    ("timeout-class-dropped", S, '  "TimeoutError",\n', ""),
    ("negotiate-class-dropped", S, '  "NegotiateProtocolVersion",\n', ""),
    ("function-call-class-dropped", S, '  "FunctionCallResponse",\n', ""),
    ("pino-keys-gain-op", S, PINO, PINO.replace('"msg"]', '"msg", "op"]')),
    ("pino-keys-gain-preflight", S, PINO, PINO.replace('"msg"]', '"msg", "preflight"]')),
''' + s[b:]
open(SP + '/p14/run5/breakages.py', 'w').write(s)
print("written")
