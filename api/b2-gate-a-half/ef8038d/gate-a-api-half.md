---
title: "Gate A: the api lane's half"
---

Branch `api/b2-gate-a-half` at `ef8038d`, `ci` run [46446699057](https://github.com/beurni2/tadayo/actions/runs/46446699057). Gate A is a joint gate: this is the api lane's half, and the lane that finishes second puts both halves in one PDF under `gates/` on `evidence` (`docs/MILESTONES.md`, "Lanes", "Joint gates"). The plan is `docs/plans/api-b2-gate-a-half.md`.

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

The 23 rows are ADR-008's six zones, on the days each side of their 2026 clock changes. Each row passed three ways in the run above:

- **The time module** (`packages/domain/src/time/civil.test.ts`): the two instants for the date and zone.
- **The made day and Home** (`tests/src/db/zone-days.test.ts`, new in this half): in each zone, a club of six whose first days were opened and confirmed through the product's own commands; the worker's `makeDays` wrote the days into Postgres; each day was read back with exactly the row's two instants and its weekday's star; and Home, what the app asks for, was read a microsecond before 7 AM (waiting for that day), at 7 AM (the day), a microsecond before 1 AM (still the day) and at 1 AM (waiting for the next day), for the star and for another member.
- **The day choice** (`tests/src/db/home-days.test.ts`): Home's choice of the open and next day on rows that test writes itself, for every row but New York's, which it checks on November dates.

The table's local times are read back from the instants with Python's own zone data, independently of the time module.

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
- Python's zone data agrees with every row's 7 AM and length: yes.

**Three planted mistakes**, each run against the new test and then removed: a day closed at its 7 AM plus 18 hours (Santiago's test fails: 4 April lasts 19 hours, 5 September 17); the later of the two 1 AMs on a night the clocks go back (London's, New York's and Troll's fail); and the worker making every club's days in New York's time zone, whatever the club's own (the five other zones fail). With that last mistake every other database test and the domain's unit tests still pass: the new test is what holds the calendar to the club's own zone. The script and its log are beside this report.

# 3. The privacy-matrix report for the club routes

The privacy matrix (`tests/src/privacy/matrix.test.ts`) asks every built route as each of 13 roles, in each of 10 states of a drop (active, withdrawn, removed by moderation, held, its day suspended, its club suspended, its day cancelled, its author's account being deleted, its star gone before the reveal, its star's account deletion asked before the reveal) and each of four phases of the day (collecting, a microsecond before 7 AM; open, at 7 AM; past, at 1 AM; and a year on). Every cell runs the same steps: the request as the role, held to the route's row in `tests/src/privacy/rows.ts`; the same request with guessed and malformed ids; in the collecting phase, the same request with a manipulated clock (`now`, `at`, `server_now`, `reveal`, `preview` and the like in the query, a `Date` and an `X-Client-Time` a day later), which must answer exactly as the plain request; and the leak scanner over every answer. Callers without a session are asked every route too. The API's log is held to one line per request, with no content, kept-back value or token in it.

The counts below are what the matrix's run asked of each route, read from the request lines of the API's log in the same run.

getHome's six 500s are the matrix's test "Home while a drop of the open day has a comment": each role that may see the commented drop, once with the comment on a photo and once on a video link, gets the server's empty 500 that getHome's row holds it to until B6 builds the replies on Home's page (the outside audit's A4). Every other role gets its own page or the neutral not-found, so the refusal tells nobody a drop they can't see has a comment. They are the run's only 5xx answers, on any route.

### The club routes in the matrix's run

