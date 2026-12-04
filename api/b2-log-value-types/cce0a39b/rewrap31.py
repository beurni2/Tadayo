"""Rewrap the names test's comment paragraphs after applying exact replacements.

python3 -I rewrap.py <scanner.test.ts> [check]
With "check", rewraps without replacements and reports whether every paragraph comes back byte for byte.
"""
import sys
import textwrap

PATH = sys.argv[1]
CHECK = sys.argv[2:] == ["check"]
PREFIX = "    // "
WIDTH = 120

# Each paragraph is named by the text its first line starts with; it runs to the next line that is not a comment line
# or that starts another named paragraph.
STARTS = [
    "    // The files: every file under tests/",
    "    // What this test and the pin hold is that list",
    "      // A target with a * can reach files it doesn't name",
]

REPLACE = [
    (
        "an import's binding, __vite_ssr_import_0__, or __vi_import_0__ in a file that calls vi.mock, holds every export "
        "of the module it imports, whatever names the import binds: its twenty-ninth, finding 1; none is under tests/ "
        "today); and when the word scanner stands",
        "an import's binding, __vite_ssr_import_0__, or __vi_import_0__ in a file that calls vi.mock, holds every export "
        "of the module it imports, whatever names the import binds: its twenty-ninth, finding 1; none is under tests/ "
        "today); when a script file holds JSX (an element or a fragment), whose text no reading reads, nor an "
        "attribute's HTML entities (its thirtieth, finding 1; none is under tests/ today); when a string or a regular "
        "expression, as written or as one of those readings reads it, is the name of node:inspector (inspector or "
        "inspector/promises, with node: or without, in any case), whose Runtime domain hands out any live object of a "
        "test's process, scanner.ts's unexported sets among them, with no reference to the module (its thirtieth, "
        "finding 2; none is under tests/ today); and when the word scanner stands",
    ),
    (
        "when a name vite's or vitest's module runner binds in a module, or a global vitest sets, stands in its text, an "
        "identifier or a string (a name starting __vi_, __vite_ or __vitest_, in any case:",
        "when its text, an identifier or a string holds a name vite's or vitest's module runner binds in a module, or a "
        "global vitest sets (the sequence __vi_, __vite_ or __vitest_ anywhere in it, in any case, as written or as "
        "one of those readings reads it, so abc__vi_def too, failing safe: its thirtieth, nit 4;",
    ),
    (
        "narrow checks of its fourteenth to twenty-ninth commits found:",
        "narrow checks of its fourteenth to thirtieth commits found:",
    ),
    (
        "through a global by a key written as a string (globalThis, process, vitest's own state), through the binding",
        "through a global by any key, written as a string, put together or found by walking the global's own names "
        "(globalThis, process, vitest's own state; in a file under tests/, a key that spells a name vitest sets is "
        "listed above: its thirtieth, nit 3), through the binding",
    ),
    (
        "while the pin reads scanner.ts's bytes on disk (its twenty-ninth, nit 2);",
        "while the pin reads scanner.ts's bytes on disk (its twenty-ninth, nit 2); node:inspector's Runtime domain "
        "(queryObjects, callFunctionOn), which reaches any live object of a test's process, scanner.ts's unexported "
        "sets among them, with no reference to the module and no prototype changed, from a module that names it in a "
        "way no reading reads (a name put together at run time; a file under tests/ that names it is listed above) or "
        "from a debugger attached from outside (--inspect: its thirtieth, finding 2);",
    ),
]

with open(PATH) as f:
    lines = f.read().split("\n")

out = []
i = 0
used = set()
same = []
while i < len(lines):
    start = next((s for s in STARTS if lines[i].startswith(s)), None)
    if start is None:
        out.append(lines[i])
        i += 1
        continue
    indent = lines[i][: len(lines[i]) - len(lines[i].lstrip())]
    prefix = indent + "// "
    j = i + 1
    while j < len(lines) and lines[j].startswith(prefix) and not any(lines[j].startswith(s) for s in STARTS):
        j += 1
    para = lines[i:j]
    text = " ".join(l[len(prefix):] for l in para)
    assert "  " not in text, start
    if not CHECK:
        for n, (old, new) in enumerate(REPLACE):
            if old in text:
                assert text.count(old) == 1, old
                text = text.replace(old, new)
                used.add(n)
    wrapped = textwrap.wrap(text, width=WIDTH, initial_indent=prefix, subsequent_indent=prefix,
                            break_long_words=False, break_on_hyphens=False)
    same.append((start.strip(), wrapped == para))
    out.extend(wrapped)
    i = j

for name, ok in same:
    print(("same   " if ok else "CHANGED") + " " + name)
if CHECK:
    sys.exit(0 if all(ok for _, ok in same) else 1)
missing = [REPLACE[n][0][:60] for n in range(len(REPLACE)) if n not in used]
assert not missing, missing
with open(PATH, "w") as f:
    f.write("\n".join(out))
print("written")
