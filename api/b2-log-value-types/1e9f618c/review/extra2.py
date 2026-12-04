JSX_JS_PATH = PRAGMA + 'const h = (_tag, props, child) => child ?? props?.["to"] ?? "";\n' + "const check = await import(<b>./sc&#97;nner.ts</b>);\n" + LOOP.format(b="check") + "export const widened = true;\n"
PLANTS.clear()
PLANTS.update({
    "q-jsx-tpl-query": {"new": {"tests/src/privacy/widen.tpl": JSX_JS_PATH}, "edit": {LL: by_name("./widen.tpl?x.jsx")}},
    "q-jsx-mts-query": {"new": {"tests/src/privacy/widen.mts": JSX_TS_PATH}, "edit": {LL: by_name("./widen.mts?x.tsx")}},
})
