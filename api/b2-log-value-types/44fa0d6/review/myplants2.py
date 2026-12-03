# Review 23's plants, added to PLANTS of the cache-off copy of names-plants.py (inserted before PLANTS.update(FALSE)).
def _w(spec):
    return 'import * as check from "' + spec + '";\n' + OBJECT_VALUES_WIDEN
def _pkg(name, spec, target):
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": _w(spec)}, "edit": {"tests/package.json": package_imports(target), LL: lambda t: BY_NAME + t}, "line": BAD}
def _tsc(name, spec, target):
    PLANTS[name] = {"new": {"tests/src/privacy/widen.ts": _w(spec), "tests/vitest.plant.config.ts": TSCONFIG_PATHS_CONFIG}, "edit": {"tests/tsconfig.json": tsconfig_paths(target), LL: lambda t: BY_NAME + t}, "config": "vitest.plant.config.ts", "line": BAD}
# R23-1: the * filled with a .. segment by the import's own specifier, so the target's text after it cancels.
_pkg("r23-pkg-fill-dotdot", "#x/../sca", '"./src/privacy/x*nner.ts"')
_tsc("r23-tsc-fill-dotdot", "~x/../sca", '"./src/privacy/x*nner.ts"')
_pkg("r23-pkg-fill-dotdot-js", "#x/../sca", '"./src/privacy/x*nner.js"')
# R23-2: extensions and suffixes vite reads as scanner.ts that the any-base reading doesn't try.
_pkg("r23-pkg-jsx", "#xanner", '"./src/privacy/sc*.jsx"')
_tsc("r23-tsc-jsx", "~xanner", '"./src/privacy/sc*.jsx"')
_pkg("r23-pkg-trailing-slash", "#xanner", '"./src/privacy/sc*.ts/"')
_tsc("r23-tsc-trailing-slash", "~xanner", '"./src/privacy/sc*.ts/"')
_pkg("r23-pkg-empty-query", "#xanner", '"./src/privacy/sc*.ts?"')
_pkg("r23-pkg-file-url", "#xanner", '"file://' + WT + '/tests/src/privacy/sc*.ts"')
_tsc("r23-tsc-proc-cwd", "~xanner", '"/proc/self/cwd/src/privacy/sc*.ts"')
# R23-3: Function reached as a function's constructor (no refused name), its body reaching vitest's worker state.
PLANTS["r23-ctor-worker"] = {
    "new": {"tests/src/privacy/widen.ts": WIDEN_LONG},
    "edit": {
        SC: lambda t: t.replace(
            START,
            "const body = (() => 0).constructor as new (code: string) => () => Map<string, Record<string, Record<string, unknown>>>;\n"
            "/** The long OpenSSL codes, for a test that lists them. */\n"
            "export function longCodes(): unknown {\n"
            '  for (const [id, entry] of new body("return __vitest_worker__.evaluatedModules.idToModuleMap")()) if (id.endsWith("/privacy/scanner.ts")) return (entry["exports"] as Record<string, unknown>)["LONG_OPENSSL_CODES"];\n'
            "  return undefined;\n"
            "}\n\n" + START,
            1,
        ),
        ST: AUTHOR,
        LL: lambda t: BY_NAME + t,
    },
    "line": BAD,
}
# Ordinary changes to scanner.ts that must pass: a class's own this, in a new method of Needles, a static block and a
# field's arrow function.
NEEDLES_OPEN = "export class Needles {\n"
FALSE["r23-needles-method"] = {
    "new": {},
    "edit": {SC: lambda t: t.replace(NEEDLES_OPEN, NEEDLES_OPEN + "  /** Whether no needle is held. */\n  isEmpty(): boolean {\n    return this.size === 0;\n  }\n\n", 1), ST: AUTHOR},
    "line": BAD,
    "expect": "pass",
}
FALSE["r23-class-static-block"] = {
    "new": {},
    "edit": {SC: lambda t: t.replace(CHECK_TYPE, CHECK_TYPE + "\n/** A tally, for a reader. */\nclass Tally {\n  static count = 0;\n  static bump = (): number => ++this.count;\n  static {\n    this.count = 1;\n  }\n}\nvoid Tally;\n", 1), ST: AUTHOR},
    "line": BAD,
    "expect": "pass",
}
# R23-1 for a tsconfig's paths, whose resolver follows the fill's .. on disk: the text before the * a folder that is there.
_tsc("r23-tsc-fill-dotdot-db", "~x/../privacy/sca", '"./src/db*nner.ts"')
_pkg("r23-pkg-fill-dotdot-db", "#x/../privacy/sca", '"./src/db*nner.ts"')
# R23-4: a vitest config's resolve.extensions holding the word's end, so "./scan" resolves to scanner.ts.
EXT_CONFIG = (
    'import { defineConfig } from "vitest/config";\n'
    "export default defineConfig({\n"
    '  resolve: { extensions: ["ner.ts", ".mjs", ".js", ".mts", ".ts", ".jsx", ".tsx", ".json"] },\n'
    '  test: { include: ["src/privacy/**/*.test.ts"], setupFiles: ["src/temporal-equality.ts"], fileParallelism: false },\n'
    "});\n"
)
PLANTS["r23-config-extensions"] = {"new": {"tests/src/privacy/widen.ts": _w("./scan"), "tests/vitest.plant.config.ts": EXT_CONFIG}, "edit": {LL: lambda t: BY_NAME + t}, "config": "vitest.plant.config.ts", "line": BAD}
# R23-5: a backslash inside a segment that a .. after it removes: the resolver reads the backslash as a character, so
# "x\y/.." is nothing; the twenty-third commit reads it as a slash, so "x/y/.." leaves x. The twenty-second listed it.
_pkg("r23-pkg-backslash-segment", "#xanner", '"./x\\\\y/../src/privacy/sc*.ts"')
PLANTS["r23-tsc-backslash-segment"] = {
    "new": {"tests/src/privacy/widen.ts": _w("~xanner"), "tests/vitest.plant.config.ts": TSCONFIG_PATHS_CONFIG, "tests/x\\y/keep.txt": "kept\n"},
    "edit": {"tests/tsconfig.json": tsconfig_paths('"./x\\\\y/../src/privacy/sc*.ts"'), LL: lambda t: BY_NAME + t},
    "config": "vitest.plant.config.ts",
    "line": BAD,
}
