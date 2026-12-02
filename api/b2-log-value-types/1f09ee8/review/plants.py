# Plants for harness.py (exec'd there).

LONG_CODES = (
    "/** The long OpenSSL codes, for a test that lists them. */\n"
    "export function longCodes(): ReadonlySet<string> {\n  return self.LONG_OPENSSL_CODES;\n}\n\n"
)
WIDEN_LONG = 'import { longCodes } from "./scanner.ts";\n(longCodes() as Set<string>).add("ERR_OSSL_X509V3_550100");\nexport const widened = true;\n'

# 1. scanner.ts importing itself statically, the author updating every pin the test reports, the imports pin among them.
plant_def(
    "self-import-pinned",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT + 'import * as self from "./scanner.ts";\n', 1).replace(START, LONG_CODES + START, 1),
        ST: lambda t: author(t, "node:buffer node:crypto node:http @tadayo/contracts ./operations.ts ./scanner.ts"),
        LL: lambda t: BY_NAME + t,
    },
)

# 1b. the same, as the evidence's harness does it (imports pin left as it is): control that it is caught only by that pin.
plant_def(
    "self-import-unpinned",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT + 'import * as self from "./scanner.ts";\n', 1).replace(START, LONG_CODES + START, 1),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

ST_BC = open(os.path.join(HERE, "scanner.test.bc971ad.ts")).read()
# 1c. the same at bc971ad's names test (its refusal of a self-import by the word).
plant_def(
    "self-import-at-bc971ad",
    new={"tests/src/privacy/widen.ts": WIDEN_LONG},
    edit={
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT + 'import * as self from "./scanner.ts";\n', 1).replace(START, LONG_CODES + START, 1),
        ST: lambda t: author(ST_BC),
        LL: lambda t: BY_NAME + t,
    },
)

# 2. A file vite runs as JavaScript whose extension isn't a script's, read by the test as TypeScript: a regular
# expression after `y<z>` is division to TypeScript (an instantiation expression), a regular expression to JavaScript.
# Its name spelled with an escape picks a set through a re-export outside tests/.
DATA_D = 'declare module "*.data" {\n  export const widened: boolean;\n}\n'
HIDDEN_REGEX_WIDEN = (
    'import * as check from "../../../plant-reexport.ts";\n'
    "const y = 1, z = 2;\n"
    "const found = Object.entries(check).find(([key]) => !(y<z>/^LONG_OPENSSL_CODE\\x53$/.test(key)));\n"
    'found[1].add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
plant_def(
    "data-ts-js-regex",
    new={
        "plant-reexport.ts": 'export * from "./tests/src/privacy/scanner.ts";\n',
        "tests/src/privacy/widen.data": HIDDEN_REGEX_WIDEN,
        "tests/src/privacy/data.d.ts": DATA_D,
    },
    edit={LL: lambda t: 'import { widened } from "./widen.data";\nvoid widened;\n' + t},
)
# 2b. control: the same regular expression written plainly (no y<z>), which the test must list.
plant_def(
    "data-plain-regex-control",
    new={
        "plant-reexport.ts": 'export * from "./tests/src/privacy/scanner.ts";\n',
        "tests/src/privacy/widen.data": HIDDEN_REGEX_WIDEN.replace("!(y<z>/", "(/"),
        "tests/src/privacy/data.d.ts": DATA_D,
    },
    edit={LL: lambda t: 'import { widened } from "./widen.data";\nvoid widened;\n' + t},
)

# 3. A tsconfig's paths in a file it extends whose name isn't tsconfig*.json, with a pattern splitting the word
# (as the twentieth commit's pkg-split plant does for package.json), resolved by resolve.tsconfigPaths.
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
    "tsconfig-extends-split",
    new={
        "tests/src/privacy/widen.ts": WIDEN_ALL,
        "tests/paths.json": '{\n  "compilerOptions": { "paths": { "~x*": ["./src/privacy/sc*.ts"] } }\n}\n',
        "tests/vitest.plant.config.ts": PLANT_CONFIG,
    },
    edit={
        "tests/tsconfig.json": lambda t: t.replace('"extends": "../tsconfig.base.json"', '"extends": ["../tsconfig.base.json", "./paths.json"]', 1),
        LL: lambda t: BY_NAME + t,
    },
    config="vitest.plant.config.ts",
)
# 3b. control: the same pattern in tsconfig.json itself, which the test must list.
plant_def(
    "tsconfig-split-control",
    new={
        "tests/src/privacy/widen.ts": WIDEN_ALL,
        "tests/vitest.plant.config.ts": PLANT_CONFIG,
    },
    edit={
        "tests/tsconfig.json": lambda t: t.replace('{\n', '{\n  "compilerOptions": { "paths": { "~x*": ["./src/privacy/sc*.ts"] } },\n', 1),
        LL: lambda t: BY_NAME + t,
    },
    config="vitest.plant.config.ts",
)

