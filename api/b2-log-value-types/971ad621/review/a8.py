F = "tests/src/privacy/zz-forms.ts"
forms = {
 "export-type-inline": 'export { type Answer } from "./scanner.ts";\n',
 "export-type-star": 'export type * from "./scanner.ts";\n',
 "export-type-star-ns": 'export type * as ns from "./scanner.ts";\n',
 "import-empty-attrs": 'import {} from "./scanner.ts" with { type: "json" };\n',
 "import-type-empty": 'import type {} from "./scanner.ts";\n',
 "export-type-empty": 'export type {} from "./scanner.ts";\n',
 "import-type-default-inline": 'import { type default as X } from "./scanner.ts";\nexport type { X };\n',
 "import-type-inline-two": 'import { type Answer, type Finding } from "./scanner.ts";\nexport type { Answer, Finding };\n',
 "import-defer-ns": 'import defer * as ns from "./scanner.ts";\nexport { ns };\n',
}
PLANTS = {}
for name, text in forms.items():
    PLANTS[name] = {"new": {F: text}, "show": r"^\s*[+-] .*zz-forms|^\s*\+ .*\[", "files": ["src/privacy/scanner.test.ts"]}
PLANTS["club-inline-type"] = {"edit": {"tests/src/privacy/club.ts": lambda t: t.replace('import type { Answer } from "./scanner.ts";', 'import { type Answer } from "./scanner.ts";')}, "show": r"^\s*[+-] .*club", "files": ["src/privacy/scanner.test.ts"]}
PLANTS["harness-drop-value"] = {"edit": {"tests/src/privacy/harness.ts": lambda t: t.replace('import { transportProblem, type Answer } from "./scanner.ts";', 'import { type Answer } from "./scanner.ts";\nconst transportProblem = (..._: unknown[]): string | undefined => undefined;')}, "show": r"^\s*[+-] .*harness", "files": ["src/privacy/scanner.test.ts"]}
for ext in ("js", "mjs", "tsx"):
    PLANTS["empty-" + ext] = {"new": {"tests/src/privacy/zz-forms." + ext: 'import {} from "./scanner.ts";\n'}, "show": r"^\s*[+-] .*zz-forms", "files": ["src/privacy/scanner.test.ts"]}
