// Prints, as JSON, each club route's row of the privacy matrix (tests/src/privacy/rows.ts ROWS) from the
// repository named by the first argument: { operationId: answer }.
const repo = process.argv[2];
const ops = process.argv.slice(3);
const { ROWS } = (await import(`${repo}/tests/src/privacy/rows.ts`)) as {
  ROWS: Record<string, { answer?: string; grants?: string }>;
};
const out: Record<string, string> = {};
for (const op of ops) {
  const row = ROWS[op];
  if (row === undefined) throw new Error(`${op} has no row`);
  out[op] = row.answer ?? `grants: ${String(row.grants)}`;
}
console.log(JSON.stringify(out, null, 2));
