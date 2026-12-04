/// <reference lib="esnext.temporal" />
// The API's and the worker's connections to Postgres (TECH-DESIGN section 5; T1, T3): each sends
// and reads every `timestamptz` through the time module's INSTANT_TYPE, so an instant crosses whole,
// to the microsecond, as a Temporal.Instant both ways, and a Date, which keeps milliseconds, is
// refused rather than sent. And neither prints a notice Postgres sends, which can quote a row's values (T52).

import { connect as apiConnect } from "@tadayo/api";
import { connect as workerConnect } from "@tadayo/worker";
import postgres from "postgres";
import { describe, expect, it, vi } from "vitest";

const url = process.env.DATABASE_URL ?? "";

describe("the services' connections: INSTANT_TYPE for every timestamptz (T1, T3)", () => {
  for (const [name, connect] of [
    ["the API's", apiConnect],
    ["the worker's", workerConnect],
  ] as const) {
    it(`stores a microsecond instant and reads it back whole, through ${name}, and refuses a Date`, async () => {
      expect(url, "set DATABASE_URL, as the ci step db-tests does").not.toBe("");
      const sql = connect(url);
      try {
        await sql.begin(async (tx) => {
          await tx`CREATE TEMPORARY TABLE instants (at timestamptz NOT NULL) ON COMMIT DROP`;
          const at = Temporal.Instant.from("2026-11-07T06:59:59.999999Z");
          await tx`INSERT INTO instants (at) VALUES (${at})`;
          const [row] = await tx<{ at: unknown; text: string }[]>`
            SELECT at, to_char(at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US') AS text FROM instants`;
          expect(row?.at).toBeInstanceOf(Temporal.Instant);
          expect((row?.at as Temporal.Instant).equals(at)).toBe(true);
          expect(row?.text).toBe("2026-11-07T06:59:59.999999");
          const date = new Date("2026-11-07T06:59:59.999Z") as unknown as Temporal.Instant;
          await expect(tx.savepoint((sp) => sp`INSERT INTO instants (at) VALUES (${date})`)).rejects.toThrow(TypeError);
        });
      } finally {
        await sql.end();
      }
    });
  }
});

// A notice, a warning and an info, each quoting a value: Postgres sends all three to the client as notices, and
// sends an info whatever the session's `client_min_messages` says, so the services' clients get at least that one.
const RAISED =
  "DO $$ BEGIN RAISE NOTICE 'mem_secret''s day'; RAISE WARNING 'mem_secret''s day'; RAISE INFO 'mem_secret''s day'; END $$";

describe("the services' connections: no notice Postgres sends is printed (T52)", () => {
  it("Postgres sends the notice, the warning and the info the tests raise to a client that records them (the control)", async () => {
    // It shows the statement raises what a client receives: on a plain client with the same URL, all three arrive.
    // That an info arrives whatever `client_min_messages` says is what keeps a session asking for fewer notices
    // from making the tests below pass with nothing sent.
    expect(url, "set DATABASE_URL, as the ci step db-tests does").not.toBe("");
    const seen: string[] = [];
    const control = postgres(url, {
      max: 1,
      onnotice: (notice) => {
        seen.push(String(notice.severity));
      },
    });
    try {
      await control.begin(async (tx) => {
        await tx.unsafe(RAISED);
      });
    } finally {
      await control.end();
    }
    expect(seen).toEqual(["NOTICE", "WARNING", "INFO"]);
  });

  for (const [name, connect] of [
    ["the API's", apiConnect],
    ["the worker's", workerConnect],
  ] as const) {
    it(`prints nothing when Postgres sends a notice quoting a value, through ${name}`, async () => {
      // A notice can quote a row's values, and postgres.js prints one whole with `console.log` unless it's given
      // `onnotice`, past pino and its redaction. Nor does another console method, `process.stdout` or
      // `process.stderr` print it (a write to file descriptor 1 or 2 through `node:fs` isn't seen here): `dir` and
      // `dirxml` are spied beside the other five, since in vitest's worker neither goes through them. The spies go
      // in before the client is built, so an `onnotice` that is one of them is the spy too, and they stay until the
      // client has ended and a timer has fired, so a print put off a moment is seen as well.
      expect(url, "set DATABASE_URL, as the ci step db-tests does").not.toBe("");
      const printed = [
        ...(["log", "info", "warn", "error", "debug", "dir", "dirxml"] as const).map((method) =>
          vi.spyOn(console, method).mockImplementation(() => undefined),
        ),
        vi.spyOn(process.stdout, "write").mockImplementation(() => true),
        vi.spyOn(process.stderr, "write").mockImplementation(() => true),
      ];
      let sql: ReturnType<typeof connect> | undefined;
      try {
        sql = connect(url);
        await sql.begin(async (tx) => {
          await tx.unsafe(RAISED);
        });
        await sql.end();
        sql = undefined;
        await new Promise((resolve) => setTimeout(resolve, 20));
        for (const method of printed) expect(method).not.toHaveBeenCalled();
      } finally {
        for (const method of printed) method.mockRestore();
        await sql?.end();
      }
    });
  }
});
