23 rows, in 6 zones.

| Zone | Day | 7 AM there | as UTC | 1 AM there | as UTC | Hours | Time module | Made on Postgres, Home at its edges | Day choice on Postgres |
|---|---|---|---|---|---|---|---|---|---|
| Europe/London | Fri 27 Mar 2026 | Fri 27 Mar, 07:00 (UTC) | 2026-03-27T07:00:00Z | Sat 28 Mar, 01:00 (UTC) | 2026-03-28T01:00:00Z | 18 | passed | passed | passed |
| Europe/London | Sat 28 Mar 2026 | Sat 28 Mar, 07:00 (UTC) | 2026-03-28T07:00:00Z | Sun 29 Mar, 02:00 (UTC+01:00) (1 AM doesn't exist that night: it closes when the clocks jump) | 2026-03-29T01:00:00Z | 18 | passed | passed | passed |
| Europe/London | Mon 30 Mar 2026 | Mon 30 Mar, 07:00 (UTC+01:00) | 2026-03-30T06:00:00Z | Tue 31 Mar, 01:00 (UTC+01:00) | 2026-03-31T00:00:00Z | 18 | passed | passed | passed |
| Europe/London | Sat 24 Oct 2026 | Sat 24 Oct, 07:00 (UTC+01:00) | 2026-10-24T06:00:00Z | Sun 25 Oct, 01:00 (UTC+01:00) (1 AM happens twice that night: it closes at the first) | 2026-10-25T00:00:00Z | 18 | passed | passed | passed |
| Europe/London | Mon 26 Oct 2026 | Mon 26 Oct, 07:00 (UTC) | 2026-10-26T07:00:00Z | Tue 27 Oct, 01:00 (UTC) | 2026-10-27T01:00:00Z | 18 | passed | passed | passed |
| America/New_York | Sat 07 Mar 2026 | Sat 07 Mar, 07:00 (UTC-05:00) | 2026-03-07T12:00:00Z | Sun 08 Mar, 01:00 (UTC-05:00) | 2026-03-08T06:00:00Z | 18 | passed | passed | not one of its dates |
| America/New_York | Mon 09 Mar 2026 | Mon 09 Mar, 07:00 (UTC-04:00) | 2026-03-09T11:00:00Z | Tue 10 Mar, 01:00 (UTC-04:00) | 2026-03-10T05:00:00Z | 18 | passed | passed | not one of its dates |
| America/New_York | Sat 31 Oct 2026 | Sat 31 Oct, 07:00 (UTC-04:00) | 2026-10-31T11:00:00Z | Sun 01 Nov, 01:00 (UTC-04:00) (1 AM happens twice that night: it closes at the first) | 2026-11-01T05:00:00Z | 18 | passed | passed | not one of its dates |
| America/New_York | Mon 02 Nov 2026 | Mon 02 Nov, 07:00 (UTC-05:00) | 2026-11-02T12:00:00Z | Tue 03 Nov, 01:00 (UTC-05:00) | 2026-11-03T06:00:00Z | 18 | passed | passed | not one of its dates |
| Australia/Lord_Howe | Sat 04 Apr 2026 | Sat 04 Apr, 07:00 (UTC+11:00) | 2026-04-03T20:00:00Z | Sun 05 Apr, 01:00 (UTC+11:00) | 2026-04-04T14:00:00Z | 18 | passed | passed | passed |
| Australia/Lord_Howe | Mon 06 Apr 2026 | Mon 06 Apr, 07:00 (UTC+10:30) | 2026-04-05T20:30:00Z | Tue 07 Apr, 01:00 (UTC+10:30) | 2026-04-06T14:30:00Z | 18 | passed | passed | passed |
| Australia/Lord_Howe | Sat 03 Oct 2026 | Sat 03 Oct, 07:00 (UTC+10:30) | 2026-10-02T20:30:00Z | Sun 04 Oct, 01:00 (UTC+10:30) | 2026-10-03T14:30:00Z | 18 | passed | passed | passed |
| Australia/Lord_Howe | Mon 05 Oct 2026 | Mon 05 Oct, 07:00 (UTC+11:00) | 2026-10-04T20:00:00Z | Tue 06 Oct, 01:00 (UTC+11:00) | 2026-10-05T14:00:00Z | 18 | passed | passed | passed |
| Antarctica/Troll | Sat 28 Mar 2026 | Sat 28 Mar, 07:00 (UTC) | 2026-03-28T07:00:00Z | Sun 29 Mar, 03:00 (UTC+02:00) (1 AM doesn't exist that night: it closes when the clocks jump) | 2026-03-29T01:00:00Z | 18 | passed | passed | passed |
| Antarctica/Troll | Mon 30 Mar 2026 | Mon 30 Mar, 07:00 (UTC+02:00) | 2026-03-30T05:00:00Z | Tue 31 Mar, 01:00 (UTC+02:00) | 2026-03-30T23:00:00Z | 18 | passed | passed | passed |
| Antarctica/Troll | Sat 24 Oct 2026 | Sat 24 Oct, 07:00 (UTC+02:00) | 2026-10-24T05:00:00Z | Sun 25 Oct, 01:00 (UTC+02:00) (1 AM happens twice that night: it closes at the first) | 2026-10-24T23:00:00Z | 18 | passed | passed | passed |
| Antarctica/Troll | Mon 26 Oct 2026 | Mon 26 Oct, 07:00 (UTC) | 2026-10-26T07:00:00Z | Tue 27 Oct, 01:00 (UTC) | 2026-10-27T01:00:00Z | 18 | passed | passed | passed |
| America/Santiago | Sat 04 Apr 2026 | Sat 04 Apr, 07:00 (UTC-03:00) | 2026-04-04T10:00:00Z | Sun 05 Apr, 01:00 (UTC-04:00) | 2026-04-05T05:00:00Z | 19 | passed | passed | passed |
| America/Santiago | Mon 06 Apr 2026 | Mon 06 Apr, 07:00 (UTC-04:00) | 2026-04-06T11:00:00Z | Tue 07 Apr, 01:00 (UTC-04:00) | 2026-04-07T05:00:00Z | 18 | passed | passed | passed |
| America/Santiago | Sat 05 Sep 2026 | Sat 05 Sep, 07:00 (UTC-04:00) | 2026-09-05T11:00:00Z | Sun 06 Sep, 01:00 (UTC-03:00) | 2026-09-06T04:00:00Z | 17 | passed | passed | passed |
| America/Santiago | Mon 07 Sep 2026 | Mon 07 Sep, 07:00 (UTC-03:00) | 2026-09-07T10:00:00Z | Tue 08 Sep, 01:00 (UTC-03:00) | 2026-09-08T04:00:00Z | 18 | passed | passed | passed |
| Africa/Ouagadougou | Sat 28 Mar 2026 | Sat 28 Mar, 07:00 (UTC) | 2026-03-28T07:00:00Z | Sun 29 Mar, 01:00 (UTC) | 2026-03-29T01:00:00Z | 18 | passed | passed | passed |
| Africa/Ouagadougou | Sat 24 Oct 2026 | Sat 24 Oct, 07:00 (UTC) | 2026-10-24T07:00:00Z | Sun 25 Oct, 01:00 (UTC) | 2026-10-25T01:00:00Z | 18 | passed | passed | passed |

- The time module, `packages/domain/src/time/civil.test.ts` (every row): passed, all 61 tests.
- The day made by `makeDays` and Home at its edges, `tests/src/db/zone-days.test.ts` (every row): passed, all 7 tests.
- The day choice on rows it writes, `tests/src/db/home-days.test.ts` (the rows not marked otherwise): passed, all 20 tests.
- Python's zone data, from each row's date and zone alone, gives the row's own 7 AM and 1 AM and its hours, for every row: yes.
