/// <reference lib="esnext.temporal" />
// ADR-008's six zones through B2's calendar, on Postgres as `tadayo_app` (spec 05, 06; T1, T2, T5; ADR-008; Q03,
// Q18), for Gate A's zone and DST table (docs/plans/api-b2-gate-a-half.md section 1). In each zone a club of six, so
// that every weekday is somebody's, its first days opened and confirmed by the product's own commands
// (week-world.ts); its days made by the worker's `makeDays` at the tests' fake clock, at five dates from March to
// October 2026, each before some of the table's days; and, for every row of `ZONE_TABLE`, the table the time module
// is held to:
// - the day on that date, read back from the rows, with exactly the row's 7 AM and 1 AM, for the star whose weekday
//   it is;
// - Home (`readHome`, what getHome answers) at the day's four edges, a microsecond before the reveal, the reveal, a
//   microsecond before the close and the close, to the star and to another member; at the close, Home waits for the
//   next Monday-to-Saturday date's day.
// Every day the worker made, the table's or not, is its weekday's one star's, one a date, never on a Sunday (Q02).
// home-days.test.ts holds the day choice in these zones on rows it writes itself with `dayInstants`; here the
// generator writes them, which no other Postgres test runs outside New York (make-days.test.ts).

import { makeDays, readHome, type HomeRead } from "@tadayo/domain";
import { fakeClock, ZONE_TABLE } from "@tadayo/domain/testing";
import { afterAll, describe, expect, it } from "vitest";
import { rolledBack, worldSql, type Tx, type WorldTx } from "./harness.ts";
import { confirmedWeek, type ConfirmedWeek } from "./week-world.ts";
import { checkAsAtCommit } from "./world.ts";

const db = worldSql();
afterAll(async () => {
  await db.end();
});

const plain = (tx: WorldTx) => tx as unknown as Tx;
const at = (text: string) => Temporal.Instant.from(text);
const µs = (instant: Temporal.Instant, n: number) => instant.add({ microseconds: n });

/** Made on Monday 5 January 2026, its first days opened on Monday 2 February and confirmed on the Wednesday. */
const SINCE = new Date("2026-01-05T10:00:00Z");
const WEEK = { opened: "2026-02-02T15:00:00Z", confirmed: "2026-02-04T15:00:00Z" };

/**
 * The worker's runs, each before some of the table's days: each makes every day owed from its date to four
 * whole weeks past its week (FQ115), so between them they make every date of the table in every zone, and never a
 * day at or after its own 7 AM.
 */
const RUNS = [
  "2026-03-02T00:00:00Z",
  "2026-03-20T00:00:00Z",
  "2026-08-28T00:00:00Z",
  "2026-09-25T00:00:00Z",
  "2026-10-16T00:00:00Z",
];

const ZONES = [...new Set(ZONE_TABLE.map(([zone]) => zone))];
const WEEKDAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday"] as const;

interface Day {
  id: string;
  local_date: string;
  star_interval_id: string;
  reveal_at: Temporal.Instant;
  close_at: Temporal.Instant;
  status: string;
}

/** A club of six in `zone` whose days the worker has made at each of RUNS, and those days by their dates. */
async function zoneClub(tx: WorldTx, zone: string): Promise<{ w: ConfirmedWeek; rows: Day[]; days: Map<string, Day> }> {
  const w = await confirmedWeek(tx, 6, WEEK, { timezone: zone, since: SINCE });
  for (const run of RUNS) {
    await tx.savepoint((sp) => makeDays(sp, fakeClock(run), w.club));
    await checkAsAtCommit(plain(tx));
  }
  const rows = await tx<Day[]>`
    SELECT id, local_date::text, star_interval_id, reveal_at, close_at, status
      FROM app.occurrences WHERE club_id = ${w.club} ORDER BY local_date`;
  return { w, rows, days: new Map(rows.map((row) => [row.local_date, row])) };
}

/** The member whose weekday `date` is in `w`'s week: the club of six's one star of it (Q02). */
function starOf(w: ConfirmedWeek, date: string): string {
  const weekday = WEEKDAYS[Temporal.PlainDate.from(date).dayOfWeek - 1];
  if (weekday === undefined) throw new Error(`${date} is a Sunday, nobody's day`);
  const index = w.days.findIndex((days) => days.some((day) => day === weekday));
  const member = w.members[index];
  if (member === undefined) throw new Error(`nobody's weekday is ${weekday}`);
  return member;
}

