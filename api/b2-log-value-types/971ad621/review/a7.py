SIDE = 'export type T = number;\nexport const v = 1;\n(globalThis as Record<string, unknown>)["LOADED_" + "a"] = ((globalThis as Record<string, unknown>)["LOADED_" + "a"] as string ?? "") + "x";\n'
def probe(imp):
    return (imp + '\nimport { it, expect } from "vitest";\n'
            'it("load", () => { expect(String((globalThis as Record<string, unknown>)["LOADED_" + "a"])).toBe("SHOW"); });\n')
PLANTS = {}
for name, imp in [("import-empty", 'import {} from "./side.ts";'),
                  ("import-type-inline", 'import { type T } from "./side.ts";'),
                  ("export-type-inline", 'export { type T } from "./side.ts";'),
                  ("export-empty", 'export {} from "./side.ts";'),
                  ("import-type", 'import type { T } from "./side.ts";'),
                  ("export-type", 'export type { T } from "./side.ts";'),
                  ("export-type-star", 'export type * from "./side.ts";')]:
    PLANTS[name] = {"new": {"tests/src/zz/side.ts": SIDE, "tests/src/zz/probe.test.ts": probe(imp)},
                    "show": r"Expected|Received|^\s*[+-] ", "files": ["src/zz/probe.test.ts"]}
