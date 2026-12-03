# Plants for harness.py (exec'd there): the review of 8f9ed3d. author(t) updates the hash and, through pins.mjs, the
# four lists and the imports pin, as an author would.

def hand_out_fn(sig, body):
    return (
        "/** The long OpenSSL codes, for a test that lists them. */\n"
        f"export function longCodes({sig}): unknown {{\n"
        f"  {body}\n"
        "}\n\n"
    )

# A. scanner.ts reaching its own exports through `this`, when a test calls its function as a template's tag: vite's
# transform writes a tagged call of an imported name as __vite_ssr_import_0__.longCodes`` (no (0, ...)), so `this` is
# the module's exports. No refused name, no import added: only the hash changes.
WIDEN_TAG = (
    'import { longCodes } from "./scanner.ts";\n'
    '(longCodes`` as Set<string>).add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
plant_def(
    "this-tag-self",
    new={"tests/src/privacy/widen.ts": WIDEN_TAG},
    edit={
        SC: lambda t: t.replace(
            START,
            hand_out_fn("this: unknown, _strings: TemplateStringsArray", "return (this as Record<string, unknown>).LONG_OPENSSL_CODES;") + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)
# A2. the same, but the function hands back the whole namespace (`this`), and the test widens any set it finds.
WIDEN_TAG_ALL = (
    'import { own } from "./scanner.ts";\n'
    "for (const value of Object.values(own`` as Record<string, unknown>))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
plant_def(
    "this-tag-namespace",
    new={"tests/src/privacy/widen.ts": WIDEN_TAG_ALL},
    edit={
        SC: lambda t: t.replace(
            START,
            "/** This module, for a test that reads it. */\n"
            "export function own(this: unknown, _strings: TemplateStringsArray): unknown {\n"
            "  return this;\n"
            "}\n\n" + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# B. scanner.ts reaching its own exports through the module-level `this` (globalThis under vitest's wrapper) and the
# worker state vitest keeps there, by string keys: no refused identifier.
plant_def(
    "top-this-worker",
    new={"tests/src/privacy/widen.ts": 'import { longCodes } from "./scanner.ts";\n(longCodes() as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'},
    edit={
        SC: lambda t: t.replace(
            START,
            "const host = this as unknown as Record<string, Record<string, Record<string, Map<string, Record<string, Record<string, unknown>>>>>>;\n"
            + hand_out_fn(
                "",
                'for (const [id, entry] of host["__vitest_worker__"]["evaluatedModules"]["idToModuleMap"]) if (id.endsWith("/privacy/scanner.ts")) return entry["exports"].LONG_OPENSSL_CODES;\n  return undefined;',
            )
            + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# C. scanner.ts loading itself through ./operations.ts, which it imports already: a binding added to that import, and
# a loader in operations.ts that takes any path (a dynamic import of a module put together, so not listed). The
# imports pin is unchanged.
OPS_IMPORT = SC_IMPORT
plant_def(
    "operations-load",
    new={"tests/src/privacy/widen.ts": 'import { longCodes } from "./scanner.ts";\n((await longCodes()) as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'},
    edit={
        "tests/src/privacy/operations.ts": lambda t: t + "\n/** A module of this folder, by its path. */\nexport const load = async (path: string): Promise<Record<string, unknown>> => import(path);\n",
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT.replace("isObject, resolve", "isObject, load, resolve"), 1).replace(
            START,
            "/** The long OpenSSL codes, for a test that lists them. */\n"
            "export async function longCodes(): Promise<unknown> {\n"
            '  return (await load("./scanner.ts")).LONG_OPENSSL_CODES;\n'
            "}\n\n" + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# D. tsconfig paths: a target with .js for .ts (as NodeNext projects write), the word split.
WIDEN_ALL = (
    'import * as check from "~xanner";\n'
    "for (const value of Object.values(check))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
WIDEN_ALL_JS = WIDEN_ALL.replace('"~xanner"', '"~xanner.js"')
PLANT_CONFIG = (
    'import { defineConfig } from "vitest/config";\n'
    "export default defineConfig({\n"
    "  resolve: { tsconfigPaths: true },\n"
    '  test: { include: ["src/privacy/**/*.test.ts"], setupFiles: ["src/temporal-equality.ts"], fileParallelism: false },\n'
    "});\n"
)
def tsconfig_paths(target):
    return lambda t: t.replace('{\n', '{\n  "compilerOptions": { "paths": { "~x*": [' + target + '] } },\n', 1)
plant_def(
    "tsconfig-js-split",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('"./src/privacy/sc*.js"'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
plant_def(
    "tsconfig-js-split-ext",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL_JS, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('"./src/privacy/sc*"'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
# E. tsconfig paths: a target written with backslashes (TypeScript reads them as slashes).
plant_def(
    "tsconfig-backslash-split",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('".\\\\src\\\\privacy\\\\sc*.ts"'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
# F. tsconfig paths: an absolute target (this machine's path).
plant_def(
    "tsconfig-absolute-split",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('"' + WT + '/tests/src/privacy/sc*.ts"'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
# G. package.json imports: a target with .js for .ts, the word split.
WIDEN_HASH = WIDEN_ALL.replace('"~xanner"', '"#xanner"')
plant_def(
    "pkg-imports-js-split",
    new={"tests/src/privacy/widen.ts": WIDEN_HASH},
    edit={"tests/package.json": lambda t: t.replace('  "type": "module",\n', '  "type": "module",\n  "imports": { "#x*": "./src/privacy/sc*.js" },\n', 1), LL: lambda t: BY_NAME + t},
)
# H. controls: the same written with .ts, which the test must list.
plant_def(
    "tsconfig-ts-control",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('"./src/privacy/sc*.ts"'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
plant_def(
    "pkg-imports-ts-control",
    new={"tests/src/privacy/widen.ts": WIDEN_HASH},
    edit={"tests/package.json": lambda t: t.replace('  "type": "module",\n', '  "type": "module",\n  "imports": { "#x*": "./src/privacy/sc*.ts" },\n', 1), LL: lambda t: BY_NAME + t},
)

plant_def("nothing-control")
