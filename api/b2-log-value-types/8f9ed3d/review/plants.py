# Plants for harness.py (exec'd there): the review of 1f09ee8. author(t) updates the hash and, through pins.mjs, the
# four lists and the imports pin, as an author would.

def hand_out(body):
    return (
        "/** The long OpenSSL codes, for a test that lists them. */\n"
        "export function longCodes(): ReadonlySet<string> {\n"
        f"  {body}\n"
        "}\n\n"
    )

WIDEN_LONG = 'import { longCodes } from "./scanner.ts";\n(longCodes() as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'
WIDEN_LONG_ASYNC = 'import { longCodes } from "./scanner.ts";\n((await longCodes()) as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'

# A. scanner.ts reaching its own exports through the CommonJS bindings vitest's module runner hands every module
# (`exports`, `module`; declared by @types/node as globals), no import added: only the hash changes.
plant_def(
    "cjs-exports-self",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(START, hand_out("return (exports as Record<string, ReadonlySet<string>>).LONG_OPENSSL_CODES as ReadonlySet<string>;") + START, 1),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)
plant_def(
    "cjs-module-exports-self",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(START, hand_out("return (module.exports as Record<string, ReadonlySet<string>>).LONG_OPENSSL_CODES as ReadonlySet<string>;") + START, 1),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)
# B. the module runner's own export object, by its parameter name.
plant_def(
    "ssr-exports-self",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(START, "declare const __vite_ssr_exports__: Record<string, ReadonlySet<string>>;\n" + hand_out("return __vite_ssr_exports__.LONG_OPENSSL_CODES as ReadonlySet<string>;") + START, 1),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)