/** The Monday-to-Saturday date after `date`: the date of the next day in a club where every weekday is somebody's. */
function nextDayDate(date: string): string {
  const after = Temporal.PlainDate.from(date).add({ days: 1 });
  return (after.dayOfWeek === 7 ? after.add({ days: 1 }) : after).toString();
}

/** What Home says at `instant` for `viewer`: its mode, and the id of the day it opens or waits for. */
async function home(tx: WorldTx, viewer: string, club: string, instant: Temporal.Instant) {
  const now = await fakeClock(instant).sample(tx);
  const read: HomeRead | null = await readHome(plain(tx), viewer, club, now);
  if (read === null) return { mode: "none", day: null };
  if (read.mode === "day") return { mode: read.mode, day: read.day.occurrence.id };
  if (read.mode === "waiting") return { mode: read.mode, day: read.next.id };
  return { mode: read.mode, day: null };
}

describe("ADR-008's six zones, made by the calendar and opened by Home (T2, T5; Q03, Q18)", () => {
  it("covers every row of the zone table, in the six zones ADR-008 names", () => {
    expect(ZONE_TABLE).toHaveLength(23);
    expect([...ZONES].sort()).toEqual([
      "Africa/Ouagadougou",
      "America/New_York",
      "America/Santiago",
      "Antarctica/Troll",
      "Australia/Lord_Howe",
      "Europe/London",
    ]);
  });

  for (const zone of ZONES) {
    const rows = ZONE_TABLE.filter(([rowZone]) => rowZone === zone);
    it(`in ${zone}, makes each of the table's ${String(rows.length)} days at its 7 AM and 1 AM, and Home opens and closes it there`, async () => {
      await rolledBack(db, async (tx) => {
        const { w, rows: made, days } = await zoneClub(tx, zone);
        // One day a date, each its weekday's one star's, and none on a Sunday (Q02), for every day the worker made.
        expect(made.length, `${zone}: one day a date`).toBe(days.size);
        for (const day of made) {
          const weekday = Temporal.PlainDate.from(day.local_date).dayOfWeek;
          expect(weekday, `${zone} ${day.local_date}: not a Sunday`).not.toBe(7);
          expect(day.star_interval_id, `${zone} ${day.local_date}: its weekday's star`).toBe(starOf(w, day.local_date));
          expect(day.status, `${zone} ${day.local_date}: scheduled`).toBe("scheduled");
        }
        for (const [, date, reveal, close, hours] of rows) {
          const day = days.get(date);
          expect(day, `${zone} ${date}: a day was made`).toBeDefined();
          if (day === undefined) continue;
          expect(day.reveal_at.toString(), `${zone} ${date}: reveal_at`).toBe(reveal);
          expect(day.close_at.toString(), `${zone} ${date}: close_at`).toBe(close);
          expect(day.reveal_at.until(day.close_at).total("hours"), `${zone} ${date}: hours`).toBe(hours);

          // The next day Home waits for once this one closes: the next Monday-to-Saturday date's.
          const following = days.get(nextDayDate(date));
          expect(following, `${zone} ${date}: a day on ${nextDayDate(date)}`).toBeDefined();
          const star = w.users[w.members.indexOf(day.star_interval_id)] ?? "";
          const other = w.users.find((user) => user !== star) ?? "";
          for (const viewer of [star, other]) {
            const who = viewer === star ? "the star" : "another member";
            expect(await home(tx, viewer, w.club, µs(at(reveal), -1)), `${zone} ${date}, ${who}, before`).toEqual({
              mode: "waiting",
              day: day.id,
            });
            expect(await home(tx, viewer, w.club, at(reveal)), `${zone} ${date}, ${who}, at 7 AM`).toEqual({
              mode: "day",
              day: day.id,
            });
            expect(await home(tx, viewer, w.club, µs(at(close), -1)), `${zone} ${date}, ${who}, last`).toEqual({
              mode: "day",
              day: day.id,
            });
            expect(await home(tx, viewer, w.club, at(close)), `${zone} ${date}, ${who}, at 1 AM`).toEqual({
              mode: "waiting",
              day: following?.id,
            });
          }
        }
      });
    });
  }
});
