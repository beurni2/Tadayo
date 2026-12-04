import postgres from "/home/user/Tadayo/node_modules/.pnpm/postgres@3.4.9/node_modules/postgres/src/index.js";
const url = "postgresql://tadayo_app:tadayo-app-ci-only@localhost:5432/postgres";
for (const level of ["error", "warning", "panic"]) {
  const seen = [];
  const sql = postgres(url, { max: 1, connection: { client_min_messages: level }, onnotice: (n) => seen.push(n.severity) });
  try {
    const [{ v, c }] = await sql`select version() as v, current_setting('client_min_messages') as c`;
    await sql.unsafe("DO $$ BEGIN RAISE NOTICE 'x'; RAISE WARNING 'x'; RAISE INFO 'x'; END $$");
    console.log(level, c, JSON.stringify(seen), v.slice(0, 20));
  } catch (e) { console.log(level, "error", e.message); }
  await sql.end();
}
