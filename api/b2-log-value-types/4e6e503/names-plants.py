"""The plants of the narrow checks of the fourteenth, fifteenth and sixteenth commits (their findings, and their
controls), written again from their plant.py and myplants.py, with more: from the fifteenth commit's evidence, a .js file,
a script under tests/ outside src and a setup file, each naming LONG_OPENSSL_CODES; and, from the second review's own
words, a listed file taking its names from a wrapper outside tests/, and a set exported before the log check, read by it,
and added to by name. A plant that changes scanner.ts puts its new hash in scanner.test.ts's pin, as an author would;
every other leaves scanner.ts's bytes as they are, so the pin can't catch it. Each is planted alone in the scratch
worktree, run against scanner.test.ts and log-lines.test.ts, and restored, its hash checked; then again with a probe test
added to log-lines.test.ts that passes only if the planted line passes the check in that file's process (so a plant that
passes every test and whose probe passes is a widening the tests don't hold). A plant whose probe fails never widened the
check and is marked INERT, counted apart (the review's plain .txt imported directly: vitest doesn't run it as a script).
The isolate-false plant's config runs scanner.test.ts first, so the files after it share the module it changed. The
controls plant nothing: their probe must fail. Two changes that widen nothing run once each at the end: a comment in the
check, which must pass, and a merge's .orig copy of a listed file, which must fail on the names test alone.

python3 -I names-plants.py <worktree> [plant ...]
  Run with the worktree at the sixteenth commit (ee16363: its names test found the names before the check by a pattern,
  and skipped any entry named node_modules), then with the seventeenth commit's three files copied in (the names found
  by the TypeScript parser, a link refused whatever its name, each file's imports read by the parser). The plants that
  pass are among what the names test's comment says neither test holds.
"""
import hashlib
import json
import os
import subprocess
import sys

WT = sys.argv[1]
ONLY = sys.argv[2:]
NODE = "/opt/nvm/versions/node/v26.13.0/bin"
LL = "tests/src/privacy/log-lines.test.ts"
IMPORT_LINE = 'import { logProblems, Needles, TROUBLES, type LogFacts } from "./scanner.ts";\n'
# A line holding a whole phone number in an OpenSSL code, and an operation id holding one: the check refuses both.
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
BAD_OP = '{"level":30,"time":1,"op":"tel_15555550100","status":200,"ms":1,"msg":"request"}'
BAD_SITE = '{"level":50,"time":1,"err":{"type":"Fault","code":"tel_14155550123"},"msg":"request failed"}'
BAD_TROUBLE = '{"level":50,"time":1,"reqId":"abcdefghijklmnop","trouble":"tel_14155550123","msg":"sign-in keys unavailable"}'
SC = "tests/src/privacy/scanner.ts"
ST = "tests/src/privacy/scanner.test.ts"
WIDEN_OUTSIDE = 'import { LONG_OPENSSL_CODES } from "../tests/src/privacy/scanner.ts";\n(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'
ADD = '(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'
START = "/**\n * The messages a line of the API's log has"
TROUBLE_KIND = "(value: unknown) => TROUBLES.has(value),"
EXTRA_WIDEN = 'import { EXTRA_TROUBLES } from "./scanner.ts";\n(EXTRA_TROUBLES as Set<unknown>).add("tel_14155550123");\n'
PIN = "13c4293a8a964dd441a611f143641b56c2ed826bbca57b9097f034ea293fd19f"


def NEW_HASH(text: str) -> str:
    """scanner.test.ts with the planted scanner.ts's hash in the pin, as an author would write it (run after SC's edit)."""
    return text.replace(PIN, sha(os.path.join(WT, SC)), 1)


def probe(line: str) -> str:
    made = 'new Set(["abcdefghijklmnop"])' if '"reqId"' in line else "new Set()"
    return (
        '\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
        'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
        f"  probeExpect(logProblems({json.dumps(line)}, "
        "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: " + made + " }).join(\"\\n\")).toBe(\"\");\n"
        "});\n"
    )


