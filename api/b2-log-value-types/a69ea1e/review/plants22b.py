# Second batch for harness.py (exec'd there): the review of 8f9ed3d.
exec(open(os.path.join(HERE, "plants22.py")).read())

# A2 again, under a name the check's code doesn't use as a local (the reach goes by name, so `own` was reached).
WIDEN_TAG_NS = (
    'import { moduleOfChecks } from "./scanner.ts";\n'
    "for (const value of Object.values(moduleOfChecks`` as Record<string, unknown>))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
    "export const widened = true;\n"
)
plant_def(
    "this-tag-namespace2",
    new={"tests/src/privacy/widen.ts": WIDEN_TAG_NS},
    edit={
        SC: lambda t: t.replace(
            START,
            "/** This module, for a test that reads it. */\n"
            "export function moduleOfChecks(this: unknown, _strings: TemplateStringsArray): unknown {\n"
            "  return this;\n"
            "}\n\n" + START,
            1,
        ),
        ST: lambda t: author(t),
        LL: lambda t: BY_NAME + t,
    },
)

# I. tsconfig paths: a target whose * is followed by /.. (posix.normalize drops the segment holding the *, so the
# target reads as the folder; TypeScript and vite fill the * in first, then normalize).
WIDEN_DOTDOT = WIDEN_ALL.replace('"~xanner"', '"~xanner.ts/z"')
plant_def(
    "tsconfig-dotdot-split",
    new={"tests/src/privacy/widen.ts": WIDEN_DOTDOT, "tests/vitest.plant.config.ts": PLANT_CONFIG},
    edit={"tests/tsconfig.json": tsconfig_paths('"./src/privacy/sc*/.."'), LL: lambda t: BY_NAME + t},
    config="vitest.plant.config.ts",
)
# J. package.json imports: the same.
WIDEN_HASH_DOTDOT = WIDEN_ALL.replace('"~xanner"', '"#xanner.ts/z"')
plant_def(
    "pkg-imports-dotdot-split",
    new={"tests/src/privacy/widen.ts": WIDEN_HASH_DOTDOT},
    edit={"tests/package.json": lambda t: t.replace('  "type": "module",\n', '  "type": "module",\n  "imports": { "#x*": "./src/privacy/sc*/.." },\n', 1), LL: lambda t: BY_NAME + t},
)
