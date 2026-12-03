// The names test's pins, worked out from a worktree's scanner.ts as the test does (scanner.test.ts at the eighteenth to
// twenty-second commits): the names exported to the check, the declarations before it the check reaches, the exported
// values that hand out what it reaches, the exported values before it that it reaches, and (from the twentieth commit)
// the paths of its static imports. node pins.mjs <worktree>
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
const wt = process.argv[2];
const ts = createRequire(`${wt}/package.json`)("typescript");
const source = readFileSync(`${wt}/tests/src/privacy/scanner.ts`, "utf8");
const at = source.indexOf("/**\n * The messages a line of the API's log has");
const parsed = ts.createSourceFile("scanner.ts", source, ts.ScriptTarget.Latest, true, ts.ScriptKind.TS);
const declared = new Map();
const exported = new Map();
const values = new Set();
const namesOf = (n) =>
  ts.isIdentifier(n) ? [n.text] : n.elements.flatMap((e) => (ts.isOmittedExpression(e) ? [] : namesOf(e.name)));
for (const s of parsed.statements) {
  const own = ts.isVariableStatement(s)
    ? s.declarationList.declarations.flatMap((d) => namesOf(d.name))
    : (ts.isFunctionDeclaration(s) || ts.isClassDeclaration(s) || ts.isEnumDeclaration(s) || ts.isInterfaceDeclaration(s) || ts.isTypeAliasDeclaration(s)) && s.name
      ? [s.name.text]
      : [];
  for (const n of own) declared.set(n, [...(declared.get(n) ?? []), s]);
  if (!ts.isInterfaceDeclaration(s) && !ts.isTypeAliasDeclaration(s)) for (const n of own) values.add(n);
  const mods = ts.canHaveModifiers(s) ? (ts.getModifiers(s) ?? []) : [];
  if (mods.some((m) => m.kind === ts.SyntaxKind.ExportKeyword) && !mods.some((m) => m.kind === ts.SyntaxKind.DefaultKeyword))
    for (const n of own) exported.set(n, n);
  if (ts.isExportDeclaration(s) && !s.moduleSpecifier && s.exportClause && ts.isNamedExports(s.exportClause))
    for (const e of s.exportClause.elements)
      if (ts.isIdentifier(e.name) && e.name.text !== "default") exported.set(e.name.text, (e.propertyName ?? e.name).text);
}
const isName = (node) => {
  const p = node.parent;
  return !(
    ((ts.isPropertyAccessExpression(p) || ts.isQualifiedName(p)) && (ts.isPropertyAccessExpression(p) ? p.name : p.right) === node) ||
    ((ts.isPropertyAssignment(p) || ts.isMethodDeclaration(p) || ts.isPropertyDeclaration(p) || ts.isPropertySignature(p) ||
      ts.isMethodSignature(p) || ts.isGetAccessorDeclaration(p) || ts.isSetAccessorDeclaration(p) || ts.isEnumMember(p)) &&
      p.name === node)
  );
};
const reach = (from) => {
  const r = new Set(from);
  const q = [...r];
  for (let s = q.pop(); s !== undefined; s = q.pop()) {
    const v = (node) => {
      if (ts.isIdentifier(node) && isName(node))
        for (const f of declared.get(node.text) ?? []) if (!r.has(f)) { r.add(f); q.push(f); }
      ts.forEachChild(node, v);
    };
    v(s);
  }
  return r;
};
const reached = reach(parsed.statements.filter((s) => s.getStart() >= at));
const statementsOf = (n) => declared.get(exported.get(n) ?? n) ?? [];
const inCheck = [...exported.keys()].filter((n) => statementsOf(n).some((s) => s.getStart() >= at));
const reachedBefore = [...declared].filter(([, ss]) => ss.some((s) => reached.has(s) && s.getStart() < at)).map(([n]) => n);
const reachedValues = new Set([...reached].filter((s) => !ts.isInterfaceDeclaration(s) && !ts.isTypeAliasDeclaration(s)));
const handing = [...exported.keys()].filter((n) => {
  const own = statementsOf(n);
  return values.has(exported.get(n) ?? n) && !inCheck.includes(n) && [...reach(own)].some((s) => reachedValues.has(s) && !own.includes(s));
});
const before = [...exported.keys()].filter((n) => !inCheck.includes(n) && statementsOf(n).some((s) => reachedValues.has(s)));
// The static imports' paths, in order, as the twentieth commit's test lists them (its imports pin).
const imports = [];
const importsOf = (node) => {
  if (ts.isImportDeclaration(node) && ts.isStringLiteral(node.moduleSpecifier)) imports.push(node.moduleSpecifier.text);
  ts.forEachChild(node, importsOf);
};
importsOf(parsed);
if (process.argv[3] !== "v17") {
  console.log(JSON.stringify({ inCheck: inCheck.join(" "), reachedBefore: reachedBefore.join(" "), handing: handing.join(" "), before: before.join(" "), imports: imports.join(" ") }));
} else {
  // The seventeenth commit's reading (4e6e503): one statement per name, the last to declare it; a name exported or a
  // value when the statement that first declared it does; an export list's local name; the reach from the check.
  const last = new Map();
  const exp17 = new Set();
  const val17 = new Set();
  const bind = (n, s) => {
    if (ts.isIdentifier(n)) last.set(n.text, s);
    else for (const e of n.elements) if (!ts.isOmittedExpression(e)) bind(e.name, s);
  };
  for (const s of parsed.statements) {
    const had = new Set(last.keys());
    if (ts.isVariableStatement(s)) for (const d of s.declarationList.declarations) bind(d.name, s);
    else if ((ts.isFunctionDeclaration(s) || ts.isClassDeclaration(s) || ts.isEnumDeclaration(s)) && s.name) last.set(s.name.text, s);
    else if (ts.isInterfaceDeclaration(s) || ts.isTypeAliasDeclaration(s)) last.set(s.name.text, s);
    else if (ts.isExportDeclaration(s) && !s.moduleSpecifier && s.exportClause && ts.isNamedExports(s.exportClause))
      for (const e of s.exportClause.elements) exp17.add((e.propertyName ?? e.name).text);
    const added = [...last.keys()].filter((n) => !had.has(n));
    if (!ts.isInterfaceDeclaration(s) && !ts.isTypeAliasDeclaration(s)) for (const n of added) val17.add(n);
    if (ts.canHaveModifiers(s) && (ts.getModifiers(s) ?? []).some((m) => m.kind === ts.SyntaxKind.ExportKeyword))
      for (const n of added) exp17.add(n);
  }
  const r17 = new Set(parsed.statements.filter((s) => s.getStart() >= at));
  const q = [...r17];
  for (let s = q.pop(); s !== undefined; s = q.pop()) {
    const v = (node) => {
      if (ts.isIdentifier(node) && isName(node)) {
        const f = last.get(node.text);
        if (f !== undefined && !r17.has(f)) { r17.add(f); q.push(f); }
      }
      ts.forEachChild(node, v);
    };
    v(s);
  }
  const in17 = [...last].filter(([n, s]) => exp17.has(n) && s.getStart() >= at).map(([n]) => n);
  const before17 = [...last].filter(([n, s]) => exp17.has(n) && val17.has(n) && r17.has(s) && s.getStart() < at).map(([n]) => n);
  console.log(JSON.stringify({ inCheck: in17.join(" "), before: before17.join(" ") }));
}