| Route | Stage | Asked | Answered (status: times) |
|---|---|---|---|
| `listClubs` | B1 | 3,625 | 200: 2,425, 401: 1,000, 403: 200 |
| `createClub` | B1 | 8,800 | 201: 864, 400: 5,446, 401: 1,528, 403: 530, 409: 432 |
| `getClub` | B1 | 9,445 | 200: 2,160, 401: 2,820, 403: 440, 404: 4,025 |
| `getRosterRevision` | B1 | 11,315 | 200: 2,635, 401: 2,820, 403: 440, 404: 5,420 |
| `proposeRoster` | B1 | 11,852 | 201: 464, 400: 1,728, 401: 3,192, 403: 680, 404: 4,279, 409: 1,509 |
| `createInvitation` | B1 | 8,921 | 201: 695, 401: 2,808, 403: 440, 404: 4,978 |
| `revokeInvitation` | B1 | 8,688 | 200: 462, 401: 2,808, 403: 580, 404: 4,838 |
| `removeCandidate` | B1 | 9,186 | 200: 478, 401: 2,856, 403: 480, 404: 5,372 |
| `approveRoster` | B1 | 8,674 | 200: 679, 401: 2,808, 403: 440, 404: 4,382, 409: 365 |
| `declineRoster` | B1 | 8,220 | 200: 450, 401: 2,808, 403: 440, 404: 4,382, 409: 140 |
| `previewInvitationWeb` | B1 | 5,112 | 200: 450, 404: 4,662; its browser preflight: 204: 1,530 |
| `previewInvitation` | B1 | 5,058 | 200: 1,815, 401: 1,000, 403: 200, 404: 2,043 |
| `acceptInvitation` | B1 | 4,771 | 200: 681, 401: 1,000, 403: 200, 404: 2,440, 409: 450 |
| `leaveClub` | B1 | 8,092 | 200: 122, 400: 1,990, 401: 2,832, 403: 440, 404: 2,708 |
| `getSchedule` | B2 | 8,434 | 200: 1,295, 401: 2,870, 403: 470, 404: 3,799 |
| `chooseScheduleDays` | B2 | 12,495 | 200: 291, 400: 1,296, 401: 3,252, 403: 1,629, 404: 5,868, 409: 159 |
| `confirmScheduleDays` | B2 | 10,596 | 200: 19, 400: 1,296, 401: 3,074, 403: 1,505, 404: 4,698, 409: 4 |
| `listMembers` | B2 | 8,862 | 200: 1,730, 401: 2,868, 403: 470, 404: 3,794 |
| `getHome` | B2 | 7,922 | 200: 1,185, 401: 2,820, 403: 440, 404: 3,471, 500: 6 |

The 19 club routes were asked 160,068 times in the run.

### What each club route is held to (`tests/src/privacy/rows.ts`)

