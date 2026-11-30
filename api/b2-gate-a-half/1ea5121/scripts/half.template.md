---
title: "Gate A: the api lane's half"
---

Branch `api/b2-gate-a-half` at `{{SHA}}`, `ci` run [{{CI_RUN}}](https://github.com/beurni2/tadayo/actions/runs/{{CI_RUN}}). Gate A is a joint gate: this is the api lane's half, and the lane that finishes second puts both halves in one PDF under `gates/` on `evidence` (`docs/MILESTONES.md`, "Lanes", "Joint gates"). The plan is `docs/plans/api-b2-gate-a-half.md`.

# 1. What Gate A asks of the api lane

| Check | Whose | Where it stands |
|---|---|---|
| Two accounts form a club through an invitation link, approve the same roster, confirm their days, and see the same next dates | Both: the routes are the api lane's (B1, B2, merged); the screens and the run on your phone are the ios lane's | Your run on `dev` with the ios lane's build |
| A third person needs everyone's approval | Both, as above | The same run |
| Home counts down to the next person's exact date | Both: `getHome`'s `server_now` and `next` (api), the countdown (ios) | The same run |
| The dev clock moves a day open and shut with workers stopped | api | Spike S5 did it for B0's day choice (run 43861061798, 2026-11-16). For Gate A it runs again just before the gate, with B2's Home, once spikes S1 and S2 no longer need the worker (section 5) |
| The report holds the zone and DST table, and the privacy-matrix report for club routes | api | This half: sections 2 and 3 |
| The reports of spikes S1, S2 and S4, with the measured times | Both | After your phone runs; not in this half |

# 2. The zone and DST table

A club's day opens at 7 AM and closes at 1 AM the next morning, in the club's own time zone, even on the nights the clocks change (spec 05, T2, ADR-008). Each instant is worked out on its own from the date and the zone, never as "7 AM plus 18 hours": a day can last 17 or 19 hours. When 1 AM doesn't exist (the clocks jump over it), the day closes at the jump; when 1 AM happens twice, it closes at the first.

The 23 rows are ADR-008's six zones, on the days each side of their 2026 clock changes. Each row passed in two or three places in the run above:

- **The time module** (`packages/domain/src/time/civil.test.ts`): the two instants for the date and zone.
- **The made day and Home** (`tests/src/db/zone-days.test.ts`, new in this half): in each zone, a club of six whose first days were opened and confirmed through the product's own commands; the worker's `makeDays` wrote the days into Postgres; each day was read back with exactly the row's two instants; and Home, what the app asks for, was read a microsecond before 7 AM (waiting for that day), at 7 AM (the day), a microsecond before 1 AM (still the day) and at 1 AM (waiting for the next Monday-to-Saturday date's day), for the star and for another member. Every day the worker made, the table's 23 and the others, is its weekday's one star's, one a date, and none on a Sunday.
- **The day choice** (`tests/src/db/home-days.test.ts`): Home's choice of the open and next day on rows that test writes itself, for every row but New York's four, which it checks on a November week of its own (so those four pass in two places).

The table's local times are read back from the instants with Python's own zone data. The script that printed it also works out each day's 7 AM and 1 AM again from the date and the zone alone, independently of the time module, and its last line says whether every row agrees.

{{ZONE_TABLE}}

**Three planted mistakes**, each run against the new test and then removed: a day closed at its 7 AM plus 18 hours (Santiago's test fails: 4 April lasts 19 hours, 5 September 17); the later of the two 1 AMs on a night the clocks go back (London's, New York's and Troll's fail); and the worker making every club's days in New York's time zone, whatever the club's own (the five other zones fail). With that last mistake, every other suite `ci` runs on the backend still passes: the other database tests, the privacy suite and every package's unit tests. The new test is what holds the calendar to the club's own zone. The three ran in one run, on this commit's test and product files; the script and its log are beside this report, and the script that made this report checks the log says so, the commit included. Two earlier runs of the New York mistake against every suite are beside it too: in the first, one privacy test failed, and nine that read what it leaves failed after it, with no message kept, though that test never reaches the changed function; the second passed every suite, as this run did.

# 3. The privacy-matrix report for the club routes

