RAW_HEAD = ('import { beforeAll } from "vitest";\n'
            'import name from "./widen.txt?raw";\n\n'
            "// eslint-disable-next-line @typescript-eslint/no-explicit-any\n"
            "const { Session } = process.getBuiltinModule(name) as { Session: any };\n")
COMMENT_HEAD = ('import { beforeAll } from "vitest";\n\n'
                "const named = (): void => {\n  /* node:inspector */\n};\n"
                "// eslint-disable-next-line @typescript-eslint/no-explicit-any\n"
                "const { Session } = process.getBuiltinModule(/\\/\\* (\\S+) \\*\\//u.exec(String(named))?.[1] ?? \"\") as { Session: any };\n")
COMMENT_PATH = ("const named = (): void => {\n  /* ./scanner.ts */\n};\n"
                "const check = (await import(/\\/\\* (\\S+) \\*\\//u.exec(String(named))?.[1] ?? \"\")) as Record<string, unknown>;\n"
                + LOOP.format(b="check") + "export const widened = true;\n")
PLANTS.clear()
PLANTS.update({
    "q-inspector-txt-raw": {"new": {"tests/src/privacy/widen.txt": "node:inspector", W: RAW_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-comment": {"new": {W: COMMENT_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-path-comment": {"new": {W: COMMENT_PATH}, "edit": {LL: by_name("./widen.ts")}},
})
