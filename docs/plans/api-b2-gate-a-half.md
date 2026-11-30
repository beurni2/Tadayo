# api/b2-gate-a-half: the api lane's half of Gate A's report

B2 · api lane. Gate A is a joint gate (`docs/MILESTONES.md`, "Lanes", "Joint gates"): the lane that finishes first
writes its half of the report and waits, and the lane that finishes second puts both halves in one PDF on `evidence`
under `gates/`. The founder asked the api lane to keep working at 14:13 UTC on 2026-11-30, after the lane's summary
of what Gate A still needs (its reply in the api thread at 20:22 UTC on 2026-11-29).

Sources: `docs/MILESTONES.md`, B1, B2 and "Gate A: clubs and the calendar"; ADR-008 (the six zones); T1, T2, T5, T6, T9,
T14, T27; spec 05, 06; the acceptance tests Q01 to Q04, Q09, Q10, Q12 and Q18 and the new direction's ND01, ND02 and
ND04 (B2's list in `docs/MILESTONES.md`); FQ129 to FQ131 and ADR-036 (a membership change); the reservations plan's
note that Gate A's report fills Q01, Q02 and Q04 (`docs/plans/api-b2-reservations.md`); `docs/spikes/S5-time.md` (the
zone table as B0 left it).

## 0. What Gate A asks of the api lane

Gate A's founder checks (`docs/MILESTONES.md`):

| Check | Whose | Where it stands |
|---|---|---|
| Two accounts form a club through an invitation link, approve the same roster, confirm their days, and see the same next dates | both: the routes are the api lane's (B1, B2, merged), the screens and the run on the founder's phone the ios lane's | the founder's run on `dev` with the ios lane's build (`docs/plans/ios-b2-calendar.md` section 5) |
| A third person needs everyone's approval | both, as above | the same run |
| Home counts down to the next person's exact date | both: `getHome`'s `server_now` and `next` (api), the countdown (ios) | the same run |
| The dev clock moves a day open and shut with workers stopped | api | spike S5 did it for B0's day choice (run 43861061798, 2026-11-16); for Gate A, run again just before the gate with B2's Home (section 4) |
| The report holds the zone and DST table, and the privacy-matrix report for club routes | api | this slice (sections 1 and 2) |
| The reports of spikes S1, S2 and S4, with the measured times | both | after the founder's phone runs; not this slice |

## 1. The zone and DST table

`docs/spikes/S5-time.md` printed the 23 rows of `packages/domain/src/time/civil.test.ts`' `ZONE_TABLE`: ADR-008's six
zones, the days each side of their 2026 transitions, each day's 7 AM and 1 AM resolved by the time module. That is
the time module alone. B2 put the calendar on top of it: the worker's `makeDays` writes each day's instants into
`app.occurrences`, and Home and the club list choose the open and next day from those rows and the server's clock.