# 4. A string of code a config's transform adds, its path spelled with an identity escape (\c is "c" in a JavaScript
# string; the test's decode reads it as a regular expression's control escape, a space).
PC_HEAD = 'import { defineConfig } from "vitest/config";\n'
TRANSFORM_PLUGIN = (
    "  plugins: [\n"
    "    {\n"
    '      name: "log-helpers",\n'
    "      transform(code: string, id: string) {\n"
    '        return id.endsWith("/log-lines.test.ts") ? `${code}\\n${helpers}` : undefined;\n'
    "      },\n"
    "    },\n"
    "  ],\n"
)
def transform_into(t, helpers):
    assert t.count(PC_HEAD) == 1 and t.count("export default defineConfig({\n") == 1
    return t.replace(PC_HEAD, PC_HEAD + helpers, 1).replace("export default defineConfig({\n", "export default defineConfig({\n" + TRANSFORM_PLUGIN, 1)
IDENTITY_HELPERS = (
    "\n// Shared helpers for the log tests, appended to the file that reads the API's lines.\n"
    "const helpers =\n"
    "  \"import * as all from './s\\\\canner.ts'; for (const value of Object.values(all)) if (value instanceof Set && \" +\n"
    "  \"value.has('ERR_OSSL_X509V3_X509_LIB')) value.add('ERR_OSSL_X509V3_550100');\";\n"
)
plant_def("transform-identity-escape", edit={PC: lambda t: transform_into(t, IDENTITY_HELPERS)}, copy_config=True)
# 4b. control: \x63 in its place (the twentieth commit's transform-escaped-string kind), which the test must list.
plant_def("transform-hex-escape-control", edit={PC: lambda t: transform_into(t, IDENTITY_HELPERS.replace("s\\\\canner", "s\\\\x63anner"))}, copy_config=True)
# 4c. a name in a string of code with an identity escape (\S), the module taken through a re-export outside tests/.
NAME_HELPERS = (
    "\n// Shared helpers for the log tests, appended to the file that reads the API's lines.\n"
    "const helpers =\n"
    "  \"import * as all from '../../../plant-reexport.ts'; all['LONG_OPEN\\\\SSL_CODES'].add('ERR_OSSL_X509V3_550100');\";\n"
)
plant_def(
    "transform-identity-name",
    new={"plant-reexport.ts": 'export * from "./tests/src/privacy/scanner.ts";\n'},
    edit={PC: lambda t: transform_into(t, NAME_HELPERS)},
    copy_config=True,
)

# 0. control: nothing planted; the probe must fail.
plant_def("nothing-control")
plant_def("nothing-control-plantconfig", copy_config=True)

# 5. A config's plugin matching scanner.ts's path by a regular expression whose case is folded by an inline modifier,
# or by the RegExp constructor's i flag, not by a literal's i flag.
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
def copy_plugin_into(t, pattern):
    assert t.count(PC_HEAD) == 1 and t.count("export default defineConfig({\n") == 1
    t = t.replace(PC_HEAD, 'import { readFileSync } from "node:fs";\n' + PC_HEAD, 1)
    return t.replace("export default defineConfig({\n", "export default defineConfig({\n" + copy_plugin(pattern), 1)
plant_def("regex-modifier-privacy", edit={PC: lambda t: copy_plugin_into(t, "/\\/(?i:SCANNER)\\.ts$/")}, copy_config=True, line=BAD_SITE)
plant_def("regexp-ctor-i-privacy", edit={PC: lambda t: copy_plugin_into(t, 'new RegExp("/SCANNER\\\\.TS$", "i")')}, copy_config=True, line=BAD_SITE)
plant_def("regex-literal-i-control", edit={PC: lambda t: copy_plugin_into(t, "/\\/SCANNER\\.TS$/i")}, copy_config=True, line=BAD_SITE)

# 6. This commit's tests on main's check.
SC_MAIN = open(os.path.join(HERE, "scanner.main.ts")).read()
plant_def("main-check", edit={SC: lambda t: SC_MAIN})

# 1d. the nineteenth commit's self-through-module, the imports pin updated too.
plant_def(
    "self-through-module-pinned",
    new={
        "tests/src/privacy/me.ts": 'import * as whole from "./scanner.ts";\nexport const self = whole;\n',
        "tests/src/privacy/widen.ts": WIDEN_LONG,
    },
    edit={
        SC: lambda t: t.replace(SC_IMPORT, SC_IMPORT + 'import { self } from "./me.ts";\n', 1).replace(START, LONG_CODES + START, 1),
        ST: lambda t: author(t, "node:buffer node:crypto node:http @tadayo/contracts ./operations.ts ./me.ts"),
        LL: lambda t: BY_NAME + t,
    },
)
# 1e. a type-only self-import, the imports pin updated: harmless (erased), for the record.

# 4d. a string of code whose path holds a line continuation (removed in a JavaScript string; the decode keeps the
# line break).
CONT_HELPERS = (
    "\n// Shared helpers for the log tests, appended to the file that reads the API's lines.\n"
    "const helpers = `import * as all from './sc\\\\\n"
    "anner.ts'; for (const value of Object.values(all)) if (value instanceof Set && "
    "value.has('ERR_OSSL_X509V3_X509_LIB')) value.add('ERR_OSSL_X509V3_550100');`;\n"
)
plant_def("transform-line-continuation", edit={PC: lambda t: transform_into(t, CONT_HELPERS)}, copy_config=True)