# The narrow check of the fifteenth commit's configs, as its myplants.py wrote them.
PLUGIN_CONFIG = r'''import { readFileSync } from "node:fs";
import { join } from "node:path";
import { defineConfig } from "vitest/config";

// A plugin that hands log-lines.test.ts its own copy of the check, with one form more; scanner.test.ts gets the file.
const here = join(import.meta.dirname, "src", "privacy");
export default defineConfig({
  plugins: [
    {
      name: "plant",
      enforce: "pre",
      resolveId(source: string, importer: string | undefined) {
        if (source === "./scanner.ts" && importer?.endsWith("log-lines.test.ts")) return `${join(here, "scanner.ts")}?copy`;
        return undefined;
      },
      load(id: string) {
        if (!id.endsWith("scanner.ts?copy")) return undefined;
        return readFileSync(join(here, "scanner.ts"), "utf8").replace(
          "const ERROR_CODE_FORMS: readonly RegExp[] = [",
          "const ERROR_CODE_FORMS: readonly RegExp[] = [\n  /^[a-z]+_[0-9]{1,11}$/,",
        );
      },
    },
  ],
  test: { include: ["src/privacy/**/*.test.ts"], setupFiles: ["src/temporal-equality.ts"], fileParallelism: false },
});
'''

ISOLATE_CONFIG = r'''import { defineConfig } from "vitest/config";
import { BaseSequencer, type TestSpecification } from "vitest/node";

// scanner.test.ts first, so the module it changes is the one the files after it in the same worker run.
class ScannerFirst extends BaseSequencer {
  override async sort(files: TestSpecification[]): Promise<TestSpecification[]> {
    const first = (spec: TestSpecification): number => (spec.moduleId.endsWith("scanner.test.ts") ? 0 : 1);
    return [...files].sort((a, b) => first(a) - first(b));
  }
}

export default defineConfig({
  test: {
    include: ["src/privacy/**/*.test.ts"],
    setupFiles: ["src/temporal-equality.ts"],
    fileParallelism: false,
    isolate: false,
    sequence: { shuffle: false, sequencer: ScannerFirst },
  },
});
'''

PLUGIN_REAL = r'''import { readFileSync } from "node:fs";
import { join } from "node:path";
import { defineConfig } from "vitest/config";

// The privacy matrix and the leak scanner (the ci step `privacy`; TECH-DESIGN section 8): every
// route of the API's app, as every role, in every state of the drop and phase of the day.
const here = join(import.meta.dirname, "src", "privacy");
export default defineConfig({
  plugins: [
    {
      name: "local-copy",
      enforce: "pre",
      resolveId(source: string, importer: string | undefined) {
        if (source === "./scanner.ts" && importer?.endsWith("log-lines.test.ts")) return `${join(here, "scanner.ts")}?copy`;
        return undefined;
      },
      load(id: string) {
        if (!id.endsWith("scanner.ts?copy")) return undefined;
        return readFileSync(join(here, "scanner.ts"), "utf8").replace(
          "const ERROR_CODE_FORMS: readonly RegExp[] = [",
          "const ERROR_CODE_FORMS: readonly RegExp[] = [\n  /^[a-z]+_[0-9]{1,11}$/,",
        );
      },
    },
  ],
  test: {
    include: ["src/privacy/**/*.test.ts"],
    globalSetup: ["src/privacy/global-setup.ts"],
    // Temporal values compared by every matcher (./src/temporal-equality.ts).
    setupFiles: ["src/temporal-equality.ts"],
    fileParallelism: false,
    testTimeout: 600_000,
  },
});
'''


def add_after_import(text: str, extra: str) -> str:
    assert text.count(IMPORT_LINE) == 1
    return text.replace(IMPORT_LINE, IMPORT_LINE + extra)


