## The club routes in the matrix's run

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

## What each club route is held to (`tests/src/privacy/rows.ts`)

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

## The other routes the same run asked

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

## The roles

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
