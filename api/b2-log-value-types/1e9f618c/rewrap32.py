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
        "today); when a script file holds JSX (an element or a fragment), whose text no reading reads, nor an "
        "attribute's HTML entities (its thirtieth, finding 1; none is under tests/ today); when a string or a regular "
        "expression, as written or as one of those readings reads it, is the name of node:inspector (inspector or "
        "inspector/promises, with node: or without, in any case), whose Runtime domain hands out any live object of a "
        "test's process, scanner.ts's unexported sets among them, with no reference to the module (its thirtieth, "
        "finding 2; none is under tests/ today); and when the word scanner stands",
        "today); when it holds JSX (an element or a fragment) as any of its parses reads it, whose text no reading "
        "reads, nor an attribute's HTML entities (its thirtieth, finding 1; its thirty-first, finding 3; none is under "
        "tests/ today); when the word inspector stands, in any case, in its text (a comment's too), an identifier or a "
        "string as written or as one of those readings reads it, as node:inspector's Runtime domain hands out any live "
        "object of a test's process, scanner.ts's unexported sets among them, with no reference to the module (a string "
        "of code, a data: URL or a file read as text can name it: its thirtieth, finding 2; its thirty-first, finding 1; "
        "none is under tests/ today); and when the word scanner stands",
    ),
    (
        "its twenty-fifth, nit 2); when it calls import.meta.glob",
        "its twenty-fifth, nit 2), or by a specifier with a query, or a hash past its first character, as written or as "
        "those readings read it, whatever it names (vite reads a query as a choice of how to load a module: ?raw reads a "
        "file as a string, and a query ending in .tsx or .jsx runs a module as JSX whatever its own extension: its "
        "thirty-first, finding 3; none is under tests/ today); when it calls import.meta.glob",
    ),
    (
        "narrow checks of its fourteenth to thirtieth commits found:",
        "narrow checks of its fourteenth to thirty-first commits found:",
    ),
    (
        "(a key built from pieces, a path built by code or its case changed by code);",
        "(a key built from pieces, a path built by code or its case changed by code, or a path written in a script "
        "file's comment and read back by code through Function.prototype.toString: its thirty-first, nit 6);",
    ),
    (
        "vitest sets is listed above: its thirtieth, nit 3), through the binding",
        "vitest sets is listed above: its thirtieth, nit 3), through vitest's own exports (vitest/runtime's "
        "__INTERNAL.getWorkerState, whose state holds every module's exports: its thirty-first, finding 4), through the "
        "binding",
    ),
    (
        "from a module that names it in a way no reading reads (a name put together at run time; a file under tests/ "
        "that names it is listed above) or from a debugger attached from outside (--inspect: its thirtieth, finding 2);",
        "from a module that names it in a way no reading reads (a name put together at run time; a file under tests/ in "
        "which the word inspector stands is listed above), from a debugger attached from outside, or from inside the "
        "process over the inspector's own server, opened by the process's own signal (process.kill with SIGUSR1 or its "
        "number, process._debugProcess) or by --inspect handed to it (a config's execArgv or NODE_OPTIONS) and reached "
        "by fetch and a WebSocket, naming no module (its thirtieth, finding 2; its thirty-first, finding 2);",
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