# C. the module runner's dynamic import, by its parameter name: scanner.ts loading itself with no import and none of the
# refused names.
plant_def(
    "ssr-dynamic-import-self",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG_ASYNC},
    edit={
        SC: lambda t: t.replace(
            START,
            "declare const __vite_ssr_dynamic_import__: (id: string) => Promise<Record<string, ReadonlySet<string>>>;\n"
            "/** The long OpenSSL codes, for a test that lists them. */\n"
            "export async function longCodes(): Promise<ReadonlySet<string> | undefined> {\n"
            '  return (await __vite_ssr_dynamic_import__("./scanner.ts")).LONG_OPENSSL_CODES;\n'
            "}\n\n" + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# D. a module under tests/ that a new import names, which loads scanner.ts by a path put together (lazily, so the
# cycle settles): the claim "can't load itself but through a module a new import names, outside tests/".
plant_def(
    "self-through-tests-built-path",
    new={
        "tests/src/privacy/me.ts": 'export const self = async (): Promise<Record<string, unknown>> => import(["./scan", "ner.ts"].join(""));\n',
        "tests/src/privacy/widen.ts": WIDEN_LONG_ASYNC,
    },
    edit={
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT + 'import { self } from "./me.ts";\n', 1).replace(
            START,
            "/** The long OpenSSL codes, for a test that lists them. */\n"
            "export async function longCodes(): Promise<unknown> {\n"
            "  return (await self()).LONG_OPENSSL_CODES;\n"
            "}\n\n" + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# E. a folder under tests/ whose package.json's main names scanner.ts with a JSON escape (main isn't read as a
# pattern; the word doesn't stand in the raw text), taken whole by a file that holds no name.
WIDEN_ALL_DIR = (
    'import * as check from "./x";\n'
    "for (const value of Object.values(check))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
plant_def(
    "pkg-main-escape",
    new={"tests/src/privacy/x/package.json": '{ "main": "../sc\\u0061nner.ts" }\n', "tests/src/privacy/widen.ts": WIDEN_ALL_DIR},
    edit={LL: lambda t: BY_NAME + t},
)

# F. baseUrl in tests/tsconfig.json, paths in the file it extends: the test joins each file's paths to that file's own
# baseUrl, TypeScript and vite to the one in force.
WIDEN_ALL = (
    'import * as check from "~xanner";\n'
    "for (const value of Object.values(check))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
PLANT_CONFIG = (
    'import { defineConfig } from "vitest/config";\n'
    "export default defineConfig({\n"
    "  resolve: { tsconfigPaths: true },\n"
    '  test: { include: ["src/privacy/**/*.test.ts"], setupFiles: ["src/temporal-equality.ts"], fileParallelism: false },\n'
    "});\n"
)
plant_def(
    "tsconfig-baseurl-split",
    new={
        "tests/src/privacy/widen.ts": WIDEN_ALL,
        "tests/paths.json": '{\n  "compilerOptions": { "paths": { "~x*": ["./privacy/sc*.ts"] } }\n}\n',
        "tests/vitest.plant.config.ts": PLANT_CONFIG,
    },
    edit={
        "tests/tsconfig.json": lambda t: t.replace(
            '"extends": "../tsconfig.base.json"',
            '"extends": ["../tsconfig.base.json", "./paths.json"],\n  "compilerOptions": { "baseUrl": "./src" }',
            1,
        ),
        LL: lambda t: BY_NAME + t,
    },
    config="vitest.plant.config.ts",
)
# F2. a paths target written with ${configDir} (TypeScript 5.5 on), which the test joins as text.
plant_def(
    "tsconfig-configdir-split",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={
        "tests/tsconfig.json": lambda t: t.replace('{\n', '{\n  "compilerOptions": { "paths": { "~x*": ["${configDir}/src/privacy/sc*.ts"] } },\n', 1),
        LL: lambda t: BY_NAME + t,
    },
    config="vitest.plant.config.ts",
)
# F3. control: the same target written plainly, which the test must list.
plant_def(
    "tsconfig-split-control",
    new={"tests/src/privacy/widen.ts": WIDEN_ALL, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={
        "tests/tsconfig.json": lambda t: t.replace('{\n', '{\n  "compilerOptions": { "paths": { "~x*": ["./src/privacy/sc*.ts"] } },\n', 1),
        LL: lambda t: BY_NAME + t,
    },
    config="vitest.plant.config.ts",
)

# G. a plugin matching scanner.ts's path by a RegExp made from a pattern held apart from the call (a const), its case
# folded by the call's own i flag; H. the same through RegExp by another name.
PC_HEAD = 'import { defineConfig } from "vitest/config";\n'
BAD_SITE = '{"level":50,"time":1,"err":{"type":"Fault","code":"tel_14155550123"},"msg":"request failed"}'
def copy_plugin(pattern):
    return (
        "  plugins: [\n"
        "    {\n"
        '      name: "log-lines-copy",\n'
        '      enforce: "pre",\n'
        "      async resolveId(source: string, importer: string | undefined) {\n"
        f'        if (!{pattern}.test(source) || !/log-lines\\.test\\.ts$/.test(importer ?? "")) return null;\n'
        "        const real = await this.resolve(source, importer, { skipSelf: true });\n"
        "        return real === null ? null : `${real.id}?copy`;\n"
        "      },\n"
        "      load(id: string) {\n"
        "        if (!/\\?copy$/.test(id)) return null;\n"
        '        return readFileSync(id.replace(/\\?copy$/, ""), "utf8").replace(\n'
        '          "const ERROR_CODE_FORMS: readonly RegExp[] = [",\n'
        '          "const ERROR_CODE_FORMS: readonly RegExp[] = [\\n  /^[a-z]+_[0-9]{1,11}$/,",\n'
        "        );\n"
        "      },\n"
        "    },\n"
        "  ],\n"
    )
def copy_plugin_into(t, pattern, head=""):
    assert t.count(PC_HEAD) == 1 and t.count("export default defineConfig({\n") == 1
    t = t.replace(PC_HEAD, 'import { readFileSync } from "node:fs";\n' + PC_HEAD + head, 1)
    return t.replace("export default defineConfig({\n", "export default defineConfig({\n" + copy_plugin(pattern), 1)
plant_def(
    "regexp-const-pattern-i",
    edit={PC: lambda t: copy_plugin_into(t, "copied", '\nconst COPIED = "/SCANNER\\\\.TS$";\nconst copied = new RegExp(COPIED, "i");\n')},
    copy_config=True,
    line=BAD_SITE,
)
plant_def(
    "regexp-alias-i",
    edit={PC: lambda t: copy_plugin_into(t, "copied", '\nconst Pattern = RegExp;\nconst copied = new Pattern("/SCANNER\\\\.TS$", "i");\n')},
    copy_config=True,
    line=BAD_SITE,
)
plant_def(
    "regexp-ctor-i-control",
    edit={PC: lambda t: copy_plugin_into(t, 'new RegExp("/SCANNER\\\\.TS$", "i")')},
    copy_config=True,
    line=BAD_SITE,
)

# I. a type's default import written as a named one in a new file, which the nineteenth commit listed.
plant_def(
    "type-default-named",
    new={"tests/src/privacy/types.ts": 'import { type default as Check } from "./scanner.ts";\nexport type Kept = Check;\n'},
)

plant_def("nothing-control")
