// The classThis of the twenty-fifth commit's scanner.test.ts (the twenty-fourth's, unchanged), read from the file and
// run on snippets: whether each this is refused. vite 8.3.5 runs legacy decorators once a tsconfig turns
// experimentalDecorators on (the narrow check of the twenty-fourth commit, finding 1), and names-plants.py's
// r24-decorator-this loads one; this shows the rule alone, on the other places a this can stand.
import { createRequire } from "node:module";
import { readFileSync } from "node:fs";
const require = createRequire("/home/user/Tadayo/tests/package.json");
const ts = require("typescript");
const test = readFileSync("/home/user/Tadayo/tests/src/privacy/scanner.test.ts", "utf8");
const body = test.slice(test.indexOf("    const classThis = "), test.indexOf("    const loading = "));
console.log("classThis as in scanner.test.ts:\n" + body);
const classThis = new Function("ts", body.replace("const classThis = ", "return ").replace(/: ts\.Node\): boolean =>/u, ") =>").replace(/\(node\)/u, "(node)"))(ts);
const snippets = {
  "a member's decorator": "class A {\n  @((): unknown => this)\n  m(): void {}\n}\n",
  "a class's decorator": "@((): unknown => this)\nclass B {}\n",
  "a method's own this": "class C {\n  m(): unknown {\n    return this;\n  }\n}\n",
  "a field's arrow": "class D {\n  f = (): unknown => this;\n}\n",
  "a computed name": "class E {\n  [String(this)](): void {}\n}\n",
  "an object's method": "const o = {\n  m(): unknown {\n    return this;\n  },\n};\n",
  "the module's this": "const t = this;\n",
};
for (const [name, text] of Object.entries(snippets)) {
  const file = ts.createSourceFile("x.ts", text, ts.ScriptTarget.Latest, true);
  const found = [];
  const walk = (node) => {
    if (node.kind === ts.SyntaxKind.ThisKeyword) found.push(classThis(node) ? "allowed" : "refused");
    ts.forEachChild(node, walk);
  };
  walk(file);
  console.log(`${name}: ${found.join(" ")}`);
}
