/// <reference lib="esnext.temporal" />
// The tests' clock (TECH-DESIGN section 8), and the zone table the tests hold the calendar to, at
// `@tadayo/domain/testing`, never the package's main entry: a fake clock set ahead would reveal every
// drop early wherever it ran, and one standing still would reveal none. The one-clock scan
// (./one-clock.test.ts) fails if product code names it.

import { requireReadCommitted, type Clock, type ClockSql, type ServerNow } from "./clock.ts";
import { wholeMicroseconds } from "./instant.ts";

export interface FakeClock extends Clock {
  set(instant: Temporal.Instant): void;
  advance(duration: Temporal.DurationLike): void;
}

/**
 * A clock that stands still until told to move and keeps Postgres's precision. Its one query asks
 * the transaction it's given for its isolation, and it refuses anything but READ COMMITTED, as the
 * real clocks do, so a command tested with it meets the same rule. Only a test passes it in; no
 * configuration can select it.
 */
export function fakeClock(start: Temporal.Instant | string): FakeClock {
  let now = wholeMicroseconds(Temporal.Instant.from(start), "the fake clock's time");
  return {
    async sample(tx: ClockSql) {
      const rows = await tx`SELECT pg_catalog.current_setting('transaction_isolation') AS isolation`;
      requireReadCommitted(rows[0]?.["isolation"]);
      return now as ServerNow;
    },
    set(instant) {
      now = wholeMicroseconds(instant, "the fake clock's time");
    },
    advance(duration) {
      now = wholeMicroseconds(now.add(duration), "the fake clock's time");
    },
  };
}

/**
 * ADR-008's six zones, the days each side of their 2026 transitions (all past, so a later tzdata release can't move
 * them), each 7 AM and 1 AM in the zone, and how long the day lasts. The time module's test holds `dayInstants` to it
 * (./civil.test.ts), and the calendar's on Postgres the days `makeDays` writes and Home's choice of them
 * (tests/src/db/zone-days.test.ts); spike S5's report and Gate A's print it.
 */
export const ZONE_TABLE: readonly (readonly [
  zone: string,
  localDate: string,
  revealAt: string,
  closeAt: string,
  hours: number,
])[] = [
  // London: the clocks go forward at 01:00 on 29 March (01:00 is missing) and back at 02:00 on 25
  // October (01:00 happens twice), each the night of a Saturday's day.
  ["Europe/London", "2026-03-27", "2026-03-27T07:00:00Z", "2026-03-28T01:00:00Z", 18],
  ["Europe/London", "2026-03-28", "2026-03-28T07:00:00Z", "2026-03-29T01:00:00Z", 18],
  ["Europe/London", "2026-03-30", "2026-03-30T06:00:00Z", "2026-03-31T00:00:00Z", 18],
  ["Europe/London", "2026-10-24", "2026-10-24T06:00:00Z", "2026-10-25T00:00:00Z", 18],
  ["Europe/London", "2026-10-26", "2026-10-26T07:00:00Z", "2026-10-27T01:00:00Z", 18],
  // New York changes at 02:00: 01:00 happens twice on 1 November.
  ["America/New_York", "2026-03-07", "2026-03-07T12:00:00Z", "2026-03-08T06:00:00Z", 18],
  ["America/New_York", "2026-03-09", "2026-03-09T11:00:00Z", "2026-03-10T05:00:00Z", 18],
  ["America/New_York", "2026-10-31", "2026-10-31T11:00:00Z", "2026-11-01T05:00:00Z", 18],
  ["America/New_York", "2026-11-02", "2026-11-02T12:00:00Z", "2026-11-03T06:00:00Z", 18],
  // Lord Howe moves by 30 minutes, at 02:00, so its instants fall on the half hour.
  ["Australia/Lord_Howe", "2026-04-04", "2026-04-03T20:00:00Z", "2026-04-04T14:00:00Z", 18],
  ["Australia/Lord_Howe", "2026-04-06", "2026-04-05T20:30:00Z", "2026-04-06T14:30:00Z", 18],
  ["Australia/Lord_Howe", "2026-10-03", "2026-10-02T20:30:00Z", "2026-10-03T14:30:00Z", 18],
  ["Australia/Lord_Howe", "2026-10-05", "2026-10-04T20:00:00Z", "2026-10-05T14:00:00Z", 18],
  // Troll moves by two hours at 01:00 UTC: 01:00 and 02:00 are missing on 29 March and happen
  // twice on 25 October.
  ["Antarctica/Troll", "2026-03-28", "2026-03-28T07:00:00Z", "2026-03-29T01:00:00Z", 18],
  ["Antarctica/Troll", "2026-03-30", "2026-03-30T05:00:00Z", "2026-03-30T23:00:00Z", 18],
  ["Antarctica/Troll", "2026-10-24", "2026-10-24T05:00:00Z", "2026-10-24T23:00:00Z", 18],
  ["Antarctica/Troll", "2026-10-26", "2026-10-26T07:00:00Z", "2026-10-27T01:00:00Z", 18],
  // Santiago changes at midnight, between a Saturday's 7 AM and 1 AM: that day lasts 19 hours in
  // April and 17 in September, so no fixed duration gives close_at.
  ["America/Santiago", "2026-04-04", "2026-04-04T10:00:00Z", "2026-04-05T05:00:00Z", 19],
  ["America/Santiago", "2026-04-06", "2026-04-06T11:00:00Z", "2026-04-07T05:00:00Z", 18],
  ["America/Santiago", "2026-09-05", "2026-09-05T11:00:00Z", "2026-09-06T04:00:00Z", 17],
  ["America/Santiago", "2026-09-07", "2026-09-07T10:00:00Z", "2026-09-08T04:00:00Z", 18],
  // Ouagadougou keeps UTC all year.
  ["Africa/Ouagadougou", "2026-03-28", "2026-03-28T07:00:00Z", "2026-03-29T01:00:00Z", 18],
  ["Africa/Ouagadougou", "2026-10-24", "2026-10-24T07:00:00Z", "2026-10-25T01:00:00Z", 18],
];