1.1. **The gap.** On Postgres, the rows the day choice reads in other zones are written by the test itself, with
`dayInstants`, "as the generator will write them" (`tests/src/db/home-days.test.ts`' `zoneClub`). The generator is
held on Postgres in New York only (`tests/src/db/make-days.test.ts`), and in the other zones by pure tests
(`packages/domain/src/schedule/generate.test.ts`, "a made day's instants across a clock change"). Nothing yet runs
the product's own path end to end in every zone: the week opened and confirmed by the commands, the days written by
`makeDays`, read back, and Home chosen from them.

1.2. **The test, first.** A new `tests/src/db/zone-days.test.ts`: for each of the six zones, a club of six, so that every
weekday is somebody's, created and joined early in 2026; its first days opened and confirmed by `openFirstDays` and
`confirmScheduleDays` at the tests' fake clock; `makeDays` run at samples before each transition; then, for every
`ZONE_TABLE` row:
- the day on that date, read back from `app.occurrences`, holds exactly the row's `reveal_at` and `close_at`;
- `readHome` (what `GET /v1/clubs/{club_id}/home` answers) at the four edges, a microsecond before the reveal, the
  reveal, a microsecond before the close and the close: `waiting` for that day, then `day` with that day, then `day`,
  then `waiting` for the day of the next Monday-to-Saturday date.

And every day the worker made in the zone, the table's or not, is its weekday's one confirmed star's, one a date, and
none on a Sunday (Q02).

It runs on `main`'s code first. It is expected to pass: it adds coverage of a path, and changes no product file. Three
planted mistakes show it can fail, each run against it and the last also against every other suite: the generator
closing a day 18 hours after its reveal (wrong on a day a clock change makes 17 or 19 hours long); the generator
taking the later of the two 1 AMs on a night the clocks go back; and `makeDays` making every club's days in New York's
zone, whatever the club's own. The last is the gap of 1.1: every other suite `ci` runs on the backend passes with it
(the other database tests, the privacy suite and every package's unit tests), and only the new test fails.

1.3. **One table.** `ZONE_TABLE` moves from `civil.test.ts` to `@tadayo/domain/testing` (`packages/domain/src/time/
testing.ts`), which only tests import (its header; the one-clock scan), so the time module's test and the new
Postgres test are held to the same 23 rows.

1.4. **The report's table.** Each of the 23 rows with the club's local times and UTC, the day's length, and where it
passed: the time module (`civil.test.ts`), the made day on Postgres and Home at its edges (`zone-days.test.ts`), and,
where the row is one of its dates, the day choice's two paths (`home-days.test.ts`). Printed from the test files and
the passing tests of `ci`'s run at the branch's head, by a script kept on `evidence` beside its output (as S5's
`zone_table.py` was). The script also works out each row's 7 AM and 1 AM again from its date and zone alone, with
Python's zone data rather than the time module's Temporal (the first instant at or after 07:00 on the date, and at or
after 01:00 on the next date), and says whether every row agrees. The script that assembles the report refuses to
write it if the repository or either job log isn't at the commit it names, if a print shows a failed or missing result
(for the privacy matrix: any of the 13 roles without its cells and a passing test, totals with a failure, or a club
route never asked), if the run's 5xx answers aren't the ones section 3 explains, or if the planted mistakes' log
doesn't show what section 2 says, on that commit's test and product files.

## 2. The privacy-matrix report for club routes

2.1. **The routes.** B1's: `listClubs`, `createClub`, `getClub`, `getRosterRevision`, `proposeRoster`,
`createInvitation`, `revokeInvitation`, `removeCandidate`, `approveRoster`, `declineRoster`, `previewInvitationWeb`,
`previewInvitation`, `acceptInvitation`, `leaveClub`. B2's: `getSchedule`, `chooseScheduleDays`,
`confirmScheduleDays`, `listMembers`, `getHome`. The report also lists, apart, the other built routes the same run
asks (the account's, the reservations', the uploads', the commit, the devices', the health check), so nothing the
matrix asks is left out of view.

2.2. **What each is held to.** For each route, its row's rule in `tests/src/privacy/rows.ts` (what each role gets),
the 13 roles of `tests/src/matrix.ts` `ROLES` (the unaccepted invitee and the stranger among them, Q05), its states
of the drop and phases of the day, and the steps every cell runs (the guessed and malformed ids, the manipulated
clock, the leak scanner on every answer).

2.3. **What the run did.** The matrix holds the API's log to one line per request, each with its operation and
status (`services/api/src/logging.ts` `requestLine`), and reads it in "the API's log, at production's level". That
test now also prints, once, the requests by operation and status: how many times each route was asked in the run and
what it answered. A print, and nothing in what the test asserts changes. The report takes those counts from `ci`'s
`privacy` job log at the branch's head, with each role's test result.

## 3. B2's acceptance tests

The audit map's rows for B2's list, brought up to date where they still say planned:
- **Q01** (two and three members get two days each, four to six one): the first days by spec 05's table
  (`packages/domain/src/schedule/propose.test.ts`), the days made for clubs of two and three, the week again at three
  to four and four to three while the first days are open (`roster-change.test.ts`). Built, with one departure for
  the founder to see at the gate: after the first days have applied, a leave leaves everyone their days (FQ125's
  answer; FQ131's default), so four becoming three keep one day each, where spec 05 says two.
- **Q02** (one star per day; no Sunday): the proposed week has six weekdays, never Sunday; the generator owes no
  Sunday; the database refuses a Sunday day and a second day on a date.
- **Q04** (a roster threshold change preserves submitted occurrences): built as the founder chose (ADR-036): from
  three to four, this week's announced days stay as announced, and each of the three's second days from the next
  Monday on is cancelled, what was added for it staying hidden with its authors. Spec 05's "a future boundary with no
  submitted occurrence affected" is not what was built for those days; the founder's own answer departs from it, and
  the report says so.
- Q03, Q10, Q12, Q18, ND01 and ND02 are built, and ND04 tested; the report quotes their rows. Q09 (a manipulated
  device clock reveals nothing): the matrix's manipulation step runs on every built route, the club routes among
  them, in every cell's collecting phase, and passes; its row stays planned until B3's routes that answer a drop's
  media go through it, and the report says so.

## 4. Not in this slice

- The dev clock moving a day open and shut with workers stopped, on `dev`, with B2's Home: it needs the worker stopped,
  which spikes S1 and S2 need running, so it runs once they are done, just before the gate: `dev` claimed through the
  coordinator, `ops` `worker-scale --to stopped`, `dev-clock` to a minute before a made day's 7 AM, then Home read at
  the reveal and at the close by the founder's account in the app (the founder's own check), and the worker started
  again if anything still needs it.
- Spikes S1, S2 and S4: their reports follow the founder's phone runs.
- The PDF of both halves: the lane that finishes second makes it.

## 5. Evidence

On `evidence` under `api/b2-gate-a-half/<short-sha>/`: the scripts, the `ci` logs they read, the half as Markdown and
as a PDF the founder can open on the phone. The PR links them.

## 6. Records and review

The journal (block 1.2, and block 1.1's lines about the api lane's work: PR #168's merge and the `dev` worker's start
on the founder's yes at 20:12 UTC on 2026-11-29, neither recorded yet; the audit map's Q01 to Q04, Q18, T2 and T5 rows
and spec 05's row for generating the days; a section 3.2 entry for each commit; table 4.1's row), and
`docs/PROGRESS.md`'s api section, which guard 1 kept out of PR #168. Tests and records only, no product file: a
lower-risk PR, at most two review rounds, then the founder's card.

Round 1 (PR #170, one fresh subagent on `ef8038d`): no blocker. Its three important findings and nine nits were all
fixed in the second commit (section 3.2's entry): the report's zone check now works out the 1 AM too and stops on a
missing row; the test holds every made day, not only the table's, to its weekday's star and one day a date, and the day
Home waits for at the close to the next Monday-to-Saturday date's; the report refuses to be written over results its
logs don't show; the New York mistake was run against every suite; and the wording and records it named.

Round 2 (one fresh subagent on `a831ddb` and the report's scripts, the last round for a lower-risk PR): no blocker. Its
two important findings and five nits were all fixed in the scripts on `evidence` and the third commit's records
(section 3.2's entry): the club-routes print refuses unless every role passed with its cells, the privacy totals have
nothing failed and each club route was asked; the report counts the first run's privacy failures right (one, then
nine after it); the report's script checks the commit of the repository, both logs and the planted mistakes' tree;
the planted mistakes print the tree and the load, check the tree after each, and ran again in one run; the earlier
runs and the solo reruns are on `evidence`, labelled.