The privacy matrix (`tests/src/privacy/matrix.test.ts`) asks every built route as each of 13 roles, in each of 10 states of a drop (active, withdrawn, removed by moderation, held, its day suspended, its club suspended, its day cancelled, its author's account being deleted, its star gone before the reveal, its star's account deletion asked before the reveal) and each of four phases of the day (collecting, a microsecond before 7 AM; open, at 7 AM; past, at 1 AM; and a year on). Every cell runs the same steps: the request as the role, held to the route's row in `tests/src/privacy/rows.ts`; the same request with guessed and malformed ids; in the collecting phase, the same request with a manipulated clock (`now`, `at`, `server_now`, `reveal`, `preview` and the like in the query, a `Date` and an `X-Client-Time` a day later), which must answer exactly as the plain request; and the leak scanner over every answer. One role runs in three phases, not four: the author blocking Cleo as the day opened (FQ88) exists only from the reveal, so its cells are open, past and a year on (2,700 cells where the others have 3,600), and the manipulated clock, which runs in the collecting phase, doesn't reach it. Callers without a session are asked every route too. The API's log is held to one line per request, with no content, kept-back value or token in it.

The counts below are what the matrix's run asked of each route, read from the request lines of the API's log in the same run.

getHome's six 500s are the matrix's test "Home while a drop of the open day has a comment": each role that may see the commented drop, once with the comment on a photo and once on a video link, gets the server's empty 500 that getHome's row holds it to until B6 builds the replies on Home's page (the outside audit's A4). Every other role gets its own page or the neutral not-found, so the refusal tells nobody a drop they can't see has a comment. They are the run's only 5xx answers, on any route.

{{CLUB_ROUTES}}

# 4. B2's acceptance tests

| Test | Status | Where |
|---|---|---|
| Q01: two and three members get two days each, four to six one | Built, with one departure | Spec 05's table in `propose.ts`; the week proposed again at three to four and four to three while the first days are open; the days made for clubs of two and three. **Departure:** after the first days have applied, a leave leaves everyone their days (FQ125's answer; FQ131's default), so four becoming three keep one day each, where spec 05 says two |
| Q02: one star a day; no Sunday | Built | The proposed week has six weekdays, never Sunday; the generator owes no Sunday; the database refuses a Sunday day and a second day on a date; in each of the six zones, the new test finds every made day its weekday's one star's, one a date, and none on a Sunday |
| Q03: the club's zone opens 7 AM and closes 1 AM, through clock changes and midnight travel | Built | Section 2. The travel half, a member away from the club's zone reading the same instant, is the ios lane's (`LocalOpeningTests`, `PersonRowTests` `testTravellingReadsThePhonesZoneThenTheClubs`) |
| Q04: a roster threshold change keeps submitted days | Built as you chose (ADR-036, "Free a day now"), a departure | From three to four, this week's announced days stay as announced, and each of the three's second days from the next Monday on is cancelled, anything added to it staying hidden with its authors. Spec 05's "a future boundary with no submitted occurrence affected" isn't what was built for those days |
| Q09: a changed device clock reveals nothing | The step is built; the row stays planned until B3 | The manipulated-clock step runs on every built route, the club routes among them, in every cell's collecting phase, and passed (section 3). The routes that answer a drop's photos and videos come in B3 and go through it then |
| Q10: two last-slot adds at once make at most six and two links | Built | The reservations' race tests on Postgres, and a photo's commit. A video link's commit comes in B4 and runs it again |
| Q12: a retry after the cutoff returns the first drop | Built | The reservation's and a photo's commit's tests. A video link's commit comes in B4 with the same receipt |
| Q18: Home is the day until 1 AM, then the next countdown, with no worker | Built (the API's half) | Home and the day choice read only the rows and the server's clock (`home.test.ts`, `days-without-workers.test.ts`, and section 2's edges); the live check with the worker stopped is section 5's. The day's screens (R01) and the feed (B5) come later |
| ND01, ND02: the star's six, a friend's two photos and one link | Built (the API's half) | The allowance by role, in one transaction, under concurrent requests |
| ND04: each allowance belongs to one club, interval and day | Tested | The allowance's database tests |

# 5. Not in this half

- **The dev clock moving a day open and shut with workers stopped**, on `dev` with B2's Home. It needs the worker stopped, which spikes S1 and S2 need running, so it runs once they are done, just before the gate: `dev` claimed, the worker stopped (`ops` `worker-scale --to stopped`), the dev clock moved to a minute before a made day's 7 AM, then Home read at the reveal and at the close, by your account in the app (your own check), and the worker started again if anything still needs it.
- **Spikes S1, S2 and S4**: their reports follow your phone runs.
- **The PDF of both halves**: the lane that finishes second makes it.

# 6. How to check this half

Beside this report on `evidence`: `zone_table.py` and `club_routes.py` (with `club_rows.ts`), which printed sections 2 and 3 from the commit and the run's logs; the two job logs they read; and `breakages.py` with its logs, the three planted mistakes. Each script says at its top how to run it.