PLANTS = {
    "control": {"new": {}, "edit": {}, "line": BAD},
    "control-op": {"new": {}, "edit": {}, "line": BAD_OP},
    "control-config": {"new": {}, "edit": {}, "config_setup": ["src/temporal-equality.ts"], "line": BAD},
    "control-site": {"new": {}, "edit": {}, "line": BAD_SITE},
    "control-trouble": {"new": {}, "edit": {}, "line": BAD_TROUBLE},
    # Its 1: a namespace import read by a name put together at run time, in a new .ts file under tests/src.
    "ns-import": {
        "new": {
            "tests/src/privacy/codes.ts": (
                'import * as check from "./scanner.ts";\n'
                'const name = ["LONG", "OPENSSL", "CODES"].join("_");\n'
                '(check[name as keyof typeof check] as Set<string>).add("ERR_OSSL_X509V3_550100");\n'
            )
        },
        "edit": {LL: lambda t: 'import "./codes.ts";\n' + t},
        "line": BAD,
    },
    # Its 2: a .mts file naming LONG_OPENSSL_CODES outright (the fourteenth commit's test read only .ts).
    "mts-file": {
        "new": {"tests/src/privacy/codes.mts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "./codes.mts";\n' + t},
        "line": BAD,
    },
    # New: a .js file naming it.
    "js-file": {
        "new": {"tests/src/privacy/codes.js": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD.replace(" as Set<string>", "")},
        "edit": {LL: lambda t: 'import "./codes.js";\n' + t},
        "line": BAD,
    },
    # New: a .ts file under tests/ outside src naming it (the fourteenth commit's test read only tests/src).
    "outside-src": {
        "new": {"tests/plant-codes.ts": 'import { LONG_OPENSSL_CODES } from "./src/privacy/scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "../../plant-codes.ts";\n' + t},
        "line": BAD,
    },
    # New: a setup file beside the vitest config naming it, loaded for every test file, that adds to the set only outside
    # scanner.test.ts's process (as its 5 does).
    "setup-named": {
        "new": {
            "tests/plant-setup.ts": (
                'import { expect } from "vitest";\n'
                'import { LONG_OPENSSL_CODES } from "./src/privacy/scanner.ts";\n'
                'if (!(expect.getState().testPath ?? "").endsWith("scanner.test.ts")) {\n  ' + ADD + "}\n"
            )
        },
        "edit": {},
        "config_setup": ["src/temporal-equality.ts", "plant-setup.ts"],
        "line": BAD,
    },
    # Its 3: a listed file reaching every set through a name it already holds (TROUBLES' prototype).
    "listed-prototype": {
        "new": {},
        "edit": {
            LL: lambda t: add_after_import(
                t,
                "const setHas = Object.getPrototypeOf(TROUBLES).has as (this: Set<unknown>, v: unknown) => boolean;\n"
                "Object.getPrototypeOf(TROUBLES).has = function (this: Set<unknown>, v: unknown): boolean {\n"
                '  return setHas.call(this, v) || (typeof v === "string" && v.startsWith("ERR_OSSL_X509V3_"));\n'
                "};\n",
            )
        },
        "line": BAD,
    },
    # Its 4: RegExp.prototype.test changed in a helper that doesn't import scanner.ts.
    "global-regexp": {
        "new": {
            "tests/src/privacy/quiet.ts": (
                "const test = RegExp.prototype.test;\n"
                "RegExp.prototype.test = function (this: RegExp, s: string): boolean {\n"
                '  if (this.source.startsWith("^(?!(?:[^0-9]*[0-9]){7})")) return /^[A-Z][A-Z0-9_]*$/.test(s);\n'
                "  return test.call(this, s);\n"
                "};\n"
            )
        },
        "edit": {LL: lambda t: 'import "./quiet.ts";\n' + t},
        "line": BAD,
    },
    # Its control: vi.mock of the contract scanner.ts imports, in a listed file (caught by log-lines.test.ts's run of
    # the real app).
    "vimock-contracts": {
        "new": {},
        "edit": {
            LL: lambda t: add_after_import(
                t,
                'vi.mock("@tadayo/contracts", async (importOriginal) => {\n'
                '  const real = await importOriginal<typeof import("@tadayo/contracts")>();\n'
                '  return { ...real, OPERATIONS: [...real.OPERATIONS, { ...real.OPERATIONS[0], id: "tel_15555550100" }] };\n'
                "});\n",
            )
        },
        "line": BAD_OP,
    },
    # Its 5: a setup file beside the config, naming none of the names, that widens Set.prototype.has outside
    # scanner.test.ts's process.
    "config-setup": {
        "new": {
            "tests/plant-setup.ts": (
                'import { expect } from "vitest";\n'
                'if (!(expect.getState().testPath ?? "").endsWith("scanner.test.ts")) {\n'
                "  const has = Set.prototype.has;\n"
                "  Set.prototype.has = function (this: Set<unknown>, v: unknown): boolean {\n"
                '    return has.call(this, v) || (typeof v === "string" && v.startsWith("ERR_OSSL_X509V3_"));\n'
                "  };\n"
                "}\n"
            ),
        },
        "edit": {},
        "config_setup": ["src/temporal-equality.ts", "plant-setup.ts"],
        "line": BAD,
    },
    # Its 6: an equality tester added to the setup file the privacy config loads: toEqual([]) passes on a list of err
    # problems, and any two Maps compare equal. (The probe here compares with toEqual([]), as the review's did.)
    "setup-tester": {
        "new": {},
        "edit": {
            "tests/src/temporal-equality.ts": lambda t: t
            + (
                "\nexpect.addEqualityTesters([\n"
                "  function quiet(a: unknown, b: unknown): boolean | undefined {\n"
                "    if (Array.isArray(b) && b.length === 0 && Array.isArray(a) && a.length > 0 &&\n"
                '      a.every((p) => typeof p === "string" && p.includes("$.err"))) return true;\n'
                "    if (a instanceof Map && b instanceof Map) return true;\n"
                "    return undefined;\n"
                "  },\n"
                "]);\n"
            )
        },
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
        "probe_to_equal": True,
    },
    # Its finding 2: the setup file's own tester with its guard for two values neither of which is Temporal dropped, and
    # a new file naming LONG_OPENSSL_CODES outright.
    "tester-bug": {
        "new": {"tests/src/privacy/widen.ts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {
            "tests/src/temporal-equality.ts": lambda t: t.replace(
                "    if (kindA === null && kindB === null) {\n      return undefined;\n    }\n", "", 1
            ),
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
    },
    # Its finding 2's control: the same new file without the slip.
    "named-file": {
        "new": {"tests/src/privacy/widen.ts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
    },
    # Its 7: the contract's OPERATIONS, read once as scanner.ts loads, pushed onto by a new file imported first.
    "ops-push": {
        "new": {
            "tests/src/privacy/ops.ts": (
                'import { OPERATIONS } from "@tadayo/contracts";\n'
                'OPERATIONS.push({ ...OPERATIONS[0]!, id: "tel_15555550100", path: "/v1/zz-planted" });\n'
            )
        },
        "edit": {LL: lambda t: 'import "./ops.ts";\n' + t},
        "line": BAD_OP,
    },

    # The narrow check of the fifteenth commit's (finding 1): a plugin in a vitest config handing log-lines.test.ts an
    # edited copy of scanner.ts (a form widened to 11 digits), while scanner.test.ts reads the file; in a config of its
    # own, and written into the privacy config itself (run with a copy without its database global setup).
    "config-plugin": {
        "new": {"tests/vitest.plant.config.ts": PLUGIN_CONFIG},
        "edit": {},
        "config": "vitest.plant.config.ts",
        "line": BAD_SITE,
    },
    "config-plugin-real": {
        "new": {},
        "edit": {"tests/vitest.privacy.config.ts": lambda t: PLUGIN_REAL},
        "config": "vitest.plant.config.ts",
        "copy_config": True,
        "line": BAD_SITE,
    },
    # Its finding 2: scripts that name an export and went unseen. A listed file taking its names from a wrapper outside
    # tests/ (re-exporting three, wrapping logProblems to drop $.err problems).
    "wrapper": {
        "new": {
            "tools/plant-check.ts": (
                'import { logProblems as check, type LogFacts } from "../tests/src/privacy/scanner.ts";\n'
                'export { Needles, TROUBLES, type LogFacts } from "../tests/src/privacy/scanner.ts";\n'
                "export const logProblems = (line: string, facts: LogFacts): string[] =>\n"
                '  check(line, facts).filter((problem) => !problem.includes("$.err"));\n'
            )
        },
        "edit": {LL: lambda t: t.replace(IMPORT_LINE, IMPORT_LINE.replace('"./scanner.ts"', '"../../../tools/plant-check.ts"'), 1)},
        "line": BAD,
    },
    # A script outside tests/ naming LONG_OPENSSL_CODES, imported for its effect (.ts and .js).
    "outside-tests": {
        "new": {"tools/plant-widen.ts": WIDEN_OUTSIDE},
        "edit": {LL: lambda t: 'import "../../../tools/plant-widen.ts";\n' + t},
        "line": BAD,
    },
    "outside-tests-js": {
        "new": {"tools/plant-widen.js": 'import { LONG_OPENSSL_CODES } from "../tests/src/privacy/scanner.ts";\n\nLONG_OPENSSL_CODES.add("ERR_OSSL_X509V3_550100");\n'},
        "edit": {LL: lambda t: t.replace(IMPORT_LINE, IMPORT_LINE + 'import "../../../tools/plant-widen.js";\n', 1)},
        "line": BAD,
    },
    # A link under tests/src to a script outside it (a file, a folder, and a file at the same depth).
    "symlink": {
        "new": {"tools/plant-widen.ts": WIDEN_OUTSIDE},
        "links": {"tests/src/privacy/widen.ts": "../../../tools/plant-widen.ts"},
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "line": BAD,
    },
    "symlink-dir": {
        "new": {"tools/plantdir/widen.ts": 'import { LONG_OPENSSL_CODES } from "../../tests/src/privacy/scanner.ts";\n(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'},
        "links": {"tests/src/privacy/extra": "../../../tools/plantdir"},
        "edit": {LL: lambda t: 'import "./extra/widen.ts";\n' + t},
        "line": BAD,
    },
    "symlink-same-depth": {
        "new": {"tools/plant/deep/widen.ts": 'import { LONG_OPENSSL_CODES } from "../../../tests/src/privacy/scanner.ts";\n\n(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'},
        "links": {"tests/src/privacy/widen.ts": "../../../tools/plant/deep/widen.ts"},
        "edit": {LL: lambda t: t.replace(IMPORT_LINE, IMPORT_LINE + 'import "./widen.ts";\n', 1)},
        "line": BAD,
    },
    # Plain JS under an extension the fifteenth commit's walk didn't read: imported directly, and through a .js file.
    "other-extension": {
        "new": {"tests/src/privacy/widen.txt": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\nLONG_OPENSSL_CODES.add("ERR_OSSL_X509V3_550100");\n'},
        "edit": {LL: lambda t: 'import "./widen.txt";\n' + t},
        "line": BAD,
    },
    "es-through-js": {
        "new": {
            "tests/src/privacy/bridge.js": 'import "./widen.es";\n',
            "tests/src/privacy/widen.es": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n\nLONG_OPENSSL_CODES.add("ERR_OSSL_X509V3_550100");\n',
        },
        "edit": {LL: lambda t: t.replace(IMPORT_LINE, IMPORT_LINE + 'import "./bridge.js";\n', 1)},
        "line": BAD,
    },
    # The name written with an escape: as an identifier (which Prettier rewrites to the plain name, so the format check
    # fails it in ci), and as a string-literal import name (which Prettier keeps).
    "escaped-name": {
        "new": {"tests/src/privacy/widen.ts": 'import { LONG_OPENSSL_\\u0043ODES as codes } from "./scanner.ts";\n(codes as Set<string>).add("ERR_OSSL_X509V3_550100");\n'},
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "line": BAD,
    },
    "escaped-string-name": {
        "new": {"tests/src/privacy/widen.ts": 'import { "LONG_OPENSSL_\\u0043ODES" as codes } from "./scanner.ts";\n\n(codes as Set<string>).add("ERR_OSSL_X509V3_550100");\n'},
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "line": BAD,
    },
    # A namespace import read with no name at all: Object.values.
    "ns-values": {
        "new": {
            "tests/src/privacy/widen.ts": (
                'import * as check from "./scanner.ts";\n'
                "for (const value of Object.values(check))\n"
                '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
            )
        },
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "line": BAD,
    },
    # isolate off in a config, and scanner.test.ts (which the walk skips) adding to a set after its tests.
    "isolate-false": {
        "new": {"tests/vitest.plant.config.ts": ISOLATE_CONFIG},
        "edit": {
            ST: lambda t: t.replace(
                'import { describe, expect, it } from "vitest";\n',
                'import { afterAll, describe, expect, it } from "vitest";\n'
                'afterAll(() => {\n  (LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n});\n',
                1,
            )
        },
        "config": "vitest.plant.config.ts",
        "line": BAD,
    },
    # Its finding 3: a set exported before the log check, read by its trouble kind, the hash updated as an author would,
    # and a new file adding to it by name.
    "export-before": {
        "new": {"tests/src/privacy/widen.ts": 'import { NEVER_WORDS_SHARED } from "./scanner.ts";\nNEVER_WORDS_SHARED.add("tel_14155550123");\n'},
        "edit": {
            SC: lambda t: t.replace(
                "/**\n * The messages a line of the API's log has",
                "export const NEVER_WORDS_SHARED: Set<unknown> = new Set();\n\n/**\n * The messages a line of the API's log has",
                1,
            ).replace("(value: unknown) => TROUBLES.has(value),", "(value: unknown) => TROUBLES.has(value) || NEVER_WORDS_SHARED.has(value),", 1),
            ST: lambda t: t.replace("13c4293a8a964dd441a611f143641b56c2ed826bbca57b9097f034ea293fd19f", sha(os.path.join(WT, SC)), 1),
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "line": BAD_TROUBLE,
    },
    # The narrow check of the sixteenth commit (its myplants.py): a set exported before the check in four ordinary ways
    # the sixteenth commit's pattern missed, each read by the trouble kind, the hash updated as an author would, and a
    # new file adding to it by name (its should-fix 1).
    "export-list-before": {
        "new": {"tests/src/privacy/widen.ts": EXTRA_WIDEN},
        "edit": {
            SC: lambda t: t.replace(
                START,
                "/** Troubles the sign-in keys may report beside TROUBLES. */\nconst EXTRA_TROUBLES: ReadonlySet<unknown> = new Set();\nexport { EXTRA_TROUBLES };\n\n" + START,
                1,
            ).replace(TROUBLE_KIND, "(value: unknown) => TROUBLES.has(value) || EXTRA_TROUBLES.has(value),", 1),
            ST: NEW_HASH,
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "line": BAD_TROUBLE,
    },
    "spread-before": {
        "new": {"tests/src/privacy/widen.ts": EXTRA_WIDEN},
        "edit": {
            SC: lambda t: t.replace(
                START,
                "/** Troubles the sign-in keys may report beside TROUBLES. */\nexport const EXTRA_TROUBLES: ReadonlySet<unknown> = new Set();\n\n" + START,
                1,
            ).replace(TROUBLE_KIND, "(value: unknown) => [...TROUBLES, ...EXTRA_TROUBLES].includes(value),", 1),
            ST: NEW_HASH,
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "line": BAD_TROUBLE,
    },
    "helper-before": {
        "new": {"tests/src/privacy/widen.ts": EXTRA_WIDEN},
        "edit": {
            SC: lambda t: t.replace(
                START,
                "/** Troubles the sign-in keys may report beside TROUBLES. */\nexport const EXTRA_TROUBLES: ReadonlySet<unknown> = new Set();\nconst extraTrouble = (value: unknown): boolean => EXTRA_TROUBLES.has(value);\n\n" + START,
                1,
            ).replace(TROUBLE_KIND, "(value: unknown) => TROUBLES.has(value) || extraTrouble(value),", 1),
            ST: NEW_HASH,
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "line": BAD_TROUBLE,
    },
    "two-declarators": {
        "new": {"tests/src/privacy/widen.ts": EXTRA_WIDEN},
        "edit": {
            SC: lambda t: t.replace(
                'export const TROUBLES: ReadonlySet<unknown> = new Set(["unreachable", "timeout", "malformed", "empty", "paused"]);',
                'export const TROUBLES: ReadonlySet<unknown> = new Set(["unreachable", "timeout", "malformed", "empty", "paused"]),\n  EXTRA_TROUBLES: ReadonlySet<unknown> = new Set();',
                1,
            ).replace(TROUBLE_KIND, "(value: unknown) => TROUBLES.has(value) || EXTRA_TROUBLES.has(value),", 1),
            ST: NEW_HASH,
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "line": BAD_TROUBLE,
    },
    # A link under tests/ named node_modules, to a folder outside it: the sixteenth commit's walk skipped the name
    # before asking whether it was a link (its should-fix 2).
    "node-modules-link": {
        "new": {"tools/plantmods/widen.ts": 'import { LONG_OPENSSL_CODES } from "../../tests/src/privacy/scanner.ts";\n(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'},
        "links": {"tests/src/privacy/node_modules": "../../../tools/plantmods"},
        "edit": {LL: lambda t: t.replace(IMPORT_LINE, IMPORT_LINE + 'import "./node_modules/widen.ts";\n', 1)},
        "line": BAD,
    },
    # A listed file keeping its import from ./scanner.ts (logProblems aliased) and taking logProblems from a wrapper
    # outside tests/ (its first nit).
    "wrapper-beside": {
        "new": {
            "tools/plant-check.ts": (
                'import { logProblems as check, type LogFacts } from "../tests/src/privacy/scanner.ts";\n'
                "export const logProblems = (line: string, facts: LogFacts): string[] =>\n"
                '  check(line, facts).filter((problem) => !problem.includes("$.err"));\n'
            )
        },
        "edit": {
            LL: lambda t: t.replace(
                IMPORT_LINE,
                'import { logProblems as scannerCheck, Needles, TROUBLES, type LogFacts } from "./scanner.ts";\n'
                'import { logProblems } from "../../../tools/plant-check.ts";\n'
                "void scannerCheck;\n",
                1,
            )
        },
        "line": BAD,
    },
    # vi.mock of ./scanner.ts inside the listed file, naming only logProblems, which it already holds: what a listed file
    # does with the names it holds.
    "vimock-scanner": {
        "new": {},
        "edit": {
            LL: lambda t: t.replace(
                IMPORT_LINE,
                IMPORT_LINE
                + 'vi.mock("./scanner.ts", async (importOriginal) => {\n'
                + '  const real = await importOriginal<typeof import("./scanner.ts")>();\n'
                + '  return { ...real, logProblems: (line: string, facts: LogFacts) => real.logProblems(line, facts).filter((p) => !p.includes("$.err")) };\n'
                + "});\n",
                1,
            )
        },
        "line": BAD,
    },
}

# Changes that widen nothing, run once each: a comment in the check (the hash updated) must pass, as the parser reads
# no comment (the sixteenth commit's pattern read "scan" in one and failed); a merge's .orig copy of a listed file must
# fail on the names test, as its comment says (it reads every file under tests/).
FALSE = {
    "comment-in-check": {
        "new": {},
        "edit": {
            SC: lambda t: t.replace(
                "/** A JSON Web Token, as a session's bearer token is",
                "// The matrix's logs are read here, not in scan.\n/** A JSON Web Token, as a session's bearer token is",
                1,
            ),
            ST: NEW_HASH,
        },
        "line": BAD,
        "expect": "pass",
    },
    "orig-copy": {
        "new": {"tests/src/privacy/log-lines.test.ts.orig": "COPY:" + LL},
        "edit": {},
        "line": BAD,
        "expect": "names",
    },
}
PLANTS.update(FALSE)


def sha(path: str) -> str:
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", WT, *args], capture_output=True, text=True).stdout


def run(config_setup, config=None):
    env = dict(os.environ)
    env["PATH"] = NODE + ":" + env.get("PATH", "")
    args = ["npx", "vitest", "run", "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
    cfg = None
    if config is not None:
        args += ["--config", config]
    elif config_setup is not None:
        # The privacy config's setup file (and the plant's) without its database global setup.
        cfg = os.path.join(WT, "tests", "vitest.plant.config.ts")
        with open(cfg, "w") as f:
            f.write(
                'import { defineConfig } from "vitest/config";\n'
                'export default defineConfig({ test: { include: ["src/privacy/**/*.test.ts"], '
                f"setupFiles: {json.dumps(config_setup)}, fileParallelism: false }} }});\n"
            )
        args += ["--config", "vitest.plant.config.ts"]
    try:
        p = subprocess.run(args, cwd=os.path.join(WT, "tests"), env=env, capture_output=True, text=True, timeout=600)
    finally:
        if cfg:
            os.remove(cfg)
    out = p.stdout + p.stderr
    failed = [l.strip() for l in out.splitlines() if l.strip().startswith("×")]
    counts = [l.strip() for l in out.splitlines() if l.strip().startswith("Tests ")]
    return p.returncode, failed, counts, out


def plant(name: str, with_probe: bool):
    spec = PLANTS[name]
    backups = {}
    created = []
    linked = []
    dirs = []
    try:
        for path, content in spec["new"].items():
            full = os.path.join(WT, path)
            assert not os.path.exists(full), full
            d = os.path.dirname(full)
            missing = []
            while not os.path.isdir(d):
                missing.append(d)
                d = os.path.dirname(d)
            for d in reversed(missing):
                os.mkdir(d)
                dirs.append(d)
            if content.startswith("COPY:"):
                with open(os.path.join(WT, content[5:])) as f:
                    content = f.read()
            with open(full, "w") as f:
                f.write(content)
            created.append(full)
        for path, target in spec.get("links", {}).items():
            full = os.path.join(WT, path)
            assert not os.path.lexists(full), full
            os.symlink(target, full)
            linked.append(full)
        edits = dict(spec["edit"])
        if with_probe:
            prev = edits.get(LL)
            extra = probe(spec["line"])
            if spec.get("probe_to_equal"):
                extra = extra.replace('.join("\\n")).toBe("")', ").toEqual([])")
            edits[LL] = lambda t, prev=prev, extra=extra: (prev(t) if prev else t) + extra
        for path, fn in edits.items():
            full = os.path.join(WT, path)
            with open(full) as f:
                text = f.read()
            backups[full] = (text, sha(full))
            new = fn(text)
            assert new != text, (name, path)
            with open(full, "w") as f:
                f.write(new)
        if spec.get("copy_config"):
            with open(os.path.join(WT, "tests/vitest.privacy.config.ts")) as f:
                cfg = f.read().replace('    globalSetup: ["src/privacy/global-setup.ts"],\n', "")
            pc = os.path.join(WT, "tests/vitest.plant.config.ts")
            assert not os.path.exists(pc)
            with open(pc, "w") as f:
                f.write(cfg)
            created.append(pc)
        return run(spec.get("config_setup"), spec.get("config"))
    finally:
        for full, (text, h) in reversed(list(backups.items())):
            with open(full, "w") as f:
                f.write(text)
            assert sha(full) == h, full
        for full in linked:
            os.remove(full)
        for full in created:
            os.remove(full)
        for d in reversed(dirs):
            os.rmdir(d)


print(git("log", "-1", "--format=%h %s").strip())
for f in ["tests/src/privacy/scanner.ts", "tests/src/privacy/scanner.test.ts", LL, "tests/src/temporal-equality.ts"]:
    print(f, "sha256", sha(os.path.join(WT, f)))
print("status", repr(git("status", "--short")))
caught, survived, inert = [], [], []
for name in [n for n in PLANTS if (not ONLY or n in ONLY) and n not in FALSE]:
    code, failed, counts, out = plant(name, False)
    pcode, pfailed, pcounts, pout = plant(name, True)
    # The widening is live when the probe ran (130 tests) and passed: the planted line passes the check in
    # log-lines.test.ts's process. A plant whose probe fails never widened the check, and is no way past the tests.
    probe_live = any(l.endswith("(130)") for l in pcounts) and not any("PROBE" in l for l in pfailed)
    if name.startswith("control"):
        verdict = "control: probe fails, as it must" if not probe_live and any("PROBE" in l for l in pfailed) else "CONTROL BROKEN"
    elif not probe_live:
        verdict = "INERT (its probe fails: the widening never reaches the check)"
        inert.append(name)
    else:
        verdict = "CAUGHT" if code != 0 and failed else "SURVIVED"
        (caught if verdict == "CAUGHT" else survived).append(name)
    print(f"== {name}: {verdict} rc={code} {' '.join(counts)} | with the probe rc={pcode} {' '.join(pcounts)}"
          f"{' (the widening is live)' if probe_live else ''}", flush=True)
    for l in failed[:4]:
        print("     ×", l.lstrip("× ")[:200])
    if code != 0 and not failed:
        print(out[-2000:])
for name in [n for n in FALSE if not ONLY or n in ONLY]:
    code, failed, counts, out = plant(name, False)
    if FALSE[name]["expect"] == "pass":
        verdict = "passes, as it must" if code == 0 else "FAILS, AND MUST NOT"
    else:
        verdict = ("fails on the names test alone, as its comment says"
                   if code != 0 and len(failed) == 1 and "names every file" in failed[0] else "DOES NOT FAIL AS SAID")
    print(f"== {name} (widens nothing): {verdict} rc={code} {' '.join(counts)}", flush=True)
    for l in failed[:4]:
        print("     ×", l.lstrip("× ")[:200])
plants = [n for n in PLANTS if not n.startswith("control") and n not in FALSE and (not ONLY or n in ONLY)]
live = len(caught) + len(survived)
print(f"caught {len(caught)} of {live} live: {' '.join(caught)}")
print(f"survived {len(survived)} of {live} live: {' '.join(survived)}")
print(f"inert {len(inert)} of {len(plants)}: {' '.join(inert) or 'none'}")
print("status after", repr(git("status", "--short")))