- **`listClubs`**: 200 with the viewer's active clubs and accepted invitations, in every state and phase (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`createClub`**: each body of club.ts's table answered as it says: INVALID_REQUEST to what the contract refuses, 201 with the new club as its creator reads it, the same bytes to its retry under the same key, and IDEMPOTENCY_CONFLICT to another body under that key, to any account the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`getClub`**: 200 with the club's ClubDetail as club.ts's clubFor makes it from the world's rows, to an account with an active interval in a club that isn't suspended: its state, its active members counted, its two days, the roster's version, whether another person can be proposed and the open revision's id, and no other field; the neutral NOT_FOUND to every other role the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`getRosterRevision`**: 200 with the RosterRevision as roster.ts's revisionFor makes it from the world's rows, to an account with an active interval in a club that isn't suspended whose interval the revision lists (FQ119): its members, its candidates by their labels, the viewer's own decision, and a candidate's link only for the member who proposed that candidate, and no other field; the neutral NOT_FOUND to every other role the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`proposeRoster`**: each body of roster.ts's table answered as its proposalOutcome says from the world's rows: INVALID_REQUEST to what the contract refuses, then the neutral NOT_FOUND to anyone who isn't a member, VERSION_CONFLICT with the club's version, CLUB_FULL, or 201 with the new revision as its proposer reads it, the same bytes to its retry and IDEMPOTENCY_CONFLICT to another body under its key (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`createInvitation`**: INVALID_REQUEST to what the contract refuses; 201 with the link, its token once in the url's fragment, to the member who proposed the candidate, and the same answer without the url to its retry; NOT_ALLOWED to that member once an account accepted with the latest link; the neutral NOT_FOUND to everyone else (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`revokeInvitation`**: 200 with the RevokedInvitation to the member who proposed the link's candidate, each time; NOT_ALLOWED to that member once an account accepted with the link; the neutral NOT_FOUND to everyone else (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`removeCandidate`**: 200 with the RemovedCandidate to the member who proposed the candidate while the candidate hasn't joined, each time, ended already or not; the neutral NOT_FOUND to everyone else, for a candidate who has joined and for an id nobody has (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`approveRoster`**: INVALID_REQUEST to what the contract refuses; the neutral NOT_FOUND to anyone who can't read the revision (FQ119); ROSTER_CHANGED with the newest revision's id once a newer one replaced it; VERSION_CONFLICT with the revision's version; then 200 with the RosterRevision as the caller reads it after their own decision, taken once on an open revision, or as it stands when there is nothing to decide; the same bytes to a retry (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`declineRoster`**: INVALID_REQUEST to what the contract refuses; the neutral NOT_FOUND to anyone who can't read the revision (FQ119); ROSTER_CHANGED with the newest revision's id once a newer one replaced it; VERSION_CONFLICT with the revision's version; then 200 with the RosterRevision as the caller reads it after their own decision, taken once on an open revision, or as it stands when there is nothing to decide; the same bytes to a retry (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`previewInvitationWeb`**: INVALID_REQUEST to what the contract refuses; 200 with the inviter's name, and nothing else, for the token of a link nobody has used, not revoked, replaced or expired, whose candidate is still open in a club that isn't suspended; the neutral NOT_FOUND for every other token, to every caller: the route is public, so the gate reads no session for it
- **`previewInvitation`**: INVALID_REQUEST to what the contract refuses; 200 with the InvitationPreview as invitation.ts's previewFor makes it from the world's rows for the token's link and the caller: joined to a member of its club, did_not_go_ahead to the account that accepted with it, expired, full, or the open revision's exact roster by names as open, changed or waiting; the neutral NOT_FOUND for a token that names nothing to the caller: no link, one revoked, replaced or used by another account, or a suspended club's (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`acceptInvitation`**: INVALID_REQUEST to what the contract refuses; then as invitation.ts's acceptOutcome says from the world's rows: the neutral NOT_FOUND for a token that names nothing to the caller, to a member holding a link they didn't join with and for a revision that doesn't list the link's candidate, INVITATION_EXPIRED, ROSTER_CHANGED with the newest revision's id, VERSION_CONFLICT with the revision's version, CLUB_FULL, or 200 with the InvitationAcceptance, changed, waiting or joined; the same bytes to a retry under its key (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`leaveClub`**: INVALID_REQUEST to what the contract refuses; 200 with the LeftClub, the club's id, the server's instant in whole seconds and the caller's own choice and no other field, to an account with an active interval in a club that isn't suspended, whose interval ends at that instant with the rows leave.ts's leaveProblems asks for; the same bytes to its retry under the same key, though the caller is no longer a member; the neutral NOT_FOUND to every other role the gate lets through, and to the person who left under any other key (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`getSchedule`**: 200 with the club's Schedule as schedule.ts's weekFor makes it from the world's rows, to an account with an active interval in a club that isn't suspended: `current`, and the open proposal only when it includes that interval (FQ100), each slot naming only whom the contract gives that viewer, and in a new member's pick each day of the club's latest week whose member is still in the club as that member's confirmed day, dated only on the viewer's own (FQ125 to FQ127, FQ129 to FQ131); the neutral NOT_FOUND to every other role the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`chooseScheduleDays`**: each body of schedule.ts's table answered as its outcomeOf says from the world's rows: INVALID_REQUEST to what the contract refuses, then the neutral NOT_FOUND to anyone the proposal doesn't include, MEMBERSHIP_CHANGED, VERSION_CONFLICT, NOT_ALLOWED, or 200 with the proposal as the viewer sees it after the change; a new member's pick takes choices and confirmations of free days, and moves its version only with its state: its last confirmation applies it at the next version (T33) (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`confirmScheduleDays`**: each body of schedule.ts's table answered as its outcomeOf says from the world's rows: INVALID_REQUEST to what the contract refuses, then the neutral NOT_FOUND to anyone the proposal doesn't include, MEMBERSHIP_CHANGED, VERSION_CONFLICT, NOT_ALLOWED, or 200 with the proposal as the viewer sees it after the change; a new member's pick takes choices and confirmations of free days, and moves its version only with its state: its last confirmation applies it at the next version (T33) (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`listMembers`**: 200 with the club's Members as members.ts's membersFor makes it from the world's rows, to an account with an active interval in a club that isn't suspended: every active member with a name, the same list for each of them, in the roster's order (FQ98), each with their own next day and whether they are next, and no other field; the neutral NOT_FOUND to every other role the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)
- **`getHome`**: 200 with Home, whole, judged from the world's rows by home.ts: the mode in the contract's order, its base, `next` and the open day by account.ts's daysOf, the viewer's place in the day, the star's next day as `add_target`, the open day's page (each drop the viewer may see the media of by home.ts's own statement of T9, star first, each in commit order, in its revealed form) and its highlight rail in FQ26's order, and the recent days with D08's covers, to an account with an active interval in the club, suspended or not; the server's empty 500 where a drop of the page has a reaction or a comment, or the viewer's own favourite, which B6's page shows, or the page passes 36 drops, whose cursor is B5's (docs/plans/api-b2-home.md section 0.1); the neutral NOT_FOUND to every other role the gate lets through (the gate's one 401 to an account whose deletion has begun (T27) and to every caller without a session, the 403 PROFILE_INCOMPLETE to an account that hasn't finished its profile unless the route is beforeProfile)

### The other routes the same run asked

| Route | Asked | Answered (status: times) |
|---|---|---|
| `blockMember` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `clearReaction` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `completeUpload` | 8,080 | 202: 145, 401: 2,808, 404: 4,884, 409: 243 |
| `createComment` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `createDrop` | 11,763 | 201: 145, 400: 1,990, 401: 3,144, 403: 650, 404: 4,543, 409: 1,291 |
| `createReport` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `createReservation` | 13,230 | 201: 162, 400: 1,990, 401: 3,324, 403: 770, 404: 5,259, 409: 1,725 |
| `createUpload` | 6,237 | 201: 336, 400: 2,190, 401: 1,240, 403: 150, 404: 2,176, 409: 145 |
| `deleteAccount` | 3,190 | 401: 1,000, 404: 2,190 |
| `deleteComment` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `deleteMyAvatar` | 3,190 | 401: 1,000, 404: 2,190 |
| `getAuthorPreview` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `getClubNotificationPreferences` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `getCommentMedia` | 23,310 | 401: 8,424, 403: 1,320, 404: 13,566 |
| `getConfig` | 3,190 | 401: 1,000, 404: 2,190 |
| `getDrop` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `getDropMedia` | 31,080 | 401: 11,232, 403: 1,760, 404: 18,088 |
| `getEmbed` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `getHealth` | 3,190 | 204: 3,190 |
| `getMe` | 3,190 | 200: 2,190, 401: 1,000 |
| `getMemberAvatar` | 18,990 | 401: 3,864, 403: 1,320, 404: 13,806 |
| `getMyAvatar` | 3,190 | 401: 1,000, 404: 2,190 |
| `getNotificationPreferences` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `getOccurrence` | 26,880 | 401: 6,672, 403: 1,760, 404: 18,448 |
| `getOwnDay` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `getUpload` | 8,080 | 200: 359, 401: 2,808, 404: 4,913 |
| `hideDrop` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `listBlocks` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `listComments` | 53,760 | 401: 13,344, 403: 3,520, 404: 36,896 |
| `listFavourites` | 29,940 | 401: 6,960, 403: 2,000, 404: 20,980 |
| `listMemories` | 86,400 | 401: 16,416, 403: 6,080, 404: 63,904 |
| `listMyDrops` | 9,560 | 401: 2,288, 403: 640, 404: 6,632 |
| a request no route answered (the not-found handler) | 223,380 | 404: 223,380 |
| `previewBlock` | 18,990 | 401: 3,864, 403: 1,320, 404: 13,806 |
| `registerDevice` | 7,271 | 200: 2,239, 400: 1,990, 401: 1,336, 403: 410, 404: 1,296 |
| `releaseReservation` | 8,442 | 200: 359, 401: 2,856, 403: 470, 404: 4,757 |
| `removeDevice` | 4,210 | 204: 432, 404: 3,778 |
| `removeDrop` | 31,080 | 401: 11,232, 403: 1,760, 404: 18,088 |
| `removeFavourite` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `resolveSource` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `saveFavourite` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `searchMemories` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `sendEvents` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `setClubNotificationPreferences` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `setHighlight` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `setNotificationPreferences` | 3,190 | 401: 1,000, 403: 200, 404: 1,990 |
| `setReaction` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `setThreadNotifications` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `updateComment` | 7,770 | 401: 2,808, 403: 440, 404: 4,522 |
| `updateDrop` | 15,540 | 401: 5,616, 403: 880, 404: 9,044 |
| `updateMe` | 11,050 | 200: 854, 400: 4,238, 401: 3,808, 404: 1,266, 409: 884 |

Every request of the run: 1,055,551.

### The roles

| Role | Cells run | Answers scanned by the leak scanner | Result |
|---|---|---|---|
| author | 3,600 | 69,561 | passed |
| star | 3,600 | 69,482 | passed |
| member in the audience | 3,600 | 69,893 | passed |
| member who joined after the commit (T8) | 3,600 | 69,908 | passed |
| rejoined member, a new interval (T8) | 3,600 | 69,908 | passed |
| former member | 3,600 | 67,650 | passed |
| invited, not yet a member (T7) | 3,600 | 67,650 | passed |
| stranger from another club | 3,600 | 67,650 | passed |
| blocked: Cleo blocked the author, leaving by the block | 3,600 | 67,650 | passed |
| blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88) | 2,700 | 41,173 | passed |
| blocked: Cleo blocked the author, both still members | 3,600 | 69,893 | passed |
| deletion pending, the membership not yet ended (T27) | 3,600 | 67,530 | passed |
| signed in, profile not finished (FQ13, FQ69) | 3,600 | 67,530 | passed |

13 roles.

The same job log's own lines, as printed:

- callers without a session: 185440 answers scanned
- the API's log: 1055557 lines read twice, for 1055551 requests, against 13245 texts, 10585 kept-back values and 5957 tokens
- ✓ src/privacy/matrix.test.ts (30 tests)
- Test Files  18 passed (18)
- Tests  555 passed (555)

# 4. B2's acceptance tests

| Test | Status | Where |
|---|---|---|
| Q01: two and three members get two days each, four to six one | Built, with one departure | Spec 05's table in `propose.ts`; the week proposed again at three to four and four to three while the first days are open; the days made for clubs of two and three. **Departure:** after the first days have applied, a leave leaves everyone their days (FQ125's answer; FQ131's default), so four becoming three keep one day each, where spec 05 says two |
| Q02: one star a day; no Sunday | Built | The proposed week has six weekdays, never Sunday; the generator owes no Sunday; the database refuses a Sunday day and a second day on a date; the new test finds each made day its weekday's one star's, and none on a Sunday |
| Q03: the club's zone opens 7 AM and closes 1 AM, through clock changes | Built | Section 2 |
| Q04: a roster threshold change keeps submitted days | Built as you chose (ADR-036, "Free a day now"), a departure | From three to four, this week's announced days stay as announced, and each of the three's second days from the next Monday on is cancelled, anything added to it staying hidden with its authors. Spec 05's "a future boundary with no submitted occurrence affected" isn't what was built for those days |
| Q09: a changed device clock reveals nothing | The step is built; the row stays planned until B3 | The manipulated-clock step runs on every built route, the club routes among them, in every cell's collecting phase, and passed (section 3). The routes that answer a drop's photos and videos come in B3 and go through it then |
| Q10: two last-slot adds at once make at most six and two links | Built | The reservations' race tests on Postgres |
| Q12: a retry after the cutoff returns the first drop | Built | The idempotent commit's tests |
| Q18: Home is the day until 1 AM, then the next countdown, with no worker | Built | Home and the day choice read only the rows and the server's clock (`home.test.ts`, `days-without-workers.test.ts`, and section 2's edges); the live check with the worker stopped is section 5's |
| ND01, ND02: the star's six, a friend's two photos and one link | Built (the API's half) | The allowance by role, in one transaction, under concurrent requests |
| ND04: each allowance belongs to one club, interval and day | Tested | The allowance's database tests |

# 5. Not in this half

- **The dev clock moving a day open and shut with workers stopped**, on `dev` with B2's Home. It needs the worker stopped, which spikes S1 and S2 need running, so it runs once they are done, just before the gate: `dev` claimed, the worker stopped (`ops` `worker-scale --to stopped`), the dev clock moved to a minute before a made day's 7 AM, then Home read at the reveal and at the close, by your account in the app (your own check), and the worker started again if anything still needs it.
- **Spikes S1, S2 and S4**: their reports follow your phone runs.
- **The PDF of both halves**: the lane that finishes second makes it.

# 6. How to check this half

Beside this report on `evidence`: `zone_table.py` and `club_routes.py` (with `club_rows.ts`), which printed sections 2 and 3 from the commit and the run's logs; the two job logs they read; and `breakages.py` with its logs, the three planted mistakes. Each script says at its top how to run it.
