PRAGMA = "/** @jsxRuntime classic */\n/** @jsx h */\n"
H = "const h = (_tag: unknown, props: Record<string, string> | null, child?: string): string => child ?? props?.[\"to\"] ?? \"\";\n"
def binding(text):
    return (PRAGMA + 'import { neverKey } from "./scanner.ts";\n' + H + "void neverKey;\n"
            "// eslint-disable-next-line no-eval\n"
            "const check = eval(" + text + ") as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n")
PLANTS.clear()
PLANTS.update({
    "rv-jsx-entity-binding": new_tsx(binding("<b>&#95;_vite_ssr_import_0__</b>")),
    "rv-jsx-escape-binding": new_tsx(binding("<b>\\u005f_vite_ssr_import_0__</b>")),
    "rv-jsx-attr-entity-binding": new_tsx(binding('<b to="&#95;_vite_ssr_import_0__" />')),
    "control-jsx-binding": new_tsx(PRAGMA + 'import { neverKey } from "./scanner.ts";\n' + H + "void neverKey;\nconst check = <b>x</b>;\nvoid check;\nexport const widened = true;\n"),
})
