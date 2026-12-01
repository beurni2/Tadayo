/// <reference lib="esnext.temporal" />
// The privacy matrix over the API's app (TECH-DESIGN section 8; T9, T10, T14, T16, T27, T53, T55; Q05 to Q09),
// generated from the contract's operations: every route, as every role, in each of the matrix's ten states (the
// drop's six, a cancelled day, its author's account being deleted, and its star gone or deleting before the reveal),
// at each phase of the day by the server's clock. Each cell is checked against its row (rows.ts,
// account.ts), and every answer it gets goes through the leak scanner (scanner.ts). Then each request again
// with the client's clock and parameters moved past the reveal (T16, Q09), and with each id and cursor guessed
// or malformed (T14); and each request from callers without a session, with the cell's ids, ids that name
// nothing and another club's.
//
// The app is the real one: every request carries a token signed as Supabase signs it, checked by the real
// verifier against the project's key set and mapped by the real gate to the role's account (tokens.ts), so
// what an account's state makes of a request is the gate's, not a stand-in's (spec 23; T27, T53). The roles
// are 12: the 11 of a club's world, and an account that has signed in and finished nothing (FQ13, FQ69).
//
// Each role's world is committed, with random ids, so the app's own connection reads it as a request
// would, and every name in it ends in the world's own random suffix: its people's, its club's, its
// roster's labels and its captions, so no other world has them. Ana's Saturday holds Ben's photo, the
// drop the states act on, Ben's video link, which each state puts as it puts the photo, and Cleo's video link, so
// the day has two contributors. The scanner's facts
// come from the world's rows, never from the authorization module it tests. Nothing the sign-in token
// carries may reach an answer: the person's address, the sign-in subject of each account, and the token
// itself are values the world keeps back.
//
// Each role's test prints the cells it ran and the answers it scanned, and asserts both: the cells
// against the contract's 90 requests a world, the answers against what each step says it sends.

import { randomBytes, randomUUID } from "node:crypto";
import { BUILT_OPERATIONS, buildApp, connect, routesOf, sessions, type ApiSql } from "@tadayo/api";
import { fakeStorage, TEST_EMAIL, type FakeStorage } from "@tadayo/api/testing";
import { dayInstants, makeDays } from "@tadayo/domain";
import { fakeClock, type FakeClock } from "@tadayo/domain/testing";
import { noSafetyProvider, prepareUpload, type Prepping } from "@tadayo/worker";
import { fakeWorkerStorage, testImage, type FakeWorkerStorage } from "@tadayo/worker/testing";
import type { FastifyInstance } from "fastify";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { confirmOwnDays, foundedBy, joinAs } from "../db/club-world.ts";
import { worldSql, type Tx, type WorldTx } from "../db/harness.ts";
import {
  AT,
  checkAsAtCommit,
  commitDrop,
  named,
  newAvatar,
  newId,
  newUser,
  newWorld,
  type World,
} from "../db/world.ts";
import { INVITE_TOKENS, LATER, PHASES, REVEAL, ROLES, STATES, invite, type Phase } from "../matrix.ts";
import {
  CREATE_CLUB_NO_BODY,
  clubExpected,
  clubFor,
  clubRowsOf,
  createClubCases,
  createdClubId,
  newClubProblems,
  sameDetail,
  type ClubSeen,
} from "./club.ts";
import {
  PUBLIC,
  cellExpected,
  clubsJudge,
  daysOf,
  gateOf,
  sessionOf,
  updateMeCases,
  type Own,
  type Session,
} from "./account.ts";
import {
  BINDINGS,
  bindAll,
  bindingProblems,
  boundNames,
  freshId,
  REFUSES_COMMENTS,
  TABLES,
  type Targets,
} from "./bindings.ts";
import {
  SIGNED_OUT,
  UNAUTHENTICATED,
  NEUTRAL,
  PREFLIGHT_ROUTE,
  allowanceProblems,
  cellStep,
  guessCount,
  guessStep,
  manipulations,
  manipulationStep,
  pinnedProblems,
  preflightProblems,
  answerOf,
  render,
  routeProblems,
  sentTo,
  said,
  signedOutCount,
  signedOutStep,
  specsFor,
  type Expected,
  type Spec,
  type Step,
} from "./harness.ts";
import {
  DEVICE_NO_BODY,
  deviceRowsOf,
  registeredProblems,
  registerExpected,
  registerOutcome,
  removedProblems,
  removeExpected,
  removeOutcome,
  signInOf,
  type DeviceRequest,
} from "./device.ts";
import { INVITATION_JUDGED, acceptOutcome, freshToken, previewExpected, webPreviewExpected } from "./invitation.ts";
import {
  contributionProblems,
  contributionRowsOf,
  firstDaysJoinProblems,
  firstDaysProblems,
  LEAVE_NO_BODY,
  leaveOutcome,
  leaveProblems,
  leftExpected,
  type Choice,
  type MembershipRow,
} from "./leave.ts";
import { HEALTH_JUDGED, healthExpected } from "./health.ts";
import { homeExpected, homeFor, homeRowsOf, type HomeSeen } from "./home.ts";
import { membersExpected, type MembersSeen } from "./members.ts";
import {
  commitExpected,
  committedProblems,
  commitOutcome,
  DROP_NO_BODY,
  dropRowsOf,
  replayExpected,
  unchangedProblems,
  type CommitAsk,
  type DropWorld,
} from "./drop.ts";
import {
  adderOf,
  heldProblems,
  releasedProblems,
  releaseExpected,
  releaseOutcome,
  RESERVE_NO_BODY,
  RESERVE_TABLE,
  reserveExpected,
  reserveOutcome,
  takes,
} from "./reservation.ts";
import {
  IDEMPOTENCY_CONFLICT,
  NO_SUCH_VERSION,
  decisionOutcome,
  genericDecisionExpected,
  genericProposal,
  genericProposalExpected,
  linkOutcome,
  madeLink,
  proposalOutcome,
  proposeCases,
  replayedLink,
  revisionExpected,
  revisionFor,
  candidateRemovalExpected,
  candidateRemovalOutcome,
  revokeExpected,
  rosterWorldOf,
  sameAnswer,
  type RosterSeen,
} from "./roster.ts";
import { contractOperations, isObject, readDocument } from "./operations.ts";
import {
  completedProblems,
  completeExpected,
  completeOutcome,
  madeProblems,
  PHOTO_BODY,
  readExpected,
  replayOutcome,
  replayProblems,
  UPLOAD_NO_BODY,
  uploadExpected,
  uploadOutcome,
} from "./upload.ts";
import { NONE, ROWS, rowProblems } from "./rows.ts";
import {
  SCHEDULE_JUDGED,
  addFirstDays,
  changeProblems,
  commandExpected,
  genericBody,
  outcomeOf,
  proposalFor,
  rowsSeen,
  sameBody,
  scheduleCases,
  scheduleWorldOf,
  canonical,
  viewerIn,
  weekChangeProblems,
  weekExpected,
  type ScheduleCommand,
  type ScheduleSeen,
} from "./schedule.ts";
import {
  Needles,
  keyWords,
  scan,
  type Answer,
  type MediaClass,
  type Viewer,
  type WorldAccount,
  type WorldDay,
  type WorldDrop,
  type WorldFacts,
  type WorldInvitation,
  type WorldReservation,
  type WorldUpload,
  logProblems,
  worldTexts,
} from "./scanner.ts";
import { bearer, signing, tokenCallers, type Signing } from "./tokens.ts";

const document = readDocument();
const operations = contractOperations(document);

/** world.ts's helpers take the plain transaction; this one only adds INSTANT_TYPE. */
const plain = (tx: WorldTx) => tx as unknown as Tx;

/** The time a manipulated request claims: a day after the collecting phase's instant. */
const CLAIMED = PHASES.collecting.add({ hours: 24 });

/** The requests each world gets from the contract's operations (specsFor), pinned. */
const REQUESTS_PER_WORLD = 90;
/** What the roster's table did for each role (the role's test fills it; the last test reads it). */
const ROSTER_TABLES = new Map<
  string,
  { memberPhases: number; revisions: number; links: number; otherAnswers: number; invitations: number; alone: number }
>();
/** The states each role's viewer left the cell's club in (the role's test fills it; a later test reads it). */
const LEAVES = new Map<string, number>();
/** By role: the leaves that met an open revision in the club, which the leave carried or ended (FQ121). */
const LEAVES_MET_OPEN = new Map<string, number>();
/** By role: the leaves after which the leaver lost a revision that listed them, read until then. */
const REVISIONS_LOST = new Map<string, number>();
/** By role: the drops the leaves withdrew and the reservations they ended (leave.ts's `contributionProblems`). */
const CONTRIBUTIONS_SETTLED = new Map<string, { withdrawn: number; slotsEnded: number }>();
/** By role: the slots the reservations' table held, and those given back (the role's test fills it; a later test reads it). */
const SLOTS = new Map<string, { held: number; released: number; expired: number; consumed: number }>();
/**
 * By role: what the devices' table registered, moved from an earlier sign-in, refused, removed and found nothing
 * to remove (the role's test fills it).
 */
const DEVICES = new Map<
  string,
  { registered: number; moved: number; refused: number; removed: number; none: number }
>();
/** By role: the answers in which Cleo's lapsed slot came back as the viewer's own (the role's test fills it). */
const CLEOS_SLOT = new Map<string, number>();
/** By role: the reservations' table's requests refused at each limit of the allowance (the role's test fills it). */
const LIMITS = new Map<string, { QUOTA_FULL: number; PHOTO_LIMIT: number; EXTERNAL_LIMIT: number }>();
/**
 * By role: what the uploads' table made, retried without a URL once the bytes were in, moved to preparing,
 * refused as closed and found again (the role's test fills it).
 */
const UPLOADS = new Map<
  string,
  {
    made: number;
    unsigned: number;
    preparing: number;
    ready: number;
    closed: number;
    later: number;
    replayed: number;
    signedLater: number;
    linkSlots: number;
  }
>();
/**
 * By role: what the commit's table added, got again under a key, refused as a conflict, a duplicate, not ready or
 * closed, and answered another member asking for the viewer's upload (the role's test fills it).
 */
const DROPS = new Map<
  string,
  {
    added: number;
    replayed: number;
    conflicts: number;
    duplicates: number;
    notReady: number;
    closed: number;
    others: number;
  }
>();
/**
 * The answers the invitation's table gives someone other than the cell's viewer, for each revision: the
 * signed-out page twice, the link's holder ten times, another member three times.
 */
const INVITATION_OTHER_ANSWERS = 15;
/**
 * The answers the proposer's removal of the candidate gives another member, for each revision whose invitation's
 * table ran: their own removal, refused, and their read of the revision after it (FQ148).
 */
const REMOVAL_OTHER_ANSWERS = 2;

/** A world's own suffix, so its names are no other world's. */
const suffix = () => ` ${randomBytes(6).toString("hex")}`;

/**
 * Another club's objects, with an avatar of one of its people that is ready, and that person's sign-in
 * subject, account and profile name: the person who holds the links the invitation's table makes.
 */
type Elsewhere = Targets & { avatar: string; subject: string; account: string; name: string };

/** The token a request presented in its body, when it did (the scanner's `presented`). */
function presentedBy(spec: Spec): string | undefined {
  if (spec.body === undefined) return undefined;
  try {
    const body: unknown = JSON.parse(spec.body);
    const token = typeof body === "object" && body !== null ? (body as Record<string, unknown>)["token"] : undefined;
    return typeof token === "string" ? token : undefined;
  } catch {
    return undefined;
  }
}

/**
 * The body each generic request of the roster's and the invitation's commands carries, past the body's
 * check and changing nothing: a version no revision is at, and a token nobody made.
 */
function genericBodyFor(spec: Spec, revision: string, token: string): Spec {
  const id = spec.operation.id;
  const body =
    id === "approveRoster" || id === "declineRoster"
      ? { expected_version: NO_SUCH_VERSION }
      : id === "acceptInvitation"
        ? { token, revision_id: revision, expected_version: NO_SUCH_VERSION }
        : id === "previewInvitation" || id === "previewInvitationWeb"
          ? { token }
          : id === "removeDevice"
            ? // A secret nobody made, in the contract's form: it removes nothing, and ends only its own sign-in.
              { removal_secret: token }
            : undefined;
  return body === undefined
    ? spec
    : { ...spec, headers: { ...spec.headers, "content-type": "application/json" }, body: JSON.stringify(body) };
}

const db = worldSql();
let api: ApiSql;
let clock: FakeClock;
let app: FastifyInstance;
let keys: Signing;
let elsewhere: Elsewhere;
/**
 * The other club's author's device: its sign-in's secret and its token, registered through the app before any
 * role runs. Every role sends that secret with a token of its own and gets the neutral not-found ((a); T14).
 */
let elsewhereDevice: { secret: string; token: string };
/** The app's Storage: it signs upload URLs and holds the objects the uploads' table puts (upload.ts). */
let storage: FakeStorage;
/** The same Storage as the worker reads it: the photo's bytes at each object the uploads' table puts. */
let workerStorage: FakeWorkerStorage;
/** The photo the uploads' table puts, a JPEG `sharp` makes (@tadayo/worker/testing). */
let photo: Buffer;

/**
 * The API's log, as the matrix's app writes it at production's level (fly.toml's LOG_LEVEL, `info`), and
 * how far the scanner has read it (T52, T16; the outside audit's A14). Each step's scanner reads the lines
 * written since, against everything a log must never hold that the matrix has met so far: the text people
 * wrote and the values kept back in every world made, the text every request carried (a caption a refused
 * commit never stored), and every token a request carried or an answer gave; and holds them to one request
 * line for each request sent since, written while it was the last one sent. The last test reads every line
 * again, against all of it.
 */
const logLines: string[] = [];
/** For each line, how many requests the app had been sent when it was written (harness.ts, `sentTo`). */
const logTags: number[] = [];
let logRead = 0;
/** How many requests the app had been sent at the last read. */
let logSent = 0;
/** The answers the scanner read, each of which wrote one request line. */
let logAnswers = 0;
/** Every request id the app's own generator made: recorded as each is made (`beforeAll`). */
const madeIds = new Set<string>();
const logFacts = {
  texts: new Needles([], { cuts: true }),
  keptBack: new Needles(),
  secrets: new Needles(),
  made: madeIds,
};

/** Whether a line of the log is a request's line. */
const isRequestLine = (line: string) => {
  try {
    const entry: unknown = JSON.parse(line);
    return isObject(entry) && entry.msg === "request";
  } catch {
    return false;
  }
};

/**
 * The request lines' operations, each with how many times it answered each status, in order of name: the
 * browser's preflight under its operation's name (services/api/src/app.ts), and a line no route answered (the
 * not-found handler's) under "none".
 */
function requestsByOperation(lines: readonly string[]): Record<string, Record<string, number>> {
  const counts = new Map<string, Map<string, number>>();
  for (const line of lines) {
    if (!isRequestLine(line)) continue;
    const entry = JSON.parse(line) as { op?: unknown; preflight?: unknown; status?: unknown };
    const name =
      typeof entry.op === "string"
        ? entry.op
        : typeof entry.preflight === "string"
          ? `${entry.preflight}'s preflight`
          : "none";
    const byStatus = counts.get(name) ?? new Map<string, number>();
    byStatus.set(String(entry.status), (byStatus.get(String(entry.status)) ?? 0) + 1);
    counts.set(name, byStatus);
  }
  return Object.fromEntries(
    [...counts.entries()]
      .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
      .map(([name, byStatus]) => [name, Object.fromEntries([...byStatus.entries()].sort())]),
  );
}

/**
 * How the request lines from line `from` on fall against the requests after the `sentBefore`th: each request
 * one line, written while it was the last one sent, and no line written in another's time (the round-2
 * review: counted by step alone, a lost line and a doubled one in the same step cancelled out).
 */
function lineCounts(from: number, sentBefore: number): string[] {
  const lines = new Map<number, number>();
  // From `from` on only: each step reads its own lines, never the whole log again, which would make the
  // matrix's time grow with the square of its lines.
  for (let index = from; index < logLines.length; index += 1) {
    const line = logLines[index];
    if (line !== undefined && isRequestLine(line)) {
      const tag = logTags[index] ?? 0;
      lines.set(tag, (lines.get(tag) ?? 0) + 1);
    }
  }
  const problems: string[] = [];
  for (let request = sentBefore + 1; request <= sentTo(app); request += 1) {
    const count = lines.get(request) ?? 0;
    if (count !== 1) problems.push(`${String(count)} request lines for request ${String(request)}`);
    lines.delete(request);
  }
  for (const [request, count] of lines)
    problems.push(`${String(count)} request lines written while request ${String(request)} was the last sent`);
  return problems;
}

/**
 * The lines written since the last read, through the log's scan, and one request line for each request
 * sent since: each problem as a line, into `wrong`.
 */
function readLog(wrong: string[], where: string): void {
  for (const line of logLines.slice(logRead))
    for (const problem of logProblems(line, logFacts)) wrong.push(`${where}, the API's log: ${problem}`);
  for (const problem of lineCounts(logRead, logSent)) wrong.push(`${where}, the API's log: ${problem}`);
  logRead = logLines.length;
  logSent = sentTo(app);
}

/** Every enum value the contract names: an operation's or a state's name, which a log may hold. */
const ENUM_VALUES = new Set<string>();
(function enums(node: unknown): void {
  if (Array.isArray(node)) for (const item of node) enums(item);
  else if (isObject(node)) {
    if (Array.isArray(node.enum)) for (const value of node.enum) if (typeof value === "string") ENUM_VALUES.add(value);
    for (const child of Object.values(node)) enums(child);
  }
})(document);

/** A string of `value`'s, at any depth. */
function* stringsIn(value: unknown): Generator<string> {
  if (typeof value === "string") yield value;
  else if (Array.isArray(value)) for (const item of value) yield* stringsIn(item);
  else if (isObject(value)) for (const child of Object.values(value)) yield* stringsIn(child);
}

/**
 * The opaque values a request carries that a log may hold (T52): an id of the API's (`drp_` and 22 characters
 * of base64url: packages/domain/src/ids.ts), a UUID (an idempotency key), and a whole date or instant.
 */
const OPAQUE = [
  /^[a-z][a-z0-9]{0,15}_[A-Za-z0-9_-]{22}$/,
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i,
  /^\d{4}-\d{2}-\d{2}$/,
  /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})$/,
];

/**
 * The text `spec` carries, which no log may hold: each string of its body and query of 6 characters or more
 * but an opaque value (OPAQUE) and a value the contract enumerates (T52; the round-1 review: a caption a
 * refused commit never stored, or a search's words, are in no world; the round-2 review: an id isn't text
 * people wrote, and a caption that starts with a date is).
 */
function textsOf(spec: Spec): string[] {
  const found: string[] = [];
  const take = (value: string) => {
    if (value.length >= 6 && !ENUM_VALUES.has(value) && !OPAQUE.some((opaque) => opaque.test(value))) found.push(value);
  };
  for (const value of Object.values(spec.query)) take(value);
  if (spec.body !== undefined) {
    try {
      for (const value of stringsIn(JSON.parse(spec.body))) take(value);
    } catch {
      // A body that isn't JSON is refused before any handler reads it.
    }
  }
  return found;
}

/**
 * The tokens an answer gives, which no log may hold: each string under a key that names a token, a secret or
 * a URL, whole, and each run of 20 URL-safe characters or more inside it (an invitation link's token).
 */
function answerSecrets(answer: Answer): string[] {
  const found: string[] = [];
  let body: unknown;
  try {
    body = JSON.parse(answer.body);
  } catch {
    return found;
  }
  const walk = (value: unknown, key: string): void => {
    if (typeof value === "string") {
      if (keyWords(key).some((word) => ["token", "secret", "url"].includes(word))) {
        found.push(value);
        for (const run of value.match(/[A-Za-z0-9_-]{20,}/g) ?? []) found.push(run);
      }
    } else if (Array.isArray(value)) for (const item of value) walk(item, key);
    else if (isObject(value)) for (const [child, inner] of Object.entries(value)) walk(inner, child);
  };
  walk(body, "");
  return found;
}

/**
 * The tokens and secrets `spec` carries, which no log may hold: its credential whatever its scheme, whole and
 * after the scheme (the round-2 review: `Basic`'s too), each of 6 characters or more, and its body's.
 */
function secretsOf(spec: Spec): string[] {
  const found: string[] = [];
  const authorization = spec.headers["authorization"] ?? "";
  const credential = authorization.slice(authorization.indexOf(" ") + 1);
  for (const value of new Set([authorization, credential])) if (value.length >= 6) found.push(value);
  if (spec.body !== undefined) {
    try {
      const body: unknown = JSON.parse(spec.body);
      if (typeof body === "object" && body !== null)
        for (const key of ["token", "apns_token", "removal_secret"]) {
          const value = (body as Record<string, unknown>)[key];
          if (typeof value === "string" && value !== "") found.push(value);
        }
    } catch {
      // A body that isn't JSON carries no field of these.
    }
  }
  return found;
}

/**
 * The worker's `upload.prepare` on the upload `id`, given its event as a claim gives it, at the clock's time
 * (services/worker/src/prepare.ts): the photo's renditions stored, the upload ready with its hash and version,
 * and the event done, in one transaction. This upload's event alone: a whole pass would take every other
 * file's events of the topic too.
 */
async function prepared(id: string): Promise<Prepping> {
  const [event] = await db<
    { id: string; topic: string; payload: unknown; attempts: number; created_at: Temporal.Instant }[]
  >`
    SELECT id, topic, payload, attempts, created_at FROM app.outbox_events
     WHERE dedupe_key = ${`upload.prepare:${id}`} AND state = 'pending'`;
  if (event === undefined) throw new Error("the matrix: the upload completed has no event waiting");
  return prepareUpload(
    { sql: db, clock, storage: workerStorage, safety: noSafetyProvider, say: () => undefined },
    {
      id: event.id,
      topic: event.topic,
      payload: event.payload,
      attempts: event.attempts + 1,
      createdAt: event.created_at,
    },
  );
}

/**
 * Ben's photo "From Ben", Ben's video link "Ben's pick" and Cleo's video link "Cleo's pick" to Ana's Saturday, each
 * caption ending in the world's suffix, so no other world has it; committed at 20:00 on Friday 6 November, each with
 * its audience of Ana, Ben and Cleo, sealed. Ben's photo is Ben's highlight, pointed as it is committed, so the open
 * day's rail has an entry for whoever may see it (getHome's row, home.ts), and a state that ends the drop clears it
 * (../matrix.ts). Returns Ben's two: the photo, the drop the states act on, and the video link, which every cell's drop
 * routes name besides it and which every state puts as it puts the photo (`putInState`), so a route of one class of
 * drop can't hide behind the other's id in any role, phase or state (bindings.ts; the outside audit's A4).
 */
async function twoContributors(tx: WorldTx, w: World): Promise<{ drop: string; video: string }> {
  const drop = await commitDrop(plain(tx), w, w.ben, { caption: named(w, "From Ben"), at: AT.added });
  const video = await commitDrop(plain(tx), w, w.ben, {
    media: "external_video",
    caption: named(w, "Ben's pick"),
    at: AT.added,
  });
  await commitDrop(plain(tx), w, w.cleo, { media: "external_video", caption: named(w, "Cleo's pick"), at: AT.added });
  await tx`
    INSERT INTO app.highlights (occurrence_id, interval_id, drop_id, version, updated_at)
    VALUES (${w.day}, ${w.ben.interval}, ${drop}, 1, ${AT.added})`;
  await checkAsAtCommit(plain(tx));
  const [row] = await tx<{ authors: number }[]>`
    SELECT count(DISTINCT author_interval_id)::int AS authors FROM app.drops WHERE occurrence_id = ${w.day} AND state = 'active'`;
  if (row?.authors !== 2)
    throw new Error(`the matrix's day holds drops from ${String(row?.authors)} contributors, not two`);
  return { drop, video };
}

/**
 * Puts Ben's photo and Ben's video link in `state` alike, the photo first, so neither class of drop meets a state the
 * other doesn't (the outside audit's A4). A state of the day or the club is made once for each, which changes nothing
 * the second time. Throws unless the two end in the same state, and in a drop state that isn't active when the state
 * ends the drop itself.
 */
async function putInState(
  tx: WorldTx,
  w: World,
  state: (typeof STATES)[number],
  ben: { drop: string; video: string },
): Promise<void> {
  await state.make(tx, w, ben.drop);
  await state.make(tx, w, ben.video);
  const rows = await tx<{ state: string }[]>`
    SELECT DISTINCT state FROM app.drops WHERE id IN (${ben.drop}, ${ben.video})`;
  if (rows.length !== 1)
    throw new Error(`Ben's photo and video link are in ${String(rows.length)} drop states in "${state.name}", not one`);
  if (state.endsTheDrop && rows[0]?.state === "active") throw new Error(`"${state.name}" left Ben's drops active`);
}

/**
 * The club of each row of `where.table` whose `where.column` is `value`, reached by `where.via` (bindings.ts TABLES):
 * none when there is no such row, and a null club when a hop on the way names nothing.
 */
async function clubsOf(
  tx: WorldTx,
  where: (typeof TABLES)[string],
  value: string,
): Promise<readonly { club: string | null }[]> {
  const at = (hop: number, column: string) => tx(`t${String(hop)}.${column}`);
  let from = tx`${tx(where.table)} AS ${tx("t0")}`;
  for (const [hop, [column, table]] of where.via.entries())
    from = tx`${from} LEFT JOIN ${tx(table)} AS ${tx(`t${String(hop + 1)}`)} ON ${at(hop + 1, "id")} = ${at(hop, column)}`;
  return tx<{ club: string | null }[]>`
    SELECT ${at(where.via.length, where.club)} AS club FROM ${from} WHERE ${at(0, where.column)} = ${value}`;
}

/**
 * Throws unless every value the cell binds is a row of its binding's table whose club is the cell's (bindings.ts
 * TABLES): each binding not marked "missing", and each a built route names or acts on (`boundNames`), whose "missing"
 * one is a fresh id that names nothing. And unless `drop_id` names Ben's photo and then Ben's video link. A binding
 * that names a fresh id, an object of another kind or another club's object passes `bindingProblems` but would be
 * asked only for the neutral not-found (the outside audit's A4).
 */
async function checkBoundRows(tx: WorldTx, targets: Targets): Promise<void> {
  const names = new Set([
    ...Object.keys(BINDINGS).filter((name) => BINDINGS[name] !== "missing"),
    ...boundNames(operations, new Set(BUILT_OPERATIONS)),
  ]);
  const problems: string[] = [];
  for (const name of names) {
    const where = TABLES[name];
    if (where === undefined) throw new Error(`the binding ${name} has no table (bindings.ts TABLES)`);
    for (const value of bindAll(name, targets)) {
      const found = await clubsOf(tx, where, value);
      const club = found[0]?.club;
      if (found.length !== 1) problems.push(`${name}'s value ${value} is no row of ${where.table}`);
      else if (club === null || club === undefined)
        problems.push(`${name}'s value ${value} is a row of ${where.table} in no club`);
      else if (club !== targets.club)
        problems.push(`${name}'s value ${value} is a row of ${where.table} in another club than the cell's`);
    }
  }
  const drops = bindAll("drop_id", targets);
  const kinds = await tx<{ id: string; media_class: string; author_interval_id: string }[]>`
    SELECT id, media_class, author_interval_id FROM app.drops WHERE id IN ${tx(drops)}`;
  const kindOf = (id: string | undefined) => kinds.find((row) => row.id === id);
  if (
    drops.length !== 2 ||
    kindOf(drops[0])?.media_class !== "photo" ||
    kindOf(drops[1])?.media_class !== "external_video" ||
    kindOf(drops[0])?.author_interval_id !== targets.author ||
    kindOf(drops[1])?.author_interval_id !== targets.author
  )
    problems.push("drop_id doesn't name Ben's photo and then Ben's video link");
  if (problems.length > 0) throw new Error(`the cell's bindings name nothing of its world: ${problems.join("; ")}`);
}

/**
 * Ana's next Saturday, 14 November, in the cell's world, collecting since the world's generation as Ana's on the
 * 7th is: so after the 7th closes Home waits for it, with the 7th among its recent days (getHome's row,
 * home.ts), rather than having no day to open.
 */
async function anaNextSaturday(tx: WorldTx, w: World): Promise<void> {
  const { revealAt, closeAt } = dayInstants(Temporal.PlainDate.from("2026-11-14"), "Europe/London");
  await tx`
    INSERT INTO app.occurrences (id, club_id, star_interval_id, schedule_version_id, local_date, reveal_at, close_at,
                                 collecting_from)
    VALUES (${`occ_${randomBytes(16).toString("base64url")}`}, ${w.club}, ${w.ana.interval}, ${w.version}, '2026-11-14',
            ${revealAt}, ${closeAt}, ${AT.generated})`;
}

/**
 * A slot Ben held in Ana's Saturday at 20:00 on Friday 6 November and gave back five minutes later: the
 * reservation every cell's releaseReservation names (bindings.ts), which only Ben may give back, and which the
 * counter no longer counts. Under it, a minute in, Ben started a photo's upload, as createUpload makes one: the
 * upload every cell's getUpload and completeUpload name, Ben's alone, pending with no bytes in Storage, and
 * living 24 hours, so it lapses at 20:01 on the Saturday, after the reveal and before the close (upload.ts).
 */
async function releasedSlot(tx: WorldTx, w: World): Promise<{ reservation: string; upload: string }> {
  const reservation = `rsv_${randomBytes(16).toString("base64url")}`;
  await tx`
    INSERT INTO app.reservations (id, occurrence_id, interval_id, media_class, request_key, created_at, expires_at)
    VALUES (${reservation}, ${w.day}, ${w.ben.interval}, 'photo', ${randomUUID()}, ${AT.added},
            ${new Date(AT.added.getTime() + 30 * 60_000)})`;
  const upload = `upl_${randomBytes(16).toString("base64url")}`;
  const started = new Date(AT.added.getTime() + 60_000);
  await tx`
    INSERT INTO app.uploads (id, owner_user_id, purpose, reservation_id, content_type, byte_size, object_key,
                             created_at, expires_at)
    VALUES (${upload}, ${w.ben.user}, 'drop_photo', ${reservation}, 'image/jpeg', 2500000,
            ${randomBytes(24).toString("base64url")}, ${started}, ${new Date(started.getTime() + 24 * 3_600_000)})`;
  await tx`UPDATE app.reservations SET state = 'released', ended_at = ${new Date(AT.added.getTime() + 5 * 60_000)}
            WHERE id = ${reservation}`;
  return { reservation, upload };
}

/**
 * A photo slot Cleo held in Ana's Saturday at 20:05 on Friday 6 November, as a member, and never gave back:
 * live in its row, counted on Cleo's counter, and lapsed at 20:35, before any phase of the matrix, so the row
 * still says live and only a command under the counter's lock settles it (T18). Each role gives it back in
 * every phase (the reservations' table): only the account whose active interval holds it gets it back,
 * expired at its own time; Cleo after leaving and rejoining has a new interval, and every other role gets the
 * neutral not-found, with nothing settled (T9, T14). Cleo's link in the day leaves the photos free.
 */
async function cleosLapsedSlot(tx: WorldTx, w: World): Promise<string> {
  const id = `rsv_${randomBytes(16).toString("base64url")}`;
  const at = new Date(AT.added.getTime() + 5 * 60_000);
  await tx`
    INSERT INTO app.reservations (id, occurrence_id, interval_id, media_class, request_key, created_at, expires_at)
    VALUES (${id}, ${w.day}, ${w.cleo.interval}, 'photo', ${randomUUID()}, ${at}, ${new Date(at.getTime() + 30 * 60_000)})`;
  const counted = await tx`
    UPDATE app.contribution_counters SET reserved_total = reserved_total + 1
     WHERE occurrence_id = ${w.day} AND interval_id = ${w.cleo.interval}`;
  if (counted.count !== 1) throw new Error("Cleo has no counter in the matrix's day");
  return id;
}

/**
 * A photo slot another member holds in Ana's Saturday, made after the role and before the state: Cleo's when
 * the viewer is Ben, and Ben's for anyone else. It is held from ten minutes before the reveal to the reveal, so
 * it is live while the day collects, counted on its holder's counter, and lapsed from the reveal on. Each role
 * asks to upload under it in every phase (the uploads' table): it is never the viewer's, so every answer is the
 * neutral not-found and nothing is made (T9, T12, T14).
 */
async function othersLiveSlot(tx: WorldTx, w: World, viewer: string): Promise<string> {
  const holder = viewer === w.ben.user ? w.cleo : w.ben;
  const id = `rsv_${randomBytes(16).toString("base64url")}`;
  const reveal = AT.reveal.getTime();
  await tx`
    INSERT INTO app.reservations (id, occurrence_id, interval_id, media_class, request_key, created_at, expires_at)
    VALUES (${id}, ${w.day}, ${holder.interval}, 'photo', ${randomUUID()}, ${new Date(reveal - 10 * 60_000)},
            ${AT.reveal})`;
  const counted = await tx`
    UPDATE app.contribution_counters SET reserved_total = reserved_total + 1
     WHERE occurrence_id = ${w.day} AND interval_id = ${holder.interval}`;
  if (counted.count !== 1) throw new Error("the slot's holder has no counter in the matrix's day");
  return id;
}

/**
 * The world's own roster revision, one of its links and its candidate: the applied revision that brought Ben and Cleo
 * in, which lists Ana alone, the link Ben accepted it with, and Ben as its candidate, joined (world.ts's
 * `joinByRoster`).
 */
async function rosterTargets(
  tx: WorldTx,
  w: World,
): Promise<{ revision: string; invitation: string; candidate: string }> {
  const [row] = await tx<{ revision: string; invitation: string | null; candidate: string }[]>`
    SELECT m.joined_via_revision_id AS revision, rc.accepted_invitation_id AS invitation,
           m.joined_via_candidate_id AS candidate
      FROM app.memberships m
      JOIN app.roster_revision_candidates rc
        ON rc.revision_id = m.joined_via_revision_id AND rc.candidate_id = m.joined_via_candidate_id
     WHERE m.interval_id = ${w.ben.interval}`;
  if (row === undefined || row.invitation === null) throw new Error("the world's author joined by no roster");
  return { revision: row.revision, invitation: row.invitation, candidate: row.candidate };
}

beforeAll(async () => {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("set DATABASE_URL, as the ci step privacy does (tools/ci/ci_steps.py)");
  keys = await signing();
  api = connect(url);
  clock = fakeClock(REVEAL);
  storage = fakeStorage();
  workerStorage = fakeWorkerStorage();
  photo = await testImage(1200, 900);
  app = buildApp({
    sql: api,
    clock,
    authenticate: sessions({ verifier: keys.verifier, sql: api, clock }),
    storage,
    log: {
      level: "info",
      stream: {
        write: (line: string) => {
          logLines.push(line);
          logTags.push(sentTo(app));
        },
      },
    },
  });
  // Each request id as the instance's own generator makes it (production's: services/api/src/logging.ts
  // requestId, with the caller's header never used), recorded, so the log's scan reads as random only an
  // id that came from it, never one a binding or a line's own fields wrote (scanner.ts logProblems).
  // Fastify takes a new generator only before it is ready, and its plugins' instances inherit the root's.
  const own = (app as FastifyInstance & { readonly genReqId: Parameters<FastifyInstance["setGenReqId"]>[0] }).genReqId;
  app.setGenReqId((request) => {
    const id = own.call(app, request);
    madeIds.add(id);
    return id;
  });
  await app.ready();
  elsewhere = await db.begin(async (tx) => {
    const w = await newWorld(plain(tx), suffix());
    const { drop, video } = await twoContributors(tx, w);
    const proposal = await addFirstDays(tx, w);
    const avatar = await newAvatar(plain(tx), w.ben.user, "ready");
    const [subject] = await tx<{ auth_subject: string | null; display_name: string | null }[]>`
      SELECT auth_subject, display_name FROM app.users WHERE id = ${w.ben.user}`;
    if (subject === undefined || subject.auth_subject === null || subject.display_name === null)
      throw new Error("the other club's author has no sign-in subject or no name");
    const made = {
      club: w.club,
      drop,
      video,
      day: w.day,
      author: w.ben.interval,
      star: w.ana.interval,
      proposal,
      ...(await rosterTargets(tx, w)),
      ...(await releasedSlot(tx, w)),
      avatar: avatar.id,
      subject: subject.auth_subject,
      account: w.ben.user,
      name: subject.display_name,
    };
    await checkBoundRows(tx, made);
    return made;
  });
  elsewhereDevice = { secret: randomBytes(32).toString("base64url"), token: randomBytes(32).toString("hex") };
  const registered = await answerOf(app, {
    method: "PUT",
    url: "/v1/devices/current",
    headers: { authorization: bearer(await keys.signer.token(elsewhere.subject)), "content-type": "application/json" },
    payload: JSON.stringify({
      apns_token: elsewhereDevice.token,
      apns_environment: "production",
      timezone: "Europe/London",
      removal_secret: elsewhereDevice.secret,
    }),
  });
  if (registered.status !== 200)
    throw new Error(`the other club's author's device wasn't registered: ${registered.body}`);
});

afterAll(async () => {
  await app.close();
  await api.end();
  await db.end();
});

interface Facts {
  world: WorldFacts;
  viewer: Viewer;
}

/**
 * What the scanner knows of the clubs `clubs`, read from their rows, and of the viewer: their account, their
 * intervals, and the text that is their own. A caller without a session is a viewer with none. `accounts` are
 * the accounts of the world that belong to no club; `secrets` are the tokens in use: the world keeps them back
 * with the sign-in subject of each account and the address every token carries.
 */
async function factsOf(
  clubs: string[],
  viewer: string | null,
  options: { accounts?: string[]; secrets?: string[] } = {},
): Promise<Facts> {
  const drops = await db<
    {
      id: string;
      author: string;
      day: string;
      media: MediaClass;
      state: WorldDrop["state"];
      ended_at: Temporal.Instant | null;
      caption: string | null;
      audience: string[];
      comments: string[];
    }[]
  >`
    SELECT d.id, d.author_interval_id AS author, d.occurrence_id AS day, d.media_class AS media, d.state, d.ended_at,
           d.caption,
           coalesce((SELECT array_agg(a.interval_id) FROM app.drop_audience a
                       JOIN app.memberships m ON m.interval_id = a.interval_id
                      WHERE a.drop_id = d.id AND m.state = 'active'), '{}') AS audience,
           coalesce((SELECT array_agg(c.body) FROM app.comments c
                      WHERE c.drop_id = d.id AND c.state = 'active'), '{}') AS comments
      FROM app.drops d
     WHERE d.club_id IN ${db(clubs)}`;
  const days = await db<
    {
      id: string;
      club: string;
      star: string;
      local_date: string;
      reveal_at: Temporal.Instant;
      close_at: Temporal.Instant;
      collecting_from: Temporal.Instant;
      status: WorldDay["status"];
    }[]
  >`
    SELECT id, club_id AS club, star_interval_id AS star, local_date::text AS local_date, reveal_at, close_at,
           collecting_from, status
      FROM app.occurrences WHERE club_id IN ${db(clubs)}`;
  const members = await db<
    {
      interval_id: string;
      club: string;
      account: string;
      name: string | null;
      joined_at: Temporal.Instant;
      left_at: Temporal.Instant | null;
    }[]
  >`
    SELECT m.interval_id, m.club_id AS club, m.user_id AS account,
           CASE WHEN m.state = 'active' THEN u.display_name ELSE m.ended_display_name END AS name,
           m.joined_at, m.left_at
      FROM app.memberships m JOIN app.users u ON u.id = m.user_id
     WHERE m.club_id IN ${db(clubs)}`;
  const reservations = await db<
    {
      id: string;
      interval: string;
      day: string;
      media: MediaClass;
      state: WorldReservation["state"];
      expires_at: Temporal.Instant;
      drop_id: string | null;
    }[]
  >`
    SELECT r.id, r.interval_id AS interval, r.occurrence_id AS day, r.media_class AS media, r.state, r.expires_at,
           r.drop_id
      FROM app.reservations r JOIN app.occurrences o ON o.id = r.occurrence_id
     WHERE o.club_id IN ${db(clubs)}`;
  const clubRows = await db<{ id: string; name: string; suspended_at: Temporal.Instant | null }[]>`
    SELECT id, name, suspended_at FROM app.clubs WHERE id IN ${db(clubs)}`;
  // The uploads of these clubs' people and of the accounts asked for: each its owner's alone (upload.ts).
  const uploadRows = await db<
    {
      id: string;
      owner: string;
      purpose: string;
      reservation_id: string | null;
      state: WorldUpload["state"];
      rejection: string | null;
      expires_at: Temporal.Instant;
      object_key: string;
      content_type: string;
      byte_size: number;
    }[]
  >`
    SELECT id, owner_user_id AS owner, purpose, reservation_id, state, rejection, expires_at, object_key,
           content_type, byte_size
      FROM app.uploads
     WHERE owner_user_id IN (SELECT user_id FROM app.memberships WHERE club_id IN ${db(clubs)})
        OR owner_user_id IN ${db([viewer ?? "", ...(options.accounts ?? [])])}`;
  // Each roster label, with when the first revision holding it was made (FQ75).
  const labelRows = await db<{ club: string; label: string; since: Temporal.Instant }[]>`
    SELECT c.club_id AS club, c.label, min(v.created_at) AS since
      FROM app.roster_revision_candidates c JOIN app.roster_revisions v ON v.id = c.revision_id
     WHERE c.club_id IN ${db(clubs)}
     GROUP BY c.club_id, c.label`;
  // The accounts: the people of these clubs, those that accepted an invitation to one of them, the
  // viewer's, and the world's that belong to no club. An avatar's version is the content version of the
  // upload the account holds, and the sign-in subject is kept back, never shown.
  const asked = [viewer ?? "", ...(options.accounts ?? [])];
  const accountRows = await db<
    {
      id: string;
      state: WorldAccount["state"];
      deletion_requested_at: Temporal.Instant | null;
      name: string | null;
      avatar: string | null;
      age_confirmed: boolean;
      version: number;
      subject: string | null;
    }[]
  >`
    SELECT u.id, u.state, u.deletion_requested_at, u.display_name AS name, a.content_version AS avatar,
           u.age_confirmed_at IS NOT NULL AS age_confirmed, u.version, u.auth_subject AS subject
      FROM app.users u LEFT JOIN app.uploads a ON a.id = u.avatar_upload_id
     WHERE u.id IN (SELECT user_id FROM app.memberships WHERE club_id IN ${db(clubs)})
        OR u.id IN (SELECT i.bound_user_id FROM app.invitations i JOIN app.candidates c ON c.id = i.candidate_id
                     WHERE c.club_id IN ${db(clubs)})
        OR u.id IN ${db(asked)}`;
  // An invitation, its candidate's club and state, the club's name and the inviter's name as members see it.
  const invitationRows = await db<
    {
      id: string;
      bound: string | null;
      club: string;
      joined: boolean;
      club_name: string;
      inviter: string | null;
      candidate: string;
      proposed_by: string;
      token_sha256: string;
      dead: boolean;
      expires_at: Temporal.Instant;
      roster: string[] | null;
    }[]
  >`
    SELECT i.id, i.bound_user_id AS bound, c.club_id AS club, c.state = 'joined' AS joined, k.name AS club_name,
           c.id AS candidate, c.proposed_by_interval_id AS proposed_by, pg_catalog.encode(i.token_sha256, 'hex') AS token_sha256,
           CASE WHEN m.state = 'active' THEN u.display_name ELSE m.ended_display_name END AS inviter,
           i.revoked_at IS NOT NULL OR i.replaced_by_id IS NOT NULL AS dead, i.expires_at,
           -- What the club's open revision shows the candidate, while still open on it: its members' names
           -- and its candidates' labels.
           (SELECT array(SELECT su.display_name FROM app.roster_revision_members rm
                           JOIN app.memberships s ON s.interval_id = rm.interval_id
                           JOIN app.users su ON su.id = s.user_id
                          WHERE rm.revision_id = r.id AND s.state = 'active' AND su.display_name IS NOT NULL)
                   || array(SELECT x.label FROM app.roster_revision_candidates x WHERE x.revision_id = r.id)
              FROM app.roster_revisions r
              JOIN app.roster_revision_candidates rc ON rc.revision_id = r.id AND rc.candidate_id = c.id
             WHERE r.club_id = c.club_id AND r.state = 'open' AND r.roster_sealed_at IS NOT NULL
               AND c.state = 'open') AS roster
      FROM app.invitations i
      JOIN app.candidates c ON c.id = i.candidate_id
      JOIN app.clubs k ON k.id = c.club_id
      JOIN app.memberships m ON m.interval_id = c.proposed_by_interval_id
      JOIN app.users u ON u.id = m.user_id
     WHERE c.club_id IN ${db(clubs)}`;
  // A photo's content version and a video's link and post id are their drop's; storage keys, and the
  // versions and links no drop holds (a replacement still being checked, an upload or a source left
  // unused), are no drop's. Avatars' versions are left out: a person's avatar version is shown before
  // the reveal (FQ74, ADR-031).
  const people = db`SELECT user_id FROM app.memberships WHERE club_id IN ${db(clubs)}`;
  const kept = await db<{ value: string; drop: string | null }[]>`
    SELECT u.content_version AS value, d.id AS drop FROM app.uploads u LEFT JOIN app.drops d ON d.upload_id = u.id
     WHERE u.owner_user_id IN (${people}) AND u.purpose <> 'avatar' AND u.content_version IS NOT NULL
    UNION SELECT s.canonical_url, d.id FROM app.sources s LEFT JOIN app.drops d ON d.source_id = s.id
     WHERE s.owner_user_id IN (${people})
    UNION SELECT s.provider_post_id, d.id FROM app.sources s LEFT JOIN app.drops d ON d.source_id = s.id
     WHERE s.owner_user_id IN (${people})
    UNION SELECT object_key, NULL FROM app.uploads WHERE owner_user_id IN (${people})
    UNION SELECT r.object_key, NULL FROM app.upload_renditions r JOIN app.uploads u ON u.id = r.upload_id
     WHERE u.owner_user_id IN (${people})`;
  const canaries = new Map<string, string[]>();
  for (const { value, drop } of kept) {
    const holders = canaries.get(value) ?? [];
    if (drop !== null) holders.push(drop);
    canaries.set(value, holders);
  }
  // What a sign-in token carries is no one's to be shown, whatever the answer: the address, each
  // account's subject, and the token itself.
  for (const secret of [TEST_EMAIL, ...(options.secrets ?? []), ...accountRows.flatMap((row) => row.subject ?? [])])
    canaries.set(secret, []);
  const intervals = await db<{ interval_id: string }[]>`
    SELECT interval_id FROM app.memberships WHERE user_id = ${viewer ?? ""}`;
  const own = await db<{ text: string }[]>`
    SELECT display_name AS text FROM app.users WHERE id = ${viewer ?? ""} AND display_name IS NOT NULL
    UNION SELECT blocked_name FROM app.blocks WHERE blocker_user_id = ${viewer ?? ""}`;
  return {
    world: {
      drops: new Map(
        drops.map((drop): [string, WorldDrop] => [
          drop.id,
          {
            author: drop.author,
            day: drop.day,
            media: drop.media,
            state: drop.state,
            endedAt: drop.ended_at,
            caption: drop.caption,
            audience: new Set(drop.audience),
            comments: drop.comments,
          },
        ]),
      ),
      days: new Map(
        days.map((day) => [
          day.id,
          {
            club: day.club,
            star: day.star,
            localDate: day.local_date,
            revealAt: day.reveal_at,
            closeAt: day.close_at,
            collectingFrom: day.collecting_from,
            status: day.status,
          },
        ]),
      ),
      members: new Map(
        members.map((row) => [
          row.interval_id,
          { club: row.club, account: row.account, name: row.name, joinedAt: row.joined_at, leftAt: row.left_at },
        ]),
      ),
      clubs: new Map(
        clubRows.map((row) => [
          row.id,
          {
            name: row.name,
            suspendedAt: row.suspended_at,
            labels: new Map(
              labelRows.filter((label) => label.club === row.id).map((label) => [label.label, label.since]),
            ),
          },
        ]),
      ),
      reservations: new Map(
        reservations.map((row): [string, WorldReservation] => [
          row.id,
          {
            interval: row.interval,
            day: row.day,
            media: row.media,
            state: row.state,
            expiresAt: row.expires_at,
            drop: row.drop_id,
          },
        ]),
      ),
      uploads: new Map(
        uploadRows.map((row): [string, WorldUpload] => [
          row.id,
          {
            owner: row.owner,
            purpose: row.purpose,
            reservation: row.reservation_id,
            state: row.state,
            rejection: row.rejection,
            expiresAt: row.expires_at,
            objectKey: row.object_key,
            contentType: row.content_type,
            byteSize: row.byte_size,
          },
        ]),
      ),
      canaries,
      accounts: new Map(
        accountRows.map((row): [string, WorldAccount] => [
          row.id,
          {
            state: row.state,
            deletionRequestedAt: row.deletion_requested_at,
            name: row.name,
            avatar: row.avatar,
            ageConfirmed: row.age_confirmed,
            version: row.version,
          },
        ]),
      ),
      invitations: new Map(
        invitationRows.map((row): [string, WorldInvitation] => [
          row.id,
          {
            boundTo: row.bound,
            club: row.club,
            joined: row.joined,
            clubName: row.club_name,
            inviterName: row.inviter,
            candidate: row.candidate,
            proposedBy: row.proposed_by,
            tokenSha256: row.token_sha256,
            dead: row.dead,
            expiresAt: row.expires_at,
            roster: row.roster,
          },
        ]),
      ),
    },
    viewer: {
      account: viewer,
      intervals: new Set(intervals.map((row) => row.interval_id)),
      texts: new Set(own.map((row) => row.text)),
    },
  };
}

/** The answers each step got, through the leak scanner: each finding as a line, into `wrong`. */
function scanner(
  wrong: string[],
  where: string,
  facts: () => Facts,
  now: Temporal.Instant,
  counted: { answers: number },
) {
  return (step: Step) => {
    for (const problem of step.problems) wrong.push(`${where}: ${problem}`);
    const known = facts();
    for (const text of [...worldTexts(known.world), ...known.viewer.texts]) logFacts.texts.add(text);
    for (const kept of known.world.canaries.keys()) logFacts.keptBack.add(kept);
    for (const { spec, answer } of step.answers) {
      counted.answers += 1;
      logAnswers += 1;
      for (const secret of [...secretsOf(spec), ...answerSecrets(answer)]) logFacts.secrets.add(secret);
      for (const text of textsOf(spec)) logFacts.texts.add(text);
      const context = {
        document,
        operation: spec.operation,
        skeleton: ROWS[spec.operation.id] === NONE,
        viewer: known.viewer,
        world: known.world,
        now,
      };
      const presented = presentedBy(spec);
      const asked = presented === undefined ? context : { ...context, presented };
      for (const finding of scan(answer, asked)) {
        wrong.push(`${where}, ${spec.operation.id}: ${finding.check} at ${finding.at}: ${finding.what}`);
      }
    }
    readLog(wrong, where);
  };
}

/**
 * A malformed id's or cursor's answer, by its request and the gate's answer to the caller, the first time any
 * role got it (T14): a route the gate stops answers the gate's, so only callers it treats alike are compared.
 */
const malformed = new Map<string, { answer: string; role: string }>();

/** What `weekChangeProblems` needs of the date when a membership started or ended in `club` at `instant`. */
async function changeDatesAt(
  sql: WorldTx | typeof db,
  club: string,
  instant: Temporal.Instant,
): Promise<{ today: string }> {
  const [row] = await sql<{ zone: string }[]>`SELECT timezone AS zone FROM app.clubs WHERE id = ${club}`;
  if (row === undefined) throw new Error("the matrix asked the date of a club that doesn't exist");
  return { today: instant.toZonedDateTimeISO(row.zone).toPlainDate().toString() };
}

describe("a route with no row fails, and no route is outside the contract but the preflight (TECH-DESIGN section 8)", () => {
  it("gives every operation of the contract a row, and the app a route for each, the preflight, and no other", () => {
    expect(rowProblems(operations, ROWS, { built: new Set(BUILT_OPERATIONS) })).toEqual([]);
    // Every Id parameter of every built route names an object of the world, so a leaking handler can't hide behind
    // the neutral not-found a request that names nothing gets (the outside audit's A4).
    expect(bindingProblems(operations, new Set(BUILT_OPERATIONS))).toEqual([]);
    // The browser's preflight before tadayo.app's request is the one route that is no operation; every cell
    // sends it as its role, below.
    expect(routesOf(app)).toContain(PREFLIGHT_ROUTE);
    expect(
      routeProblems(
        routesOf(app).filter((route) => route !== PREFLIGHT_ROUTE),
        operations,
      ),
    ).toEqual([]);
    expect(routesOf(app)).toHaveLength(operations.length + 1);
  });
});

describe("every cell of the privacy matrix: each role, each state of the drop, each phase of the day (T9, T14, T16, T27; Q05 to Q09)", () => {
  for (const role of ROLES) {
    it(`answers the ${role.name} as its account and its row say, and leaks nothing the scanner can find`, async () => {
      const wrong: string[] = [];
      const counted = { cells: 0, answers: 0, expectedAnswers: 0, bodies: 0, expectedBodies: 0 };
      // What the roster's table did for this role: the proposals it sent, the phases its viewer was a member
      // the club answers and the states that had one, the proposals the judge said must make a revision,
      // the revisions and links made, the answers given to another member, the invitations run, and the
      // revisions made where nobody else in the club has a session and an active account. A table that was
      // skipped whole would balance every other count, so these are asserted below.
      const roster = {
        proposals: 0,
        memberPhases: 0,
        due: 0,
        revisions: 0,
        links: 0,
        otherAnswers: 0,
        invitations: 0,
        alone: 0,
        removals: 0,
        leftOpen: 0,
      };
      const memberStates = new Set<string>();
      // What the leave's step did for this role: the states it asked in, and those the judge said it left in.
      const left = { asked: 0, left: 0, revisions: 0, withdrawn: 0, slotsEnded: 0, metOpen: 0 };
      // What the reservations' table did for this role: the slots it held, and those it gave back that came
      // back released (still live), expired (lapsed at the reveal with no drop) and consumed (by the drop the
      // commit's table added under it). Asserted in the test after the roles.
      const slots = { held: 0, released: 0, expired: 0, consumed: 0 };
      // The reservations' table's requests the judge refused at a limit of the allowance, by its code. Asserted in
      // the test after the roles.
      const limits = { QUOTA_FULL: 0, PHOTO_LIMIT: 0, EXTERNAL_LIMIT: 0 };
      // The answers in which Cleo's lapsed slot came back as the viewer's own. Asserted in the test after the roles.
      let cleosSlot = 0;
      // What the uploads' table did for this role: the uploads it made, those its completion moved to preparing,
      // the refusals that the day had revealed (OCCURRENCE_CLOSED), the reads in a later phase that found an
      // upload made in an earlier one, the retries in a later phase that got the first answer, those of them
      // that came with a new signed upload, and the phases in which it asked for an upload under a link's slot
      // the reservations' table held. Asserted in the test after the roles.
      const uploads = {
        made: 0,
        unsigned: 0,
        preparing: 0,
        ready: 0,
        closed: 0,
        later: 0,
        replayed: 0,
        signedLater: 0,
        linkSlots: 0,
      };
      // What the commit's table did for this role: the drops it added, the retries under a key that got the first
      // answer (in the phase it was added and every later one), the other bodies under that key refused as a
      // conflict, the refusals that named a duplicate, a photo not ready and a day that had revealed, and the
      // answers another member got asking for the viewer's upload. Asserted in the test after the roles.
      const drops = { added: 0, replayed: 0, conflicts: 0, duplicates: 0, notReady: 0, closed: 0, others: 0 };
      const phases = (Object.keys(PHASES) as Phase[]).filter((phase) => !role.phases || role.phases.includes(phase));
      for (const state of STATES) {
        const cell = await db.begin(async (tx) => {
          const w = await newWorld(plain(tx), suffix());
          await anaNextSaturday(tx, w);
          const { drop, video } = await twoContributors(tx, w);
          const { reservation, upload } = await releasedSlot(tx, w);
          const cleos = await cleosLapsedSlot(tx, w);
          // The club's first days, before the role changes the club, as a leave or a join would meet them.
          const proposal = await addFirstDays(tx, w);
          const viewer = await role.make(tx, w);
          const othersLive = await othersLiveSlot(tx, w, viewer);
          await putInState(tx, w, state, { drop, video });
          // The viewer's own avatars, one not ready and one ready, and the drop's photo, which is no avatar.
          const pending = await newAvatar(plain(tx), viewer, "pending");
          const ready = await newAvatar(plain(tx), viewer, "ready");
          const [photo] = await tx<{ upload_id: string }[]>`SELECT upload_id FROM app.drops WHERE id = ${drop}`;
          await checkAsAtCommit(plain(tx));
          const targets: Targets = {
            club: w.club,
            drop,
            video,
            day: w.day,
            author: w.ben.interval,
            star: w.ana.interval,
            proposal,
            reservation,
            upload,
            ...(await rosterTargets(tx, w)),
          };
          await checkBoundRows(tx, targets);
          return {
            w,
            targets,
            viewer,
            pending: pending.id,
            ready,
            photo: photo?.upload_id ?? "",
            cleos,
            othersLive,
          };
        });
        const [account] = await db<
          { state: string; age_confirmed: boolean; name: string | null; subject: string | null; version: number }[]
        >`
          SELECT state, age_confirmed_at IS NOT NULL AS age_confirmed, display_name AS name, auth_subject AS subject, version
            FROM app.users WHERE id = ${cell.viewer}`;
        if (account === undefined || account.subject === null)
          throw new Error("the role's account has no sign-in subject");
        // What the gate makes of the account is read from its row, and is the role's own (matrix.ts), but where the
        // state puts the viewer's own account in deletion (the author's or the star's).
        const session = sessionOf({ state: account.state, ageConfirmed: account.age_confirmed, name: account.name });
        const expectedSession: Session =
          state.deleting?.(cell.w) === cell.viewer ? "deleting" : (role.session ?? "active");
        if (session !== expectedSession)
          wrong.push(`${state.name}: the account is ${session}, but the role and the state say ${expectedSession}`);
        const authorization = bearer(await keys.signer.token(account.subject));
        const viewerClubs = await db<{ club_id: string }[]>`
          SELECT club_id FROM app.memberships WHERE user_id = ${cell.viewer}`;
        // The clubs the facts are read from: the viewer's own `createClub` adds each club it makes.
        const clubs = [...new Set([cell.w.club, elsewhere.club, ...viewerClubs.map((row) => row.club_id)])];
        const made: string[] = [];
        let tablesThrough = 0;
        // The clubs the viewer had made before this cell's tables: the world's own, for its creator.
        const [before] = await db<{ n: number }[]>`
          SELECT count(*)::int AS n FROM app.memberships WHERE user_id = ${cell.viewer} AND origin = 'creator'`;
        const createdBefore = before?.n ?? 0;
        // Someone of another club, signed in, who asks for each club the viewer makes.
        const outsider = bearer(await keys.signer.token(elsewhere.subject));
        // The tokens the world keeps back: the viewer's own, and each link's token once its one answer is read.
        const secrets = [authorization.slice("Bearer ".length)];
        const load = () => factsOf(clubs, cell.viewer, { accounts: [cell.w.dan.user], secrets: [...secrets] });
        // Another member of the cell's club with a session, who asks for what the viewer makes; none in a
        // world that has no such member.
        const [another] = await db<{ account: string; subject: string }[]>`
          SELECT u.id AS account, u.auth_subject AS subject
            FROM app.memberships m JOIN app.users u ON u.id = m.user_id
           WHERE m.club_id = ${cell.w.club} AND m.state = 'active' AND u.state = 'active'
             AND u.id <> ${cell.viewer} AND u.auth_subject IS NOT NULL
           ORDER BY m.joined_at, m.interval_id LIMIT 1`;
        const other =
          another === undefined
            ? undefined
            : { account: another.account, authorization: bearer(await keys.signer.token(another.subject)) };
        if (other !== undefined) secrets.push(other.authorization.slice("Bearer ".length));
        let facts = await load();
        // The schedule's rows of the cell's club and the other club, read again after each request that may change them.
        const loadSchedule = () => scheduleWorldOf(db as unknown as WorldTx, [cell.w.club, elsewhere.club, ...made]);
        let schedule = await loadSchedule();
        // The clubs' own rows (club.ts), read again with the schedule's.
        const loadClubRows = () => clubRowsOf(db as unknown as WorldTx, [cell.w.club, elsewhere.club, ...made]);
        let clubRows = await loadClubRows();
        // What getHome's judge reads beyond the facts (home.ts): only a drop the commit's table adds changes them,
        // so they are read again after it.
        const loadHomeRows = () => homeRowsOf(db as unknown as WorldTx, [cell.w.club, elsewhere.club]);
        let homeRows = await loadHomeRows();
        // The roster's rows (roster.ts), read again after each request that may change them.
        const loadRoster = () => rosterWorldOf(db as unknown as WorldTx, [cell.w.club, elsewhere.club, ...made]);
        // The drops', reservations', counters' and highlights' rows (leave.ts), read around the leave alone.
        const loadContributions = () => contributionRowsOf(db as unknown as WorldTx, [cell.w.club, elsewhere.club]);
        let rosterWorld = await loadRoster();
        const startVersion = schedule.proposals.get(cell.targets.proposal)?.version ?? -1;
        // A schedule command's generic request carries a body the contract accepts and every rule refuses
        // (schedule.ts's genericBody), so the guessed and malformed ids beside it are judged past the body's check.
        const genericToken = freshToken();
        // The first slot the viewer held in a phase, kept to the next phase, where it is given back after it
        // lapsed at the reveal (the reservations' table, below).
        let carried: string | undefined;
        // The uploads the viewer made in this cell, with the key and slot each was made under and its first
        // answer: each is read, completed and asked for again under its key in every later phase (the uploads'
        // table, below).
        const madeUploads: { id: string; key: string; slot: string; answer: Answer }[] = [];
        // The drops the viewer added in this cell, with the key, body and interval each was added under and its
        // first answer: each is asked for again under its key in every later phase (the commit's table, below).
        const madeDrops: { key: string; body: string; interval: string; answer: Answer }[] = [];
        const specs = operations
          .flatMap((operation) => specsFor(operation, cell.targets, authorization))
          .map((spec): Spec =>
            spec.operation.id === "chooseScheduleDays" || spec.operation.id === "confirmScheduleDays"
              ? {
                  ...spec,
                  headers: { ...spec.headers, "content-type": "application/json" },
                  body: JSON.stringify(genericBody(startVersion)),
                }
              : spec.operation.id === "proposeRoster"
                ? {
                    // One person at a version no club is at: past the body's check, and never a new revision.
                    ...spec,
                    headers: { ...spec.headers, "content-type": "application/json" },
                    body: JSON.stringify(genericProposal(named(cell.w, "Nobody"))),
                  }
                : spec.operation.id === "createInvitation"
                  ? {
                      // A candidate nobody has: past the body's check, and never a link.
                      ...spec,
                      headers: { ...spec.headers, "content-type": "application/json" },
                      body: JSON.stringify({ candidate_id: freshId() }),
                    }
                  : genericBodyFor(spec, cell.targets.revision, genericToken),
          );
        for (const [index, phase] of phases.entries()) {
          const now = PHASES[phase];
          clock.set(now);
          const seen = () => ({ world: facts.world, viewer: facts.viewer, now });
          const record = scanner(wrong, `${state.name}, ${phase}`, () => facts, now, counted);
          const scheduleSeen = (): ScheduleSeen => ({ schedule, account: cell.viewer, now });
          // The roster's days come from the world's rows as the club list's do (account.ts's daysOf).
          const membersSeen = (): MembersSeen => ({
            ...scheduleSeen(),
            nextOf: (star) => daysOf(facts.world, cell.w.club, now, star).next,
            openRevision: (club) => {
              const open = clubRows.get(club)?.openRevision ?? null;
              return open === null ? undefined : revisionFor(schedule, rosterWorld, open, cell.viewer, now);
            },
          });
          const clubSeen = (): ClubSeen => ({
            ...scheduleSeen(),
            rows: clubRows,
            daysOf: (club) => daysOf(facts.world, club, now),
          });
          const rosterSeen = (): RosterSeen => ({ ...scheduleSeen(), roster: rosterWorld, rows: clubRows });
          const homeSeen = (): HomeSeen => ({
            world: facts.world,
            schedule,
            rows: clubRows,
            home: homeRows,
            account: cell.viewer,
            now,
          });
          // The browser's preflight before the signed-out page's request, as the role, signed out, and as the
          // page's browser sends it (T59): one answer for everyone, which reads nothing
          // (services/api/src/web-origin.ts).
          for (const headers of [
            { authorization },
            {} as Record<string, string>,
            {
              authorization,
              origin: "https://tadayo.app",
              "access-control-request-method": "POST",
              "access-control-request-headers": "content-type",
            },
          ]) {
            const answer = await answerOf(app, { method: "OPTIONS", url: "/v1/invitations/web-preview", headers });
            for (const problem of preflightProblems(answer))
              wrong.push(
                `${state.name}, ${phase}: the preflight with ${JSON.stringify(Object.keys(headers))}: ${problem}`,
              );
          }
          for (const spec of specs) {
            const gate = gateOf(session, spec.operation);
            const id = spec.operation.id;
            const expected =
              gate === undefined && id === "getRosterRevision"
                ? revisionExpected(rosterSeen, cell.targets.revision)
                : gate === undefined && id === "revokeInvitation"
                  ? revokeExpected(rosterSeen, cell.targets.invitation)
                  : gate === undefined && id === "removeCandidate"
                    ? candidateRemovalExpected(rosterSeen, cell.targets.candidate)
                    : gate === undefined && id === "proposeRoster"
                      ? genericProposalExpected(rosterSeen, cell.w.club)
                      : gate === undefined && id === "createInvitation"
                        ? NEUTRAL
                        : gate === undefined && (id === "approveRoster" || id === "declineRoster")
                          ? genericDecisionExpected(rosterSeen, cell.targets.revision)
                          : gate === undefined && INVITATION_JUDGED.has(id)
                            ? NEUTRAL
                            : gate === undefined && id === "listMembers"
                              ? membersExpected(membersSeen, cell.w.club)
                              : gate === undefined && id === "getHome"
                                ? homeExpected(homeSeen, cell.w.club)
                                : gate === undefined && id === "getClub"
                                  ? clubExpected(clubSeen, cell.w.club)
                                  : gate === undefined && id === "createClub"
                                    ? CREATE_CLUB_NO_BODY
                                    : gate === undefined && id === "leaveClub"
                                      ? LEAVE_NO_BODY
                                      : gate === undefined && id === "createReservation"
                                        ? RESERVE_NO_BODY
                                        : gate === undefined && id === "createUpload"
                                          ? UPLOAD_NO_BODY
                                          : gate === undefined && id === "createDrop"
                                            ? DROP_NO_BODY
                                            : gate === undefined && id === "registerDevice"
                                              ? DEVICE_NO_BODY
                                              : gate === undefined && id === "getHealth"
                                                ? healthExpected
                                                : gate === undefined && id === "getUpload"
                                                  ? readExpected(facts.world, cell.viewer, cell.targets.upload, now)
                                                  : gate === undefined && id === "completeUpload"
                                                    ? completeExpected(
                                                        completeOutcome(
                                                          facts.world,
                                                          cell.viewer,
                                                          cell.targets.upload,
                                                          now,
                                                          storage.objects,
                                                        ),
                                                      )
                                                    : gate === undefined && id === "releaseReservation"
                                                      ? releaseExpected(
                                                          releaseOutcome(
                                                            facts.world,
                                                            cell.viewer,
                                                            cell.targets.reservation,
                                                            now,
                                                          ),
                                                        )
                                                      : gate !== undefined || !SCHEDULE_JUDGED.has(id)
                                                        ? cellExpected(session, spec.operation, seen)
                                                        : id === "getSchedule"
                                                          ? weekExpected(scheduleSeen, cell.w.club)
                                                          : commandExpected(
                                                              scheduleSeen,
                                                              id as ScheduleCommand,
                                                              cell.targets.proposal,
                                                              startVersion,
                                                            );
            counted.cells += 1;
            counted.expectedAnswers += 1 + guessCount(spec);
            record(await cellStep(app, spec, expected));
            if (id === "previewInvitationWeb") {
              // The same request from the signed-out page on tadayo.app: the same answer, with the allowance
              // alone. It is held to the plain answer byte for byte, so neither is scanned or counted.
              const sent = render(spec);
              const plain = await answerOf(app, sent);
              const fromPage = await answerOf(app, {
                ...sent,
                headers: { ...sent.headers, origin: "https://tadayo.app" },
              });
              for (const problem of allowanceProblems(plain, fromPage))
                wrong.push(`${state.name}, ${phase}: previewInvitationWeb from tadayo.app: ${problem}`);
            }
            if (phase === "collecting") {
              counted.expectedAnswers += manipulations(spec, cell.w.ben.interval, CLAIMED).length;
              record(await manipulationStep(app, spec, cell.w.ben.interval, CLAIMED, expected));
            }
            // A leave has no body that changes nothing, so the cell's own club is asked with none (the
            // contract refuses it, above) and the guessed and malformed clubs with a choice, past the body's check.
            // A reservation's the same: the cell's own day is asked with none, and the guessed and malformed days
            // for a photo, which would hold a slot in a day the viewer may add to (and none is guessed). And a
            // commit's: the guessed and malformed days with a photo nobody uploaded, past the body's check.
            const guessing: Spec =
              id === "leaveClub" || id === "createReservation" || id === "createDrop"
                ? {
                    ...spec,
                    headers: { ...spec.headers, "content-type": "application/json" },
                    body: JSON.stringify(
                      id === "leaveClub"
                        ? { contributions: "keep" }
                        : id === "createReservation"
                          ? { media_class: "photo" }
                          : { media: { kind: "photo", upload_id: freshId() } },
                    ),
                  }
                : spec;
            const guessed = await guessStep(app, guessing, elsewhere, gate);
            record(guessed);
            // A malformed id or cursor gets the same answer in every state and phase, for every role the gate treats alike (T14).
            for (const [request, answer] of guessed.malformed) {
              const key = `${gate === undefined ? "through the gate" : String(gate.status)}: ${request}`;
              const first = malformed.get(key);
              if (first === undefined) malformed.set(key, { answer, role: role.name });
              else if (first.answer !== answer)
                wrong.push(`${state.name}, ${phase}, ${request}: ${answer}, but the ${first.role} got ${first.answer}`);
            }
          }
          // updateMe's table of bodies: refusals first, then the changes, after which the world is read again.
          const update = specs.find((spec) => spec.operation.id === "updateMe");
          if (update === undefined) throw new Error("the contract has no updateMe");
          const own: Own = {
            pending: cell.pending,
            ready: cell.ready,
            foreign: elsewhere.avatar,
            photo: cell.photo,
            guessed: freshId(),
            name: `${named(cell.w, "Renamed")} ${String(index)}`,
          };
          const sameBytes = new Map<string, string>();
          for (const one of updateMeCases(session, own, index === phases.length - 1)) {
            const [row] = await db<{ version: number }[]>`SELECT version FROM app.users WHERE id = ${cell.viewer}`;
            const { body, expected } = one.request(row?.version ?? -1);
            const sent: Spec = { ...update, headers: { ...update.headers, "content-type": "application/json" }, body };
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const step = await cellStep(app, sent, expected);
            counted.bodies += 1;
            const first = step.answers[0];
            if (one.group !== undefined && first !== undefined) {
              const before = sameBytes.get(one.group);
              if (before === undefined) sameBytes.set(one.group, said(first.answer));
              else if (before !== said(first.answer))
                wrong.push(`${state.name}, ${phase}, updateMe, ${one.name}: another answer than its group's (T14)`);
            }
            if (one.mutates) facts = await load();
            record({ ...step, problems: step.problems.map((problem) => `${problem} (${one.name})`) });
          }
          // The schedule commands' table of bodies (schedule.ts): what the contract refuses, each refusal in
          // its order, requests that change nothing and, in the last phase, the viewer's own choice and
          // confirmation. Each answer is judged from the rows before the request and the rows after it.
          // The gate is read from the account's row again: the viewer's own updates above may have finished
          // their profile.
          const [profile] = await db<{ state: string; age_confirmed: boolean; name: string | null }[]>`
            SELECT state, age_confirmed_at IS NOT NULL AS age_confirmed, display_name AS name
              FROM app.users WHERE id = ${cell.viewer}`;
          if (profile === undefined) throw new Error("the role's account is gone");
          const sessionNow = sessionOf({
            state: profile.state,
            ageConfirmed: profile.age_confirmed,
            name: profile.name,
          });
          // createClub's table of bodies (club.ts): what the contract refuses, then one club made, its retry
          // and another body under its key. The club it makes joins the clubs the facts are read from, and its
          // creator then reads it with getClub.
          const create = specs.find((spec) => spec.operation.id === "createClub");
          const read = specs.find((spec) => spec.operation.id === "getClub");
          if (create === undefined || read === undefined) throw new Error("the contract has no createClub or getClub");
          const clubName = `${named(cell.w, "Made")} ${String(index)}`;
          let createdSaid: string | undefined;
          for (const one of createClubCases(clubName)) {
            const request = render({
              ...create,
              headers: { ...create.headers, "content-type": "application/json" },
              body: one.body,
            });
            if (one.key === null) delete request.headers["idempotency-key"];
            else request.headers["idempotency-key"] = one.key;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            const problems: string[] = [];
            const gate = gateOf(sessionNow, create.operation);
            let club: string | undefined;
            if (gate !== undefined) problems.push(...pinnedProblems(answer, gate));
            else if (one.expected === "created") {
              club = createdClubId(answer);
              if (club === undefined) problems.push(`status ${String(answer.status)}, not 201 with a new club`);
              else {
                clubs.push(club);
                made.push(club);
                facts = await load();
                schedule = await loadSchedule();
                clubRows = await loadClubRows();
                const want = clubFor(schedule, clubRows, club, cell.viewer, now, clubSeen().daysOf);
                if (want === undefined) problems.push("the creator can't read the club just made");
                else problems.push(...sameDetail(201, want)(answer), ...newClubProblems(answer, clubName));
                createdSaid = said(answer);
              }
            } else if (one.expected === "replay") {
              // A retry under its key is the first answer, byte for byte at the same server time (T19), and
              // makes no second club: the viewer's clubs are judged again below and in the next phase.
              if (createdSaid === undefined || createdSaid !== said(answer))
                problems.push("a retry under its key got another answer than the first (T19)");
            } else problems.push(...pinnedProblems(answer, one.expected));
            record({
              problems: problems.map((problem) => `createClub: ${problem} (${one.name})`),
              answers: [{ spec: { ...create, body: one.body }, answer }],
            });
            if (club !== undefined) {
              // The new club, read by its creator, and the creator's clubs, which now hold it once.
              counted.expectedAnswers += 2;
              record(await cellStep(app, { ...read, path: { club_id: club } }, clubExpected(clubSeen, club)));
              const list = specs.find((spec) => spec.operation.id === "listClubs");
              if (list === undefined) throw new Error("the contract has no listClubs");
              record(await cellStep(app, list, cellExpected(sessionNow, list.operation, seen)));
              // Someone of another club asks for the new club: a proposed club of one is nobody else's (T14).
              const asked = render({ ...read, path: { club_id: club } });
              asked.headers["authorization"] = outsider;
              counted.expectedBodies += 1;
              counted.expectedAnswers += 1;
              const theirs = await answerOf(app, asked);
              counted.bodies += 1;
              record({
                problems: pinnedProblems(theirs, NEUTRAL).map(
                  (problem) => `getClub: ${problem} (the new club, asked for by someone of another club)`,
                ),
                answers: [{ spec: { ...read, path: { club_id: club } }, answer: theirs }],
              });
            }
          }
          // One club for each table the gate let through, counted from the rows: the retry and the refused
          // bodies made none.
          if (gateOf(sessionNow, create.operation) === undefined) tablesThrough += 1;
          const [creations] = await db<{ n: number }[]>`
            SELECT count(*)::int AS n FROM app.memberships WHERE user_id = ${cell.viewer} AND origin = 'creator'`;
          const clubsMade = (creations?.n ?? 0) - createdBefore;
          if (made.length !== tablesThrough || clubsMade !== tablesThrough)
            wrong.push(
              `${state.name}, ${phase}: ${String(clubsMade)} clubs in the rows and ${String(made.length)} answered 201, by ${String(tablesThrough)} tables`,
            );
          // The roster's table (roster.ts): what the contract refuses of a proposal, a stale version, one person
          // proposed, its retry and another body under its key, each judged from the rows before the request;
          // then, for the revision a proposal made, who reads it, who makes its candidate's link and who
          // revokes it. Each request is one answer, counted and scanned.
          const byId = (id: string): Spec => {
            const found = specs.find((spec) => spec.operation.id === id);
            if (found === undefined) throw new Error(`the contract has no ${id}`);
            return found;
          };
          // `as` is the caller's own Authorization; null sends none, as a signed-out page does.
          const sendAs = async (spec: Spec, as?: string | null, key?: string | null): Promise<Answer> => {
            const request = render(spec);
            if (as === null) delete request.headers["authorization"];
            else if (as !== undefined) request.headers["authorization"] = as;
            if (key === null) delete request.headers["idempotency-key"];
            else if (key !== undefined) request.headers["idempotency-key"] = key;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            return answer;
          };
          // `as` is the account an answer was given to when it isn't the cell's viewer, null for a caller
          // with no session: the answer is scanned with that caller's own facts, read from the world as it is now.
          const judged = async (
            spec: Spec,
            answer: Answer,
            expected: Expected | string[],
            note: string,
            as?: string | null,
          ) => {
            const problems = Array.isArray(expected)
              ? expected
              : typeof expected === "function"
                ? expected(answer)
                : pinnedProblems(answer, expected);
            const step = {
              problems: problems.map((problem) => `${spec.operation.id}: ${problem} (${note})`),
              answers: [{ spec, answer }],
            };
            if (as === undefined) record(step);
            else {
              roster.otherAnswers += 1;
              const theirs = await factsOf(clubs, as, { accounts: [cell.w.dan.user], secrets: [...secrets] });
              scanner(wrong, `${state.name}, ${phase}`, () => theirs, now, counted)(step);
            }
          };
          const json = (spec: Spec, body: unknown): Spec => ({
            ...spec,
            headers: { ...spec.headers, "content-type": "application/json" },
            body: typeof body === "string" ? body : JSON.stringify(body),
          });
          const propose = byId("proposeRoster");
          const rosterGate = gateOf(sessionNow, propose.operation);
          const rosterVersion = clubRows.get(cell.w.club)?.rosterVersion ?? -1;
          if (rosterGate === undefined && viewerIn(schedule, cell.w.club, cell.viewer) !== undefined) {
            roster.memberPhases += 1;
            memberStates.add(state.name);
          }
          const label = `${named(cell.w, "Proposed")} ${String(index)}`;
          let proposalSaid: string | undefined;
          let revision: string | undefined;
          for (const one of proposeCases(rosterVersion, label)) {
            const sent = json(propose, one.body);
            const outcome = (version: number, people: number) =>
              proposalOutcome(schedule, clubRows, cell.w.club, cell.viewer, version, people);
            const before = one.expected === "proposal" ? outcome(rosterVersion, 1) : undefined;
            if (rosterGate === undefined && before === "created") roster.due += 1;
            roster.proposals += 1;
            const answer = await sendAs(sent, undefined, one.key);
            const problems: string[] = [];
            if (rosterGate !== undefined) problems.push(...pinnedProblems(answer, rosterGate));
            else if (typeof one.expected !== "string") problems.push(...pinnedProblems(answer, one.expected));
            else if (one.expected === "stale") {
              const stale = outcome(rosterVersion + 1, 1);
              if (stale === "created") problems.push("the judge's own stale version is the club's");
              else problems.push(...pinnedProblems(answer, stale));
            } else if (one.expected === "proposal") {
              if (before === undefined) throw new Error("the proposal's outcome wasn't judged before it was sent");
              if (before !== "created") problems.push(...pinnedProblems(answer, before));
              else {
                // The proposal changed the world: the facts and the rows are read again before it is judged.
                facts = await load();
                clubRows = await loadClubRows();
                rosterWorld = await loadRoster();
                const made = clubRows.get(cell.w.club)?.openRevision ?? "";
                const want = revisionFor(schedule, rosterWorld, made, cell.viewer, now);
                const rows = rosterWorld.revisions.get(made);
                if (want === undefined || rows === undefined)
                  problems.push("the proposer can't read the revision just made");
                else {
                  problems.push(...sameAnswer("the new revision", 201, want)(answer));
                  // What a new proposal must say whatever the rows say.
                  const newest = rows.candidates.at(-1);
                  if (rows.state !== "open" || rows.version !== 1)
                    problems.push("a new revision isn't open at version 1");
                  if (newest?.label !== label)
                    problems.push("a new revision's last candidate isn't the person proposed");
                  if (want["my_decision"] !== "approved")
                    problems.push("proposing isn't the proposer's approval (FQ60)");
                  if (rows.decisions.size !== 1)
                    problems.push("a new revision holds another decision than its proposer's");
                  if (clubRows.get(cell.w.club)?.rosterVersion !== rosterVersion + 1)
                    problems.push("a proposal didn't move the club's roster version by one");
                  const open = [...rosterWorld.revisions.values()].filter(
                    (one) => one.club === cell.w.club && one.state === "open",
                  );
                  if (open.length !== 1) problems.push(`${String(open.length)} open revisions after a proposal`);
                  revision = made;
                }
              }
              proposalSaid = said(answer);
            } else if (one.expected === "replay") {
              // A retry under its key is the first answer, byte for byte (T19), and makes no second revision.
              if (proposalSaid === undefined || proposalSaid !== said(answer))
                problems.push("a retry under its key got another answer than the first (T19)");
              const after = await loadRoster();
              if (after.revisions.size !== rosterWorld.revisions.size) problems.push("a retry made a revision");
            } else if (revision !== undefined) problems.push(...pinnedProblems(answer, IDEMPOTENCY_CONFLICT));
            else {
              const two = outcome(rosterVersion, 2);
              if (two === "created") problems.push("the judge's own second body would change the world");
              else problems.push(...pinnedProblems(answer, two));
            }
            await judged(sent, answer, problems, one.name);
          }
          if (revision !== undefined) {
            roster.revisions += 1;
            const made = revision;
            const candidate = rosterWorld.revisions.get(made)?.candidates.at(-1)?.id ?? "";
            const read: Spec = { ...byId("getRosterRevision"), path: { revision_id: made } };
            const link = json(
              { ...byId("createInvitation"), path: { club_id: cell.w.club } },
              { candidate_id: candidate },
            );
            // Who reads the revision: its proposer, another member it lists, and nobody of another club.
            const readByAll = async (note: string) => {
              await judged(read, await sendAs(read), revisionExpected(rosterSeen, made), `${note}, by its proposer`);
              await judged(read, await sendAs(read, outsider), NEUTRAL, `${note}, by someone of another club`);
              if (other !== undefined) {
                await judged(
                  read,
                  await sendAs(read, other.authorization),
                  revisionExpected(rosterSeen, made, other.account),
                  `${note}, by another member`,
                  other.account,
                );
              }
            };
            await readByAll("the new revision");
            // Who makes the candidate's link: nobody but the member who proposed the candidate (T14).
            await judged(link, await sendAs(link, outsider), NEUTRAL, "a link asked for by someone of another club");
            if (other !== undefined) {
              const theirs = linkOutcome(schedule, rosterWorld, cell.w.club, candidate, other.account);
              await judged(
                link,
                await sendAs(link, other.authorization),
                theirs === "made" ? ["the judge lets another member make the link"] : theirs,
                "a link asked for by another member",
                other.account,
              );
            }
            const key = randomUUID();
            const mine = linkOutcome(schedule, rosterWorld, cell.w.club, candidate, cell.viewer);
            const first = await sendAs(link, undefined, key);
            rosterWorld = await loadRoster();
            const linked = madeLink(first, rosterWorld, candidate, now);
            // The one answer that carries the token is scanned against the world that holds the link, before
            // the world keeps the token back; every later answer is scanned after.
            facts = await load();
            await judged(
              link,
              first,
              mine === "made" ? linked.problems : ["the judge refuses its proposer the link"],
              "a link",
            );
            if (linked.token !== undefined) {
              secrets.push(linked.token);
              roster.links += 1;
            }
            facts = await load();
            await judged(
              link,
              await sendAs(link, undefined, key),
              replayedLink(first),
              "the same link request again under its key",
            );
            const links = rosterWorld.links.size;
            if ((await loadRoster()).links.size !== links) wrong.push(`${state.name}, ${phase}: a retry made a link`);
            await readByAll("the revision with its candidate's link");
            // Who revokes it: the same member, each time; and the revision then says so to that member alone.
            const invitation = linked.id ?? freshId();
            const revoke: Spec = { ...byId("revokeInvitation"), path: { invitation_id: invitation } };
            await judged(revoke, await sendAs(revoke, outsider), NEUTRAL, "a revoke by someone of another club");
            if (other !== undefined) {
              await judged(
                revoke,
                await sendAs(revoke, other.authorization),
                revokeExpected(rosterSeen, invitation, other.account),
                "a revoke by another member",
                other.account,
              );
            }
            const revokedOnce = await sendAs(revoke);
            await judged(revoke, revokedOnce, revokeExpected(rosterSeen, invitation), "a revoke");
            rosterWorld = await loadRoster();
            if (rosterWorld.links.get(invitation)?.revoked !== true)
              wrong.push(`${state.name}, ${phase}: a revoke left the link's row as it was`);
            const revokedTwice = await sendAs(revoke);
            await judged(revoke, revokedTwice, revokeExpected(rosterSeen, invitation), "the same revoke again");
            if (said(revokedOnce) !== said(revokedTwice))
              wrong.push(`${state.name}, ${phase}: a repeated revoke got another answer`);
            await readByAll("the revision with its candidate's link revoked");
            // The club, which now names its open revision and has moved its roster version.
            const club = byId("getClub");
            counted.expectedAnswers += 1;
            record(await cellStep(app, club, clubExpected(clubSeen, cell.w.club)));

            // The invitation's table (invitation.ts): a new link for the candidate, held by someone of another
            // club, who previews it, accepts under another name (a new revision, FQ66), accepts that one and
            // waits; the members read, approve and decline; and the holder is told it didn't go ahead. Each
            // answer is judged from the rows before its request, and each step the table means to take is
            // held to the outcome it names, so a judge that agreed with a refusal would fail here. Another
            // member declines at the end, so no roster is applied in a cell: the club's members stay who
            // the cell's other rows expect (the roster applied is on Postgres, tests/src/db/accept-roster.test.ts,
            // and through the app in this file's last test).
            const reload = async () => {
              facts = await load();
              clubRows = await loadClubRows();
              rosterWorld = await loadRoster();
            };
            const where = `${state.name}, ${phase}, the invitation's table`;
            const meant = (step: string, got: unknown, want: unknown) => {
              if (got !== want) wrong.push(`${where}: ${step} was judged ${String(got)}, not ${String(want)}`);
            };
            const stateOf = (answer: Answer): unknown => {
              try {
                return (JSON.parse(answer.body) as Record<string, unknown>)["state"];
              } catch {
                return undefined;
              }
            };
            const relinked = await sendAs(link, undefined, randomUUID());
            rosterWorld = await loadRoster();
            const second = madeLink(relinked, rosterWorld, candidate, now);
            facts = await load();
            await judged(link, relinked, second.problems, "a new link after the revoke");
            const token = second.token;
            const linkId = second.id;
            // The second link's token is kept back from every later answer from here on, whether or not the table
            // runs: where it doesn't, the link stays live, and its revision open, for the rest of the cell.
            if (token !== undefined) {
              secrets.push(token);
              facts = await load();
            }
            if (other === undefined) {
              // Nobody else in the club has a session and an active account: the author left by a block, and the
              // star is gone, or has asked to delete their account and so has no session, though Ana's membership
              // is still active. The table needs another member to decline at the end, so it doesn't run here, and
              // the cells where it doesn't are counted and pinned after the roles.
              roster.alone += 1;
            } else if (token === undefined || linkId === undefined) {
              wrong.push(`${where}: no second link to run it with`);
            } else {
              roster.invitations += 1;
              const linkSeen = () => ({ schedule, roster: rosterWorld, now });
              const web = json(byId("previewInvitationWeb"), { token });
              const preview = json(byId("previewInvitation"), { token });
              const holder = elsewhere.account;
              const previewAs = async (who: "viewer" | "holder" | "other", want: string, note: string) => {
                const as = who === "viewer" ? undefined : who === "holder" ? outsider : other.authorization;
                const account = who === "viewer" ? cell.viewer : who === "holder" ? holder : other.account;
                const answer = await sendAs(preview, as);
                meant(note, stateOf(answer), want);
                await judged(
                  preview,
                  answer,
                  previewExpected(linkSeen, token, account),
                  note,
                  who === "viewer" ? undefined : account,
                );
              };
              const acceptAs = async (
                who: "viewer" | "holder",
                rev: string,
                version: number,
                want: string,
                note: string,
                key: string = randomUUID(),
              ): Promise<{ sent: Spec; answer: Answer }> => {
                const account = who === "holder" ? holder : cell.viewer;
                const name = who === "holder" ? elsewhere.name : (profile.name ?? "");
                const sent = json(byId("acceptInvitation"), { token, revision_id: rev, expected_version: version });
                const outcome = acceptOutcome(schedule, rosterWorld, token, account, name, rev, version, now);
                const answer = await sendAs(sent, who === "holder" ? outsider : undefined, key);
                let expected: Expected | string[];
                if (typeof outcome !== "string") {
                  expected = outcome;
                  meant(note, (JSON.parse(outcome.body) as { code: string }).code, want);
                } else {
                  meant(note, outcome, want);
                  await reload();
                  expected =
                    outcome === "changed" || outcome === "waiting"
                      ? sameAnswer("the acceptance", 200, { invitation_id: linkId, state: outcome })(answer)
                      : ["the judge says this acceptance joins, and the table applies no roster"];
                }
                await judged(sent, answer, expected, note, who === "holder" ? holder : undefined);
                return { sent, answer };
              };
              // A retry under its key is the first answer, byte for byte, whatever the rows say now (T19).
              const retried = async (first: { sent: Spec; answer: Answer }, key: string, note: string, as?: string) => {
                const answer = await sendAs(first.sent, as === undefined ? undefined : as, key);
                await judged(
                  first.sent,
                  answer,
                  said(answer) === said(first.answer)
                    ? []
                    : ["a retry under its key got another answer than the first (T19)"],
                  note,
                  as === outsider ? holder : as === undefined ? undefined : other.account,
                );
              };
              const decideAs = async (
                command: "approveRoster" | "declineRoster",
                who: "viewer" | "other",
                rev: string,
                version: number,
                want: string,
                note: string,
                key: string = randomUUID(),
              ): Promise<{ sent: Spec; answer: Answer }> => {
                const account = who === "viewer" ? cell.viewer : other.account;
                const sent = json({ ...byId(command), path: { revision_id: rev } }, { expected_version: version });
                const outcome = decisionOutcome(schedule, rosterWorld, rev, account, now, version);
                const before = rosterWorld.revisions.get(rev);
                const versionBefore = clubRows.get(cell.w.club)?.rosterVersion ?? -1;
                const answer = await sendAs(sent, who === "viewer" ? undefined : other.authorization, key);
                let expected: Expected | string[];
                if (typeof outcome !== "string") {
                  expected = outcome;
                  meant(note, (JSON.parse(outcome.body) as { code: string }).code, want);
                } else {
                  meant(note, outcome, want);
                  await reload();
                  const read = revisionFor(schedule, rosterWorld, rev, account, now);
                  const after = rosterWorld.revisions.get(rev);
                  const interval = viewerIn(schedule, cell.w.club, account) ?? "";
                  const problems =
                    read === undefined
                      ? ["whoever decided can't read the revision"]
                      : sameAnswer("the revision after the decision", 200, read)(answer);
                  const moved = (clubRows.get(cell.w.club)?.rosterVersion ?? -1) - versionBefore;
                  if (before === undefined || after === undefined) problems.push("the revision's rows are gone");
                  else if (outcome === "stands") {
                    if (after.state !== before.state || after.version !== before.version || moved !== 0)
                      problems.push("a decision that changes nothing changed the revision or the club");
                    if (after.decisions.size !== before.decisions.size)
                      problems.push("a decision that changes nothing wrote a decision");
                  } else if (command === "approveRoster") {
                    if (after.decisions.get(interval) !== "approved") problems.push("an approval wrote no approval");
                    if (after.decisions.size !== before.decisions.size + 1)
                      problems.push("an approval wrote another decision than its member's");
                    if (after.state !== "open" || after.version !== before.version || moved !== 0)
                      problems.push("an approval others still owe ended the revision or moved a version");
                  } else {
                    if (after.decisions.get(interval) !== "declined") problems.push("a decline wrote no decision");
                    if (after.state !== "did_not_go_ahead" || after.version !== before.version + 1)
                      problems.push("a decline didn't end the revision at its next version");
                    if (moved !== 1) problems.push("a decline didn't move the club's roster version by one");
                    if (after.candidates.some((one) => rosterWorld.candidates.get(one.id)?.state !== "ended"))
                      problems.push("a decline left one of the revision's candidates open");
                    if ((clubRows.get(cell.w.club)?.openRevision ?? null) !== null)
                      problems.push("a decline left the club an open revision");
                  }
                  expected = problems;
                }
                await judged(sent, answer, expected, note, who === "viewer" ? undefined : account);
                return { sent, answer };
              };
              const readAs = async (who: "viewer" | "other", rev: string, note: string) => {
                const spec: Spec = { ...byId("getRosterRevision"), path: { revision_id: rev } };
                const account = who === "viewer" ? cell.viewer : other.account;
                await judged(
                  spec,
                  await sendAs(spec, who === "viewer" ? undefined : other.authorization),
                  revisionExpected(rosterSeen, rev, account),
                  note,
                  who === "viewer" ? undefined : account,
                );
              };
              const versionOf = (rev: string) => rosterWorld.revisions.get(rev)?.version ?? -1;

              // The link, live: the signed-out page reads the inviter's name; its holder the exact roster; a
              // member of the club is told they are one, and can't accept with it.
              const live = await sendAs(web, null);
              if (live.status !== 200) wrong.push(`${where}: a live link's page got ${String(live.status)}`);
              await judged(web, live, webPreviewExpected(linkSeen, token), "a live link, signed out", null);
              // The page on tadayo.app reads the same answer, with the allowance alone (web-origin.ts). The
              // answer is held to the scanned one byte for byte, so it isn't scanned or counted again.
              const fromPage = async () => {
                const request = render(web);
                delete request.headers["authorization"];
                return answerOf(app, { ...request, headers: { ...request.headers, origin: "https://tadayo.app" } });
              };
              for (const problem of allowanceProblems(live, await fromPage()))
                wrong.push(`${where}: a live link from tadayo.app: ${problem}`);
              await previewAs("holder", "open", "a live link previewed by its holder");
              await previewAs("viewer", "joined", "a live link previewed by its proposer");
              await previewAs("other", "joined", "a live link previewed by another member");
              await acceptAs("viewer", made, versionOf(made), "NOT_FOUND", "a member accepting with a link");
              await acceptAs("holder", made, versionOf(made) + 1, "VERSION_CONFLICT", "accepting at a stale version");

              // Accepted under another name: a new revision under the holder's own name, which nobody has
              // approved or accepted (FQ66, FQ84); the retry is the first answer (T19).
              const acceptKey = randomUUID();
              const renamed = await acceptAs("holder", made, versionOf(made), "changed", "accepting", acceptKey);
              const next = clubRows.get(cell.w.club)?.openRevision ?? "";
              const nextRows = rosterWorld.revisions.get(next);
              if (rosterWorld.revisions.get(made)?.supersededBy !== next || next === made)
                wrong.push(`${where}: the revision accepted under another name isn't superseded by the open one`);
              if (nextRows?.candidates.find((one) => one.id === candidate)?.label !== elsewhere.name)
                wrong.push(`${where}: the new revision doesn't show the holder under their own name (FQ66)`);
              if (nextRows?.decisions.size !== 0 || nextRows.candidates.some((one) => one.acceptedWith !== null))
                wrong.push(`${where}: the new revision carries an approval or an acceptance (FQ84)`);
              if (rosterWorld.links.get(linkId)?.boundTo !== holder)
                wrong.push(`${where}: accepting didn't bind the link to its holder`);
              const rowsBefore = rosterWorld.revisions.size;
              await retried(renamed, acceptKey, "the same acceptance again under its key", outsider);
              if ((await loadRoster()).revisions.size !== rowsBefore) wrong.push(`${where}: a retry made a revision`);
              await previewAs("holder", "changed", "the changed roster previewed by its holder");
              // The members: the old revision names the new one, and takes no decision; the new one is read
              // by those it lists.
              await readAs("viewer", made, "the superseded revision, by its proposer");
              await decideAs(
                "approveRoster",
                "viewer",
                made,
                versionOf(made),
                "ROSTER_CHANGED",
                "approving a superseded revision",
              );
              await readAs("other", next, "the revision under the holder's name, by another member");

              // The holder accepts the roster under their own name, and waits: nothing says who has approved.
              await acceptAs("holder", next, versionOf(next), "waiting", "accepting the changed roster");
              if (
                rosterWorld.revisions.get(next)?.candidates.find((one) => one.id === candidate)?.acceptedWith !== linkId
              )
                wrong.push(`${where}: accepting left the candidate's row on the revision as it was`);
              await previewAs("holder", "waiting", "the accepted roster previewed by its holder");
              const used = await sendAs(web, null);
              await judged(web, used, NEUTRAL, "a used link, signed out", null);
              for (const problem of allowanceProblems(used, await fromPage()))
                wrong.push(`${where}: a used link from tadayo.app: ${problem}`);
              // The club's roster carries the open revision, as its member reads it.
              const members = byId("listMembers");
              counted.expectedAnswers += 1;
              record(await cellStep(app, members, membersExpected(membersSeen, cell.w.club)));
              if (membersSeen().openRevision(cell.w.club) === undefined)
                wrong.push(`${where}: the judge gives the proposer no open revision in the club's roster`);

              // The proposer approves, once: the retry is the first answer, and a second approval changes nothing.
              const approveKey = randomUUID();
              const approved = await decideAs(
                "approveRoster",
                "viewer",
                next,
                versionOf(next),
                "decides",
                "approving",
                approveKey,
              );
              await retried(approved, approveKey, "the same approval again under its key");
              await decideAs("approveRoster", "viewer", next, versionOf(next), "stands", "approving twice");
              // Another member declines: the revision ends for everyone, and nothing says who declined (T33).
              await decideAs("declineRoster", "other", next, versionOf(next), "decides", "declining");
              await previewAs("holder", "did_not_go_ahead", "the declined roster previewed by its holder");
              await acceptAs(
                "holder",
                next,
                versionOf(next) - 1,
                "VERSION_CONFLICT",
                "accepting a declined roster as it was",
              );
              await acceptAs("holder", next, versionOf(next), "NOT_FOUND", "accepting a declined roster");
              await decideAs("declineRoster", "viewer", next, versionOf(next), "stands", "declining a declined roster");
              await readAs("viewer", next, "the declined revision, by its proposer");
              counted.expectedAnswers += 2;
              record(await cellStep(app, club, clubExpected(clubSeen, cell.w.club)));
              record(await cellStep(app, members, membersExpected(membersSeen, cell.w.club)));
            }

            // Who removes the candidate (FQ148; the outside audit's A10): the member who proposed them, and nobody
            // else (T14). Someone of another club asks first, and another member where there is one; each gets the
            // neutral not-found, and the rows read again after them must show that neither moved anything (review
            // G1). Where the table ran, another member's decline has ended the candidate with its revision, so the
            // proposer's removal finds them removed and moves nothing. Where it couldn't, nobody else in the club has
            // a session, and the proposer's revision is left open, as it was before removing existed: a later phase's
            // proposals carry its candidates, and the last phase's leave meets it and ends it (FQ121; review G3). An
            // open candidate's removal is asked as each role in each state below ("who removes someone invited who
            // hasn't joined"). A repeat is the first answer, byte for byte, and moves nothing more. Each answer is
            // judged from the rows before its request, and what the removal wrote from the rows after.
            await reload();
            const remove: Spec = { ...byId("removeCandidate"), path: { candidate_id: candidate } };
            const removalRows = () =>
              canonical({
                candidate: rosterWorld.candidates.get(candidate),
                version: clubRows.get(cell.w.club)?.rosterVersion,
                open: clubRows.get(cell.w.club)?.openRevision,
                revisions: [...rosterWorld.revisions.values()].filter((one) => one.club === cell.w.club),
              });
            const beforeRefused = removalRows();
            await judged(remove, await sendAs(remove, outsider), NEUTRAL, "a removal by someone of another club");
            if (other !== undefined) {
              await judged(
                remove,
                await sendAs(remove, other.authorization),
                candidateRemovalExpected(rosterSeen, candidate, other.account),
                "a removal by another member",
                other.account,
              );
            }
            await reload();
            if (removalRows() !== beforeRefused)
              wrong.push(`${state.name}, ${phase}, the removal: a refused removal changed the roster's rows`);
            if (other === undefined) {
              roster.leftOpen += 1;
            } else {
              const versionBefore = clubRows.get(cell.w.club)?.rosterVersion ?? -1;
              const removable = candidateRemovalOutcome(schedule, rosterWorld, candidate, cell.viewer) === "removed";
              const removedOnce = await sendAs(remove);
              await judged(
                remove,
                removedOnce,
                removable
                  ? candidateRemovalExpected(rosterSeen, candidate)
                  : ["the judge refuses its proposer the removal"],
                "a removal",
              );
              await reload();
              if (removable) roster.removals += 1;
              const removedWhere = `${state.name}, ${phase}, the removal`;
              if (rosterWorld.candidates.get(candidate)?.state !== "ended")
                wrong.push(`${removedWhere}: the candidate isn't ended`);
              if ((clubRows.get(cell.w.club)?.rosterVersion ?? -1) !== versionBefore)
                wrong.push(`${removedWhere}: the removal of a candidate already ended moved the club's roster version`);
              if (
                [...rosterWorld.revisions.values()].some(
                  (one) => one.state === "open" && one.candidates.some((listed) => listed.id === candidate),
                )
              )
                wrong.push(`${removedWhere}: an open revision still lists the candidate`);
              const removedTwice = await sendAs(remove);
              await judged(
                remove,
                removedTwice,
                candidateRemovalExpected(rosterSeen, candidate),
                "the same removal again",
              );
              if (said(removedOnce) !== said(removedTwice)) wrong.push(`${removedWhere}: a repeat got another answer`);
              if ((await loadClubRows()).get(cell.w.club)?.rosterVersion !== clubRows.get(cell.w.club)?.rosterVersion)
                wrong.push(`${removedWhere}: a repeat moved the club's roster version`);
              await readByAll("the revision after its candidate's removal");
              counted.expectedAnswers += 1;
              record(await cellStep(app, club, clubExpected(clubSeen, cell.w.club)));
            }
          }
          const last = index === phases.length - 1;
          const scheduleGroups = new Map<string, string>();
          let previous: { key: string; said: string } | undefined;
          for (const one of scheduleCases(cell.targets.proposal, cell.viewer, last)) {
            const command = specs.find((spec) => spec.operation.id === one.command);
            if (command === undefined) throw new Error(`the contract has no ${one.command}`);
            const proposalId =
              one.proposal === "cell"
                ? cell.targets.proposal
                : one.proposal === "elsewhere"
                  ? elsewhere.proposal
                  : freshId();
            const before = schedule;
            const version = before.proposals.get(cell.targets.proposal)?.version ?? -1;
            const made = one.body(before, version);
            const sent: Spec = {
              ...command,
              path: { proposal_id: proposalId },
              body: typeof made === "string" ? made : JSON.stringify(made),
            };
            const request = render(sent);
            if (one.noKey === true) delete request.headers["idempotency-key"];
            if (one.again === true && previous !== undefined) request.headers["idempotency-key"] = previous.key;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            schedule = await loadSchedule();
            const problems: string[] = [];
            const gate = gateOf(sessionNow, command.operation);
            if (gate !== undefined) problems.push(...pinnedProblems(answer, gate));
            else if (one.refused !== undefined) problems.push(...pinnedProblems(answer, one.refused));
            else if (typeof made === "string") throw new Error(`${one.name}: a raw body needs its refusal`);
            else {
              const outcome = outcomeOf(before, one.command, proposalId, cell.viewer, made);
              if (outcome !== "ok") problems.push(...pinnedProblems(answer, outcome));
              else {
                const viewer = viewerIn(schedule, cell.w.club, cell.viewer);
                if (viewer === undefined) problems.push("the viewer lost the club by their own request");
                else {
                  problems.push(
                    ...sameBody(
                      "the proposal as the viewer now sees it",
                      proposalFor(schedule, proposalId, viewer),
                    )(answer),
                    ...changeProblems(before, schedule, one.command, proposalId, cell.viewer, made.weekdays),
                  );
                }
              }
              // A caller the proposal doesn't include gets the same bytes whatever they asked of it (T14). The
              // pinned neutral answer has already held each of them to one answer, so this can only fail if
              // that pin is ever loosened: it is kept as the group's own statement, not as the proof.
              if (one.group !== undefined && outcome !== "ok" && pinnedProblems(answer, NEUTRAL).length === 0) {
                const first = scheduleGroups.get(one.group);
                if (first === undefined) scheduleGroups.set(one.group, said(answer));
                else if (first !== said(answer)) problems.push("another answer than its group's (T14)");
              }
            }
            // A retry under its key is the first answer, byte for byte (T19).
            if (one.again === true && previous !== undefined && previous.said !== said(answer))
              problems.push("a retry under its key got another answer than the first (T19)");
            previous = { key: request.headers["idempotency-key"] ?? "", said: said(answer) };
            record({
              problems: problems.map((problem) => `${one.command}: ${problem} (${one.name})`),
              answers: [{ spec: sent, answer }],
            });
          }
          // The roster again, after whatever the viewer changed: a confirmation may have dated nobody's day
          // (no day is made here), but the last one applies the first days and moves the rows to the week's order.
          const rosterSpec = specs.find((spec) => spec.operation.id === "listMembers");
          if (rosterSpec === undefined) throw new Error("the contract has no listMembers");
          counted.expectedAnswers += 1;
          record(
            await cellStep(
              app,
              rosterSpec,
              gateOf(sessionNow, rosterSpec.operation) ?? membersExpected(membersSeen, cell.w.club),
            ),
          );
          // And the week again, after whatever the viewer changed.
          const week = specs.find((spec) => spec.operation.id === "getSchedule");
          if (week === undefined) throw new Error("the contract has no getSchedule");
          counted.expectedAnswers += 1;
          record(
            await cellStep(app, week, gateOf(sessionNow, week.operation) ?? weekExpected(scheduleSeen, cell.w.club)),
          );
          // The devices' table (device.ts), in every phase: what each role's sign-ins register and remove, each
          // judged from the rows before it, with the rows after it held to its answer (TECH-DESIGN section 6 (a) to
          // (e)). Two new sign-ins of the viewer's: the first registers a token, in uppercase as some phones print
          // it, and the same again; the second takes that token from it, in the sandbox, with a zone written in
          // another case; the first, which has ended, registers a new token; the other club's author's secret
          // comes with a token of the viewer's. Then the other club's author registers a new sign-in's token, and a
          // third sign-in of the viewer's takes it: one account's request ends another account's sign-in. Then
          // the second sign-in is removed by its secret alone, sent with the role's header and again with none,
          // and registers again. A role the gate stops gets the gate's answer to every registration, which changes
          // nothing; the removals are judged the same for every role, the route being public (T14). The secrets
          // and tokens, the other club's author's among them, join the values the scanner keeps back (T52).
          const register = specs.find((spec) => spec.operation.id === "registerDevice");
          const removal = specs.find((spec) => spec.operation.id === "removeDevice");
          if (register === undefined || removal === undefined)
            throw new Error("the contract has no registerDevice or removeDevice");
          const deviceGate = gateOf(sessionNow, register.operation);
          const devices = DEVICES.get(role.name) ?? { registered: 0, moved: 0, refused: 0, removed: 0, none: 0 };
          DEVICES.set(role.name, devices);
          const [firstSecret, secondSecret, thirdSecret, theirSecret] = [
            freshToken(),
            freshToken(),
            freshToken(),
            freshToken(),
          ];
          const deviceToken = randomBytes(32).toString("hex").toUpperCase();
          const [laterToken, ownToken, theirToken] = [
            randomBytes(32).toString("hex"),
            randomBytes(32).toString("hex"),
            randomBytes(32).toString("hex"),
          ];
          const theirBearer = await keys.signer.token(elsewhere.subject);
          secrets.push(
            firstSecret,
            secondSecret,
            thirdSecret,
            deviceToken,
            deviceToken.toLowerCase(),
            laterToken,
            ownToken,
            elsewhereDevice.secret,
            elsewhereDevice.token,
            theirSecret,
            theirToken,
            theirBearer,
          );
          facts = await load();
          const deviceRows = () =>
            deviceRowsOf(
              db as unknown as WorldTx,
              [firstSecret, secondSecret, thirdSecret, elsewhereDevice.secret, theirSecret].map(signInOf),
              [deviceToken, laterToken, ownToken, elsewhereDevice.token, theirToken],
              [cell.viewer, elsewhere.account],
            );
          const device = (secret: string, token: string, zone = "Europe/London", canonical = zone): DeviceRequest => ({
            secret,
            token,
            environment: "production",
            timezone: zone,
            canonical,
          });
          const registerStep = async (request: DeviceRequest, note: string) => {
            const before = await deviceRows();
            const outcome = registerOutcome(before, cell.viewer, request);
            const sent: Spec = {
              ...register,
              headers: { ...register.headers, "content-type": "application/json" },
              body: JSON.stringify({
                apns_token: request.token,
                apns_environment: request.environment,
                timezone: request.timezone,
                removal_secret: request.secret,
              }),
            };
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, render(sent));
            counted.bodies += 1;
            const after = await deviceRows();
            const problems =
              deviceGate === undefined
                ? [
                    ...takes(registerExpected(outcome, now), answer),
                    ...registeredProblems(before, after, cell.viewer, outcome, now),
                  ]
                : [
                    ...pinnedProblems(answer, deviceGate),
                    ...registeredProblems(before, after, cell.viewer, { kind: "refused" }, now),
                  ];
            if (deviceGate === undefined && outcome.kind === "registered") {
              devices.registered += 1;
              if (outcome.moved !== null) devices.moved += 1;
            } else if (deviceGate === undefined) devices.refused += 1;
            record({
              problems: problems.map((problem) => `registerDevice: ${problem} (${note})`),
              answers: [{ spec: sent, answer }],
            });
          };
          const removeStep = async (secret: string, headers: Readonly<Record<string, string>>, note: string) => {
            const before = await deviceRows();
            const outcome = removeOutcome(before, secret);
            const sent: Spec = {
              ...removal,
              headers: { ...headers, "content-type": "application/json" },
              body: JSON.stringify({ removal_secret: secret }),
            };
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, render(sent));
            counted.bodies += 1;
            const after = await deviceRows();
            const problems = [
              ...takes(removeExpected(outcome), answer),
              ...removedProblems(before, after, secret, now),
            ];
            devices[outcome] += 1;
            record({
              problems: problems.map((problem) => `removeDevice: ${problem} (${note})`),
              answers: [{ spec: sent, answer }],
            });
          };
          await registerStep(device(firstSecret, deviceToken), "a first sign-in's token");
          await registerStep(device(firstSecret, deviceToken), "the same registration again");
          await registerStep(
            { ...device(secondSecret, deviceToken, "asia/tokyo", "Asia/Tokyo"), environment: "sandbox" },
            "a second sign-in takes the token",
          );
          await registerStep(device(firstSecret, laterToken), "the first sign-in, ended, with a new token");
          await registerStep(device(elsewhereDevice.secret, ownToken), "the other club's author's secret");
          // The other club's author's own registration, through the app, before the viewer's third sign-in takes
          // its token; it isn't the viewer's request, so it isn't one of the table's.
          const theirs = await answerOf(app, {
            method: "PUT",
            url: "/v1/devices/current",
            headers: { authorization: bearer(theirBearer), "content-type": "application/json" },
            payload: JSON.stringify({
              apns_token: theirToken,
              apns_environment: "production",
              timezone: "Europe/London",
              removal_secret: theirSecret,
            }),
          });
          if (theirs.status !== 200)
            throw new Error(`the other club's author's new sign-in wasn't registered: ${theirs.body}`);
          await registerStep(device(thirdSecret, theirToken), "a third sign-in takes the other club's author's token");
          await removeStep(secondSecret, removal.headers, "the second sign-in removed, with the role's header");
          await removeStep(secondSecret, {}, "the same removal again, signed out");
          await registerStep(device(secondSecret, deviceToken), "the removed sign-in registers again");
          // The reservations' table (reservation.ts), in every phase, before the leave ends the club for the
          // viewer. First, Cleo's slot that lapsed before any phase (cleosLapsedSlot), whoever the viewer is;
          // then the slot the viewer held in the phase before is given back after it lapsed at the reveal, and
          // again (T18: the same state). Then, on the cell's day, three photos, three links and two
          // photos, each judged from the world's rows before it, the rows after it held to its answer (T3, T17,
          // T18); the first one's retry under its key, the same bytes when it held a slot (T19); another body
          // under that key, which conflicts when it held one and is judged afresh when it didn't, since a
          // refusal keeps nothing; and every slot held but the first given back while it is live.
          const reserve = specs.find((spec) => spec.operation.id === "createReservation");
          const release = specs.find((spec) => spec.operation.id === "releaseReservation");
          if (reserve === undefined || release === undefined)
            throw new Error("the contract has no createReservation or releaseReservation");
          const reserveGate = gateOf(sessionNow, reserve.operation);
          const releaseGate = gateOf(sessionNow, release.operation);
          facts = await load();
          const reserveAsk = async (media: MediaClass, key: string): Promise<{ sent: Spec; answer: Answer }> => {
            const sent: Spec = {
              ...reserve,
              headers: { ...reserve.headers, "content-type": "application/json" },
              body: JSON.stringify({ media_class: media }),
            };
            const request = render(sent);
            request.headers["idempotency-key"] = key;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            return { sent, answer };
          };
          const tellSlot = (operation: string, sent: Spec, answer: Answer, problems: string[], note: string) => {
            record({
              problems: problems.map((problem) => `${operation}: ${problem} (${note})`),
              answers: [{ spec: sent, answer }],
            });
          };
          // One request for a slot: judged from the rows before it, with the rows after it held to its answer.
          const reserveStep = async (media: MediaClass, key: string, note: string) => {
            const previous = facts;
            const outcome = reserveOutcome(previous.world, cell.viewer, cell.w.day, media, now);
            const { sent, answer } = await reserveAsk(media, key);
            facts = await load();
            const problems =
              reserveGate === undefined
                ? [
                    ...takes(reserveExpected(outcome), answer),
                    ...heldProblems(previous.world, facts.world, answer, outcome, now),
                  ]
                : pinnedProblems(answer, reserveGate);
            tellSlot("createReservation", sent, answer, problems, note);
            if (reserveGate === undefined && outcome.kind === "refused" && outcome.code in limits)
              limits[outcome.code as keyof typeof limits] += 1;
            if (reserveGate !== undefined || outcome.kind !== "held") return { answer, slot: undefined };
            slots.held += 1;
            const body = JSON.parse(answer.body) as { id?: unknown };
            return { answer, slot: typeof body.id === "string" ? body.id : undefined };
          };
          // The same request again under a key that kept a slot: the first answer, byte for byte, and no
          // reservation made or changed (T19).
          const replayStep = async (media: MediaClass, key: string, want: Answer | string, note: string) => {
            const previous = facts;
            const { sent, answer } = await reserveAsk(media, key);
            facts = await load();
            const problems =
              typeof want === "string"
                ? said(answer) === want
                  ? []
                  : ["a retry under its key got another answer than the first (T19)"]
                : pinnedProblems(answer, want);
            if (rowsSeen(facts.world.reservations) !== rowsSeen(previous.world.reservations))
              problems.push("a request under a key that kept a slot changed a reservation (T19)");
            tellSlot("createReservation", sent, answer, problems, note);
          };
          // A slot given back, judged from the rows before it, with the rows after it held to its answer.
          const giveBack = async (id: string, note: string) => {
            const previous = facts;
            const outcome = releaseOutcome(previous.world, cell.viewer, id, now);
            const sent: Spec = { ...release, path: { reservation_id: id } };
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, render(sent));
            facts = await load();
            const problems =
              releaseGate === undefined
                ? [
                    ...takes(releaseExpected(outcome), answer),
                    ...releasedProblems(previous.world, facts.world, id, outcome, now),
                  ]
                : pinnedProblems(answer, releaseGate);
            tellSlot("releaseReservation", sent, answer, problems, note);
            const ended = releaseGate === undefined && outcome.kind === "released" ? outcome.body.state : undefined;
            return { answer, ended };
          };
          const cleos = await giveBack(cell.cleos, "Cleo's slot, held as a member and lapsed before any phase");
          if (cleos.ended !== undefined) cleosSlot += 1;
          if (carried !== undefined) {
            const lapsed = await giveBack(
              carried,
              "the slot held in the phase before, lapsed at the reveal or consumed by the drop added under it",
            );
            if (lapsed.ended === "expired") slots.expired += 1;
            if (lapsed.ended === "consumed") slots.consumed += 1;
            const again = await giveBack(carried, "the lapsed slot given back again");
            if (said(again.answer) !== said(lapsed.answer))
              wrong.push(
                `${state.name}, ${phase}: a slot given back again got another answer than the first (spec 11)`,
              );
          }
          const tableKey = randomUUID();
          const heldNow: string[] = [];
          let first: { answer: Answer; slot: string | undefined } | undefined;
          for (const [n, media] of RESERVE_TABLE.entries()) {
            const step = await reserveStep(media, n === 0 ? tableKey : randomUUID(), `the table's ${String(n + 1)}`);
            if (n === 0) first = step;
            if (step.slot !== undefined) heldNow.push(step.slot);
          }
          const firstMedia = RESERVE_TABLE[0];
          if (first === undefined || firstMedia === undefined) throw new Error("the reservations' table is empty");
          const otherMedia: MediaClass = firstMedia === "photo" ? "external_video" : "photo";
          if (first.slot !== undefined) {
            await replayStep(firstMedia, tableKey, said(first.answer), "the first one again under its key");
            await replayStep(otherMedia, tableKey, IDEMPOTENCY_CONFLICT, "another body under the first one's key");
          } else {
            for (const [media, note] of [
              [firstMedia, "the first one again under its key, which kept nothing"],
              [otherMedia, "another body under the first one's key, which kept nothing"],
            ] as const) {
              const step = await reserveStep(media, tableKey, note);
              if (step.slot !== undefined) heldNow.push(step.slot);
            }
          }
          // The uploads' table (upload.ts), in every phase, after the reservations' table and before its slots are
          // given back. First, every upload the viewer made in an earlier phase, read, completed and asked for again
          // under its key: found while it lives and nobody's once it lapsed (T12, T14); ready once its bytes were in
          // and the worker prepared it; the retry the first answer while the slot's interval may still add to its day, with a new signed
          // upload only while the upload is pending and lives, and the neutral not-found once it may not (T19).
          // Then createUpload under slots that aren't the viewer's to upload under: Cleo's lapsed slot, Ben's slot
          // given back, the slot the viewer held in the phase before (lapsed at the reveal), a link's slot the table
          // holds, live, another member's photo slot, live while the day collects, another club's slot and an id
          // nobody has; each judged from the rows before it (T3, T4, T9, T14, T18) and making nothing (T19). Then,
          // under the first slot the table held, live: an upload made, with its signed upload (T12); its retry under
          // its key, a new URL for the same object (T19); another body under that key, which conflicts; another
          // upload under the same slot with a new key, which finds nothing, as the slot holds one photo (T17, T18);
          // the upload read; completed before its bytes are in Storage, which changes nothing; its bytes put;
          // completed, now preparing; completed again; the retry again, with no URL now; a new key again, which
          // still finds nothing; read again; and another member's read and completion of it, which find nothing and
          // change nothing (T9, T14). Then the worker prepares it, into ready, changing nothing else (spec 33), and
          // it is read, completed, retried under its key and under a new one, and read by another member again,
          // ready. Last, under the table's other photo slot when it holds one, an upload made and
          // left pending, its bytes never put, for the later phases to find, retry and fail to complete.
          const uploadSpec = (operationId: string): Spec => {
            const found = specs.find((spec) => spec.operation.id === operationId);
            if (found === undefined) throw new Error(`the contract has no ${operationId}`);
            return found;
          };
          const createUploadSpec = uploadSpec("createUpload");
          const getUploadSpec = uploadSpec("getUpload");
          const completeUploadSpec = uploadSpec("completeUpload");
          const createUploadGate = gateOf(sessionNow, createUploadSpec.operation);
          const getUploadGate = gateOf(sessionNow, getUploadSpec.operation);
          const completeUploadGate = gateOf(sessionNow, completeUploadSpec.operation);
          const uploadAsk = async (reservation: string, key: string, byteSize: number = PHOTO_BODY.byte_size) => {
            const sent: Spec = {
              ...createUploadSpec,
              headers: { ...createUploadSpec.headers, "content-type": "application/json" },
              body: JSON.stringify({ ...PHOTO_BODY, byte_size: byteSize, reservation_id: reservation }),
            };
            const request = render(sent);
            request.headers["idempotency-key"] = key;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            return { sent, answer };
          };
          // One createUpload: judged from the rows before it, with the rows after it held to its answer.
          const uploadStep = async (reservation: string, key: string, note: string) => {
            const previous = facts;
            const outcome = uploadOutcome(previous.world, cell.viewer, reservation, now);
            const { sent, answer } = await uploadAsk(reservation, key);
            facts = await load();
            const after = facts.world;
            const problems =
              createUploadGate === undefined
                ? [
                    ...takes(
                      uploadExpected(outcome, () => after),
                      answer,
                    ),
                    ...madeProblems(previous.world, after, answer, outcome),
                  ]
                : [
                    ...pinnedProblems(answer, createUploadGate),
                    ...(rowsSeen(after.uploads) === rowsSeen(previous.world.uploads)
                      ? []
                      : ["a refusal made an upload"]),
                  ];
            tellSlot("createUpload", sent, answer, problems, note);
            if (createUploadGate !== undefined) return { answer, made: undefined };
            if (outcome.kind === "refused" && outcome.code === "OCCURRENCE_CLOSED") uploads.closed += 1;
            if (outcome.kind !== "made") return { answer, made: undefined };
            uploads.made += 1;
            const body = JSON.parse(answer.body) as { id?: unknown };
            return { answer, made: typeof body.id === "string" ? body.id : undefined };
          };
          // getUpload of `id`, judged from the rows.
          const readUpload = async (id: string, note: string) => {
            const sent: Spec = { ...getUploadSpec, path: { upload_id: id } };
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, render(sent));
            const problems =
              getUploadGate === undefined
                ? takes(readExpected(facts.world, cell.viewer, id, now), answer)
                : pinnedProblems(answer, getUploadGate);
            tellSlot("getUpload", sent, answer, problems, note);
            return answer;
          };
          // completeUpload of `id`: judged from the rows before it and what Storage holds, with the rows after it
          // held to its answer.
          const completeUpload = async (id: string, note: string) => {
            const previous = facts;
            const outcome = completeOutcome(previous.world, cell.viewer, id, now, storage.objects);
            const sent: Spec = { ...completeUploadSpec, path: { upload_id: id } };
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, render(sent));
            facts = await load();
            const problems =
              completeUploadGate === undefined
                ? [
                    ...takes(completeExpected(outcome), answer),
                    ...completedProblems(previous.world, facts.world, outcome),
                  ]
                : [
                    ...pinnedProblems(answer, completeUploadGate),
                    ...(rowsSeen(facts.world.uploads) === rowsSeen(previous.world.uploads)
                      ? []
                      : ["a refusal changed an upload"]),
                  ];
            tellSlot("completeUpload", sent, answer, problems, note);
            if (completeUploadGate === undefined && outcome.kind === "status" && outcome.moves) uploads.preparing += 1;
          };
          // Another member's request for the viewer's upload: the neutral not-found, nothing changed, and the
          // answer scanned with that member's own facts.
          const byAnother = async (sent: Spec, note: string) => {
            if (other === undefined) return;
            const previous = facts;
            const request = render(sent);
            request.headers["authorization"] = other.authorization;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            facts = await load();
            const problems = pinnedProblems(answer, NEUTRAL);
            if (rowsSeen(facts.world.uploads) !== rowsSeen(previous.world.uploads))
              problems.push("another member's request changed an upload");
            const theirs = await factsOf(clubs, other.account, { accounts: [cell.w.dan.user], secrets: [...secrets] });
            scanner(
              wrong,
              `${state.name}, ${phase}`,
              () => theirs,
              now,
              counted,
            )({
              problems: problems.map((problem) => `${sent.operation.id}: ${problem} (${note})`),
              answers: [{ spec: sent, answer }],
            });
          };
          for (const earlier of madeUploads) {
            const answer = await readUpload(earlier.id, "an upload made in an earlier phase");
            if (getUploadGate === undefined && answer.status === 200) uploads.later += 1;
            await completeUpload(earlier.id, "an upload made in an earlier phase, completed again");
            const previous = facts;
            const { sent, answer: replay } = await uploadAsk(earlier.slot, earlier.key);
            facts = await load();
            const refused = replayOutcome(previous.world, cell.viewer, earlier.slot);
            const problems =
              createUploadGate !== undefined
                ? pinnedProblems(replay, createUploadGate)
                : refused !== undefined
                  ? pinnedProblems(replay, refused)
                  : replayProblems(earlier.answer, replay, previous.world, facts.world, now, storage.objects);
            if (
              (createUploadGate !== undefined || refused !== undefined) &&
              (rowsSeen(facts.world.uploads) !== rowsSeen(previous.world.uploads) ||
                rowsSeen(facts.world.reservations) !== rowsSeen(previous.world.reservations))
            )
              problems.push("a refused retry under its key made or changed an upload or a reservation (T19)");
            tellSlot("createUpload", sent, replay, problems, "an upload made in an earlier phase, again under its key");
            if (createUploadGate === undefined && refused === undefined && replay.status === 201) {
              uploads.replayed += 1;
              if ("signed_upload" in (JSON.parse(replay.body) as object)) uploads.signedLater += 1;
            }
          }
          const linkSlot = heldNow.find((one) => facts.world.reservations.get(one)?.media === "external_video");
          for (const [slot, note] of [
            [cell.cleos, "Cleo's slot, held as a member and lapsed before any phase"],
            [cell.targets.reservation, "Ben's slot, given back"],
            [carried, "the slot held in the phase before, lapsed at the reveal"],
            [linkSlot, "a link's slot the table holds, live"],
            [cell.othersLive, "another member's photo slot, live while the day collects"],
            [elsewhere.reservation, "another club's slot"],
            [freshId(), "a slot nobody has"],
          ] as const) {
            if (slot === undefined) continue;
            await uploadStep(slot, randomUUID(), note);
            if (slot === linkSlot) uploads.linkSlots += 1;
          }
          const photoSlot = first.slot;
          // The upload made under that slot in this phase, once the worker made it ready: the commit's table adds it.
          let readyNow: string | undefined;
          if (photoSlot !== undefined) {
            const uploadKey = randomUUID();
            const made = await uploadStep(photoSlot, uploadKey, "an upload under the first slot the table held, live");
            const id = made.made;
            if (id !== undefined) {
              madeUploads.push({ id, key: uploadKey, slot: photoSlot, answer: made.answer });
              const again = async (note: string): Promise<Answer> => {
                const previous = facts;
                const { sent, answer } = await uploadAsk(photoSlot, uploadKey);
                facts = await load();
                tellSlot(
                  "createUpload",
                  sent,
                  answer,
                  replayProblems(made.answer, answer, previous.world, facts.world, now, storage.objects),
                  note,
                );
                return answer;
              };
              await again("the upload again under its key, pending");
              {
                const previous = facts;
                const { sent, answer } = await uploadAsk(photoSlot, uploadKey, PHOTO_BODY.byte_size + 1);
                facts = await load();
                const problems = pinnedProblems(answer, IDEMPOTENCY_CONFLICT);
                if (rowsSeen(facts.world.uploads) !== rowsSeen(previous.world.uploads))
                  problems.push("another body under the upload's key changed an upload (T19)");
                tellSlot("createUpload", sent, answer, problems, "another body under the upload's key");
              }
              await uploadStep(
                photoSlot,
                randomUUID(),
                "another upload under the same slot, a new key, while it's pending",
              );
              await readUpload(id, "the upload made, read");
              await completeUpload(id, "the upload completed before its bytes are in Storage");
              const object = facts.world.uploads.get(id)?.objectKey;
              if (object === undefined) wrong.push(`${state.name}, ${phase}: the upload made has no object`);
              else {
                storage.put(object);
                workerStorage.originals.set(object, photo);
              }
              // Its bytes in, not yet completed: Storage signs nothing for them, so the retry gets no URL.
              const bytesIn = await again("the upload again under its key, its bytes in Storage, not completed");
              if (bytesIn.status === 201 && !("signed_upload" in (JSON.parse(bytesIn.body) as object)))
                uploads.unsigned += 1;
              await completeUpload(id, "the upload completed with its bytes in Storage");
              await completeUpload(id, "the upload completed again");
              await again("the upload again under its key, preparing");
              await uploadStep(
                photoSlot,
                randomUUID(),
                "another upload under the same slot, a new key, while it's preparing",
              );
              await readUpload(id, "the upload read, preparing");
              await byAnother(
                { ...getUploadSpec, path: { upload_id: id } },
                "another member reads the viewer's upload",
              );
              await byAnother(
                { ...completeUploadSpec, path: { upload_id: id } },
                "another member completes the viewer's upload",
              );
              // The worker prepares it (`prepared`), changing that upload alone, to ready. From here on the scanner
              // looks for its renditions' keys and its version in every answer, as for every object and version in
              // the world (factsOf); and the upload is read, completed and asked for again ready, as it is in every
              // later phase.
              if (facts.world.uploads.get(id)?.state === "preparing") {
                const previous = facts;
                const outcome = await prepared(id);
                facts = await load();
                for (const [other, row] of previous.world.uploads) {
                  const after = facts.world.uploads.get(other);
                  const want = other === id ? { ...row, state: "ready" } : row;
                  if (JSON.stringify(after) !== JSON.stringify(want))
                    wrong.push(
                      `${state.name}, ${phase}: the worker's preparation left the upload ${other} as ${JSON.stringify(after)}`,
                    );
                }
                if (outcome.outcome === "ready") {
                  uploads.ready += 1;
                  readyNow = id;
                }
                await readUpload(id, "the upload read, ready");
                await completeUpload(id, "the upload completed once ready");
                await again("the upload again under its key, ready");
                await uploadStep(
                  photoSlot,
                  randomUUID(),
                  "another upload under the same slot, a new key, once it's ready",
                );
                await byAnother(
                  { ...getUploadSpec, path: { upload_id: id } },
                  "another member reads the viewer's ready upload",
                );
              }
            }
          }
          const otherPhoto = heldNow.find(
            (one) => one !== photoSlot && facts.world.reservations.get(one)?.media === "photo",
          );
          if (otherPhoto !== undefined) {
            const otherKey = randomUUID();
            const left = await uploadStep(
              otherPhoto,
              otherKey,
              "an upload under the table's other photo slot, left pending",
            );
            if (left.made !== undefined)
              madeUploads.push({ id: left.made, key: otherKey, slot: otherPhoto, answer: left.answer });
          }
          for (const slot of heldNow.filter((one) => one !== first.slot)) {
            const given = await giveBack(slot, "a slot held in the table, given back while it is live");
            if (given.ended === "released") slots.released += 1;
          }
          // The commit's table (drop.ts), in every phase, after the uploads' table and before the slot the
          // reservations' table held first is carried to the next phase. First, every drop the viewer added in an
          // earlier phase, asked for again under its key: the first answer, byte for byte but for the day's star, named
          // as the world names them now (FQ139), while the viewer may still add to the day, the day revealed or closed
          // (T19), and the neutral not-found once they may not.
          // Then bodies that name nothing the viewer may add: Ben's upload still pending under the slot Ben gave
          // back, the world's drop's photo (Ben's, already in that drop), the viewer's two avatars, another club's
          // upload, an upload nobody has and a link (no source can be named yet); then each upload the viewer made
          // in an earlier phase, and the one left pending in this one, under a new key. Each is judged from the
          // rows before it, with the rows after it held to its answer (T3, T4, T9, T12, T14, T21). Last, in the
          // phase the worker made the viewer's upload ready: that upload under its slot, with a caption and the
          // slot's id, added (T8, T15, T17, T20); its retry under its key, the same bytes; another caption under
          // that key, IDEMPOTENCY_CONFLICT; the same upload under a new key, DUPLICATE_DROP with the drop just
          // added (T21); and another member's commit of it, which finds nothing and changes nothing (T9, T14).
          const createDropSpec = uploadSpec("createDrop");
          const dropGate = gateOf(sessionNow, createDropSpec.operation);
          const loadDropRows = () => dropRowsOf(db as unknown as WorldTx, clubs);
          let dropRows = await loadDropRows();
          facts = await load();
          const dropWorld = (): DropWorld => ({ world: facts.world, rows: dropRows });
          const reloadDrops = async () => {
            facts = await load();
            dropRows = await loadDropRows();
          };
          const dropBody = (ask: CommitAsk, caption?: string): string =>
            JSON.stringify({
              ...(ask.reservation === undefined ? {} : { reservation_id: ask.reservation }),
              media:
                ask.media.kind === "photo"
                  ? { kind: "photo", upload_id: ask.media.upload }
                  : { kind: "external_video", source_id: ask.media.source },
              ...(caption === undefined ? {} : { caption }),
            });
          const dropAsk = async (body: string, key: string, authorization?: string) => {
            const sent: Spec = {
              ...createDropSpec,
              headers: { ...createDropSpec.headers, "content-type": "application/json" },
              body,
            };
            const request = render(sent);
            request.headers["idempotency-key"] = key;
            if (authorization !== undefined) request.headers["authorization"] = authorization;
            counted.expectedBodies += 1;
            counted.expectedAnswers += 1;
            const answer = await answerOf(app, request);
            counted.bodies += 1;
            return { sent, answer };
          };
          // One commit: judged from the rows before it, with the rows after it held to its answer.
          const commitStep = async (ask: CommitAsk, caption: string | undefined, key: string, note: string) => {
            const previous = dropWorld();
            const outcome = commitOutcome(previous, cell.viewer, ask, now);
            const { sent, answer } = await dropAsk(dropBody(ask, caption), key);
            await reloadDrops();
            const after = dropWorld();
            const problems =
              dropGate === undefined
                ? [
                    ...takes(
                      commitExpected(outcome, () => after),
                      answer,
                    ),
                    ...committedProblems(previous, after, answer, outcome, caption),
                  ]
                : [...pinnedProblems(answer, dropGate), ...unchangedProblems(previous, after)];
            tellSlot("createDrop", sent, answer, problems, note);
            if (dropGate !== undefined) return { answer, outcome: undefined };
            if (outcome.kind === "added") drops.added += 1;
            if (outcome.kind === "refused" && outcome.code === "DUPLICATE_DROP") drops.duplicates += 1;
            if (outcome.kind === "refused" && outcome.code === "OCCURRENCE_CLOSED") drops.closed += 1;
            if (outcome.kind === "pinned" && outcome.answer.body === '{"code":"MEDIA_NOT_READY"}') drops.notReady += 1;
            return { answer, outcome };
          };
          // A request under a key that added a drop: `want`, the first answer's text or a pinned answer, and
          // nothing made or changed (T19).
          const dropAgain = async (body: string, key: string, want: Answer | string, note: string) => {
            const previous = dropWorld();
            const { sent, answer } = await dropAsk(body, key);
            await reloadDrops();
            const problems =
              typeof want === "string"
                ? said(answer) === want
                  ? []
                  : ["a retry under its key got another answer than the first (T19)"]
                : pinnedProblems(answer, want);
            problems.push(...unchangedProblems(previous, dropWorld()));
            tellSlot("createDrop", sent, answer, problems, note);
            return answer;
          };
          for (const earlier of madeDrops) {
            const still = adderOf(facts.world, cell.viewer, cell.w.day) === earlier.interval;
            const answer = await dropAgain(
              earlier.body,
              earlier.key,
              dropGate ?? (still ? replayExpected(facts.world, cell.w.day, earlier.answer) : NEUTRAL),
              "a drop added in an earlier phase, again under its key",
            );
            if (dropGate === undefined && still && answer.status === 201) drops.replayed += 1;
          }
          const photoAsk = (upload: string, reservation?: string): CommitAsk => ({
            day: cell.w.day,
            media: { kind: "photo", upload },
            ...(reservation === undefined ? {} : { reservation }),
          });
          for (const [ask, note] of [
            [photoAsk(cell.targets.upload), "Ben's upload, pending under the slot Ben gave back"],
            [photoAsk(cell.photo), "the world's drop's photo, Ben's, already in that drop"],
            [photoAsk(cell.ready.id), "the viewer's ready avatar"],
            [photoAsk(cell.pending), "the viewer's pending avatar"],
            [photoAsk(elsewhere.upload), "another club's upload"],
            [photoAsk(freshId()), "an upload nobody has"],
            [
              { day: cell.w.day, media: { kind: "external_video", source: freshId() } },
              "a link, which no source can name yet",
            ],
          ] as const satisfies readonly (readonly [CommitAsk, string])[]) {
            await commitStep(ask, undefined, randomUUID(), note);
          }
          for (const earlier of madeUploads.filter((one) => one.id !== readyNow)) {
            await commitStep(photoAsk(earlier.id), undefined, randomUUID(), "an upload the viewer made, a new key");
          }
          if (readyNow !== undefined && photoSlot !== undefined) {
            const ask = photoAsk(readyNow, photoSlot);
            const caption = `${named(cell.w, "The ferry at dawn")} ${state.name}`;
            const key = randomUUID();
            const one = await commitStep(ask, caption, key, "the ready upload under its slot, added");
            const interval = one.outcome?.kind === "added" ? one.outcome.interval : undefined;
            if (interval !== undefined) {
              madeDrops.push({ key, body: dropBody(ask, caption), interval, answer: one.answer });
              const again = await dropAgain(
                dropBody(ask, caption),
                key,
                replayExpected(facts.world, cell.w.day, one.answer),
                "the drop added, again under its key",
              );
              if (again.status === 201) drops.replayed += 1;
              const conflict = await dropAgain(
                dropBody(ask, `${caption}, changed`),
                key,
                IDEMPOTENCY_CONFLICT,
                "another caption under the drop's key",
              );
              if (pinnedProblems(conflict, IDEMPOTENCY_CONFLICT).length === 0) drops.conflicts += 1;
              await commitStep(ask, caption, randomUUID(), "the same upload under a new key");
              // Another member's commit of the viewer's upload: judged as theirs, changing nothing, and the
              // answer scanned with that member's own facts.
              if (other !== undefined) {
                const previous = dropWorld();
                const outcome = commitOutcome(previous, other.account, photoAsk(readyNow), now);
                const { sent, answer } = await dropAsk(dropBody(photoAsk(readyNow)), randomUUID(), other.authorization);
                await reloadDrops();
                const problems = [
                  ...takes(
                    commitExpected(outcome, () => dropWorld()),
                    answer,
                  ),
                  ...committedProblems(previous, dropWorld(), answer, outcome, undefined),
                  ...(outcome.kind === "pinned" && outcome.answer === NEUTRAL
                    ? []
                    : ["the judge lets another member add the viewer's upload"]),
                ];
                const theirs = await factsOf(clubs, other.account, {
                  accounts: [cell.w.dan.user],
                  secrets: [...secrets],
                });
                scanner(
                  wrong,
                  `${state.name}, ${phase}`,
                  () => theirs,
                  now,
                  counted,
                )({
                  problems: problems.map(
                    (problem) => `createDrop: ${problem} (another member adds the viewer's upload)`,
                  ),
                  answers: [{ spec: sent, answer }],
                });
                drops.others += 1;
              }
            }
          }
          // After the commit's table, while the day collects, each request judged from the rows before it as the
          // reservations' table's are, and each slot it holds given back while it is live: a link, given back at once,
          // then a photo and a photo again. The table met a friend's photo limit and the star's link limit with slots
          // alone, and counted the drops already in the day only toward the whole (Ben's two for the author, Cleo's
          // link for the member in the audience); here they count toward a friend's limits too, the one the commit's
          // table added among them (review round 3, F3 and F4). So a friend with a link in the day is refused another
          // at the friend's one (EXTERNAL_LIMIT) though the three aren't full, and a friend with the photo just added
          // and room left holds one more and is refused the next at the friend's two (PHOTO_LIMIT).
          if (phase === "collecting") {
            const link = await reserveStep("external_video", randomUUID(), "a link after the commit's table");
            if (link.slot !== undefined) {
              const given = await giveBack(link.slot, "the link's slot after the commit's table, given back at once");
              if (given.ended === "released") slots.released += 1;
            }
            const afterCommit: string[] = [];
            for (const note of ["a photo after the commit's table", "a photo after the commit's table, again"]) {
              const step = await reserveStep("photo", randomUUID(), note);
              if (step.slot !== undefined) afterCommit.push(step.slot);
            }
            for (const slot of afterCommit) {
              const given = await giveBack(slot, "a slot held after the commit's table, given back while it is live");
              if (given.ended === "released") slots.released += 1;
            }
          }
          // Home's own rows, read again: the open day's page and the recent days hold the drop added.
          homeRows = await loadHomeRows();
          carried = first.slot;
          // The leave (leave.ts), last of all in the cell's last phase, since it ends what every other row
          // reads: the viewer leaves the cell's club with a choice, judged from the rows before and after; the
          // retry is the first answer; a new key, and each read of the club, then find nothing (T14).
          if (last) {
            const leave = specs.find((spec) => spec.operation.id === "leaveClub");
            if (leave === undefined) throw new Error("the contract has no leaveClub");
            const choice: Choice = STATES.indexOf(state) % 2 === 0 ? "keep" : "withdraw";
            const sent: Spec = {
              ...leave,
              headers: { ...leave.headers, "content-type": "application/json" },
              body: JSON.stringify({ contributions: choice }),
            };
            const ask = async (key: string): Promise<Answer> => {
              const request = render(sent);
              request.headers["idempotency-key"] = key;
              counted.expectedBodies += 1;
              counted.expectedAnswers += 1;
              const answer = await answerOf(app, request);
              counted.bodies += 1;
              return answer;
            };
            const tell = (answer: Answer, problems: string[], note: string) => {
              record({
                problems: problems.map((problem) => `leaveClub: ${problem} (${note})`),
                answers: [{ spec: sent, answer }],
              });
            };
            const leaveGate = gateOf(sessionNow, leave.operation);
            const outcome = leaveGate ?? leaveOutcome(schedule, cell.w.club, cell.viewer);
            const before = { schedule, roster: rosterWorld, clubs: clubRows };
            // Whether the viewer reads the cell's revision now: its judge refuses the neutral not-found.
            const revisionNow = revisionExpected(rosterSeen, cell.targets.revision);
            const readRevision =
              (typeof revisionNow === "function" ? revisionNow(NEUTRAL) : pinnedProblems(NEUTRAL, revisionNow)).filter(
                (problem) => !problem.startsWith("the headers in another order"),
              ).length > 0;
            const key = randomUUID();
            const contributionsBefore = await loadContributions();
            const first = await ask(key);
            left.asked += 1;
            const contributionsAfter = await loadContributions();
            facts = await load();
            schedule = await loadSchedule();
            clubRows = await loadClubRows();
            rosterWorld = await loadRoster();
            const after = { schedule, roster: rosterWorld, clubs: clubRows };
            if (typeof outcome !== "string") {
              tell(first, pinnedProblems(first, outcome), "a leave by someone the club answers nothing");
              if (canonical(after.clubs.get(cell.w.club)) !== canonical(before.clubs.get(cell.w.club)))
                wrong.push(`${state.name}, ${phase}: a refused leave changed the club's rows`);
              if (rowsSeen(after.schedule.members) !== rowsSeen(before.schedule.members))
                wrong.push(`${state.name}, ${phase}: a refused leave changed a membership`);
              // Judged as a leave by nobody that kept everything: no row may change.
              for (const problem of contributionProblems(
                contributionsBefore,
                contributionsAfter,
                cell.w.club,
                "",
                now,
                "keep",
              ))
                wrong.push(`${state.name}, ${phase}: a refused leave changed a contribution: ${problem}`);
            } else {
              left.left += 1;
              if (readRevision) left.revisions += 1;
              if ((before.clubs.get(cell.w.club)?.openRevision ?? null) !== null) left.metOpen += 1;
              const [row] = await db<
                { state: string; left_at: Temporal.Instant | null; contributions: string | null; name: string | null }[]
              >`
                SELECT state, left_at, contributions, ended_display_name AS name
                  FROM app.memberships WHERE interval_id = ${outcome}`;
              const membership: MembershipRow | undefined =
                row === undefined
                  ? undefined
                  : { state: row.state, leftAt: row.left_at, contributions: row.contributions, endedName: row.name };
              tell(
                first,
                [
                  ...leftExpected(cell.w.club, now, choice)(first),
                  ...leaveProblems(before, after, cell.w.club, outcome, membership, now, choice),
                  ...contributionProblems(
                    contributionsBefore,
                    contributionsAfter,
                    cell.w.club,
                    outcome,
                    now,
                    choice,
                    left,
                  ),
                  ...firstDaysProblems(before.schedule, after.schedule, cell.w.club, outcome),
                  ...weekChangeProblems(
                    before.schedule,
                    after.schedule,
                    cell.w.club,
                    await changeDatesAt(db, cell.w.club, now),
                  ),
                ],
                "the viewer's own leave",
              );
              const again = await ask(key);
              tell(
                again,
                [
                  ...(said(again) === said(first)
                    ? []
                    : ["a retry under its key got another answer than the first (T19)"]),
                  ...contributionProblems(
                    contributionsAfter,
                    await loadContributions(),
                    cell.w.club,
                    "",
                    now,
                    "keep",
                  ).map((problem) => `the retry changed a contribution: ${problem}`),
                ],
                "the same leave again under its key",
              );
            }
            // Whoever asked, the club now answers them as the rows say: nothing, to someone who left, and the
            // refused leave changes no contribution.
            const beforeAfresh = await loadContributions();
            const afresh = await ask(randomUUID());
            tell(
              afresh,
              [
                ...pinnedProblems(afresh, leaveGate ?? (typeof outcome === "string" ? NEUTRAL : outcome)),
                ...contributionProblems(beforeAfresh, await loadContributions(), cell.w.club, "", now, "keep").map(
                  (problem) => `the leave under a new key changed a contribution: ${problem}`,
                ),
              ],
              "a leave under a new key afterwards",
            );
            for (const [id, expected] of [
              ["getClub", () => clubExpected(clubSeen, cell.w.club)],
              ["getHome", () => homeExpected(homeSeen, cell.w.club)],
              ["listMembers", () => membersExpected(membersSeen, cell.w.club)],
              ["getSchedule", () => weekExpected(scheduleSeen, cell.w.club)],
              ["getRosterRevision", () => revisionExpected(rosterSeen, cell.targets.revision)],
            ] as const) {
              const spec = specs.find((one) => one.operation.id === id);
              if (spec === undefined) throw new Error(`the contract has no ${id}`);
              counted.expectedAnswers += 1;
              const want = gateOf(sessionNow, spec.operation) ?? expected();
              // The judge must take the neutral not-found itself, which no 200 it could ask for would.
              // (The constant has no Date header, so its headers' order is the one thing set aside.)
              const neutral = (typeof want === "function" ? want(NEUTRAL) : pinnedProblems(NEUTRAL, want)).filter(
                (problem) => !problem.startsWith("the headers in another order"),
              );
              if (typeof outcome === "string" && neutral.length > 0)
                wrong.push(
                  `${state.name}, ${phase}: the judge of ${id} still gives the club to someone who left: ${neutral.join("; ")}`,
                );
              record(await cellStep(app, spec, want));
            }
          }
        }
      }
      console.log(`${role.name}: ${String(counted.cells)} cells run, ${String(counted.answers)} answers scanned`);
      console.log(`${role.name}, the roster's table: ${JSON.stringify(roster)}`);
      expect({ count: wrong.length, first: wrong.slice(0, 40) }).toEqual({ count: 0, first: [] });
      // Every cell ran: the contract's 90 requests a world (each operation for each drop it names, with each value of a
      // required enum, and again with its optional ids), in each state and each phase the role has. And every answer was scanned, with the manipulated and guessed requests and the bodies.
      const specsPerWorld = operations.reduce(
        (sum, operation) => sum + specsFor(operation, elsewhere, "Bearer x").length,
        0,
      );
      expect(specsPerWorld).toBe(REQUESTS_PER_WORLD);
      expect(counted.cells).toBe(STATES.length * phases.length * REQUESTS_PER_WORLD);
      expect(counted.bodies).toBe(counted.expectedBodies);
      // In every phase of every state: createClub's eight bodies and the roster's eight proposals.
      expect(counted.bodies).toBeGreaterThanOrEqual(STATES.length * phases.length * 16);
      // The roster's table ran, for every role: its eight proposals in every phase of every state. Every
      // proposal the judge said must make a revision made one. A viewer who is a member the club answers in
      // some phase of a state proposes in the first such phase at least (a later phase may find the club
      // full; a suspended club answers nobody, so it is no such state). Every revision got its link, and each
      // was read, linked and revoked by another member too (three reads, one link, one revoke: five answers a
      // revision), before the invitation's table and the removal gave them theirs.
      ROSTER_TABLES.set(role.name, roster);
      // The leave ran once in every state, and the roles it left for are named in the test below.
      expect(left.asked).toBe(STATES.length);
      LEAVES.set(role.name, left.left);
      LEAVES_MET_OPEN.set(role.name, left.metOpen);
      REVISIONS_LOST.set(role.name, left.revisions);
      CONTRIBUTIONS_SETTLED.set(role.name, { withdrawn: left.withdrawn, slotsEnded: left.slotsEnded });
      console.log(`${role.name}, the leave: ${JSON.stringify(left)}`);
      SLOTS.set(role.name, slots);
      CLEOS_SLOT.set(role.name, cleosSlot);
      LIMITS.set(role.name, limits);
      console.log(`${role.name}, the reservations' table: ${JSON.stringify(slots)}`);
      UPLOADS.set(role.name, uploads);
      console.log(`${role.name}, the uploads' table: ${JSON.stringify(uploads)}`);
      DROPS.set(role.name, drops);
      console.log(`${role.name}, the commit's table: ${JSON.stringify(drops)}`);
      expect(roster.proposals).toBe(STATES.length * phases.length * proposeCases(0, "x").length);
      expect(roster.revisions).toBe(roster.due);
      expect(roster.memberPhases > 0).toBe(memberStates.size > 0);
      expect(roster.revisions).toBeGreaterThanOrEqual(memberStates.size);
      if (roster.memberPhases === 0) expect(roster.revisions).toBe(0);
      expect(roster.links).toBe(roster.revisions);
      expect(roster.invitations).toBe(roster.revisions - roster.alone);
      expect(roster.otherAnswers).toBe(roster.invitations * (5 + INVITATION_OTHER_ANSWERS + REMOVAL_OTHER_ANSWERS));
      // Every revision whose invitation's table ran had its candidate, ended by that table's decline, removed again by
      // its proposer at the end of its phase, which found them removed and moved nothing (FQ148). Where nobody else
      // could run the table, the revision was left open, for the last phase's leave to meet (FQ121; review G3).
      expect(roster.removals).toBe(roster.invitations);
      expect(roster.leftOpen).toBe(roster.alone);
      expect(counted.answers).toBe(counted.expectedAnswers);
      expect(malformed.size).toBeGreaterThan(0);
    });
  }
});

describe("the roster's table ran (tests/src/privacy/roster.ts)", () => {
  it("made revisions and links for the seven roles who are members the club answers, and for no other role", () => {
    // Counted here apart from the judges: a table skipped whole would balance every other count. This reads
    // what the role tests above left, so it holds only when the whole file runs, in its order: under `-t`
    // for one role, or after a role's test failed before it stored its table, it fails too.
    expect(ROSTER_TABLES.size).toBe(ROLES.length);
    const made = [...ROSTER_TABLES].filter(([, table]) => table.revisions > 0).map(([name]) => name);
    expect(made).toEqual([
      "author",
      "star",
      "member in the audience",
      "member who joined after the commit (T8)",
      "rejoined member, a new interval (T8)",
      "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)",
      "blocked: Cleo blocked the author, both still members",
    ]);
    // The cells where nobody else in the club has a session and an active account, so the invitation's table, which
    // needs another member to decline at the end, didn't run: once the author has blocked Cleo and left by the block,
    // the two states that take the star away leave nobody else with a session and an active account, in each of the
    // role's three phases. The star gone has left; the star deleting has no session, though Ana's membership is still
    // active. Every other role, and that role in every other state, ran it.
    expect(
      [...ROSTER_TABLES].filter(([, table]) => table.alone > 0).map(([name, table]) => [name, table.alone]),
    ).toEqual([
      ["blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)", 2 * 3],
    ]);
  });
});

describe("the leave ran (tests/src/privacy/leave.ts)", () => {
  it("left the club for the roles who are members the club answers in the last phase, and for no other role", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from ../matrix.ts: each role whose viewer is a member the club answers in the last phase leaves
    // in each of the ten states but the suspended club, which refuses the leave: nine. The author doesn't where the
    // author's own account is being deleted (the gate), and the star doesn't where the star has gone before the
    // reveal (no member) or is deleting (the gate). Cleo, who blocked the author and stayed, leaves as any member.
    expect(LEAVES.size).toBe(ROLES.length);
    expect([...LEAVES].filter(([, states]) => states > 0)).toEqual([
      ["author", 9 - 1],
      ["star", 9 - 2],
      ["member in the audience", 9],
      ["member who joined after the commit (T8)", 9],
      ["rejoined member, a new interval (T8)", 9],
      ["blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)", 9],
      ["blocked: Cleo blocked the author, both still members", 9],
    ]);
    // The world's revision lists the star alone: the star read it until the leave, and nothing after.
    expect([...REVISIONS_LOST].filter(([, states]) => states > 0)).toEqual([["star", 9 - 2]]);
    // The leave met an open revision, which leave.ts's `leaveProblems` judged as FQ121 says, where the roster's table
    // left the viewer's own revision open: the two states in which nobody else in the club has a session, for Cleo
    // once the author has blocked Cleo and left by the block (the roster's table, below). Everywhere else the
    // invitation's decline had ended the revision before the leave (review G3).
    expect([...LEAVES_MET_OPEN].filter(([, states]) => states > 0)).toEqual([
      ["blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)", 2],
    ]);
  });

  it("withdrew the leaver's own drops on withdraw, and settled the leaver's slots left live, as the world has them", () => {
    // What each leave did to the leaver's own contributions, which contributionProblems judged row by row, counted by
    // hand from the world (../matrix.ts), apart from the judge (spec 22, T18; the outside audit's A3). The choice is
    // keep in the even states and withdraw in the odd ones, and the suspended club refuses the leave, so withdraw is
    // chosen four times: where the world's drop was withdrawn, where it is held, where its author's account is being
    // deleted, and where its star's deletion was asked before the reveal. By the last phase the photo the viewer added
    // while collecting (the commit's table, below) is active in the first three, whose day took slots, one each for
    // the six roles that add; the star's deletion holds the day, which took none. The author's world drops, Ben's
    // photo and Ben's video link (twoContributors, which putInState puts in each state alike), are still held in the
    // held state, and active where the star's deletion was asked, so the author withdraws four and then two; the
    // author's own deletion leaves the author no leave. The star withdraws the photo added in the first three, and
    // doesn't leave where the star is deleting. Cleo's link in the day is Cleo's first interval's, so the member in
    // the audience withdraws it too, in all four (seven), and so does Cleo once the author has blocked Cleo, who adds
    // nothing (four), and Cleo who blocked the author and stayed, who adds as the member in the audience does
    // (seven); Cleo rejoined in a new interval keeps the link the first interval added (FQ142). No slot of the
    // viewer's own is live by then (each given back or consumed while collecting), but Cleo's lapsed slot, given back
    // to Cleo where the day and the club answer a release (a held day answers one: the reservations' table, below),
    // is still unsettled where the day is suspended or cancelled, both keep: the leave settles it as expired, twice
    // for each role whose viewer is Cleo's first interval.
    // What the matrix doesn't reach: the leave runs only in the last phase, a year on, so every withdrawal here is
    // after its day's reveal and gives no slot back, and every slot it ends had lapsed. The withdrawal before the
    // reveal with its slots given back, and a live reservation released, are tests/src/db/leave-withdraw.test.ts's, and
    // leave.test.ts shows the judge catches each of them wrong.
    expect(CONTRIBUTIONS_SETTLED.size).toBe(ROLES.length);
    expect([...CONTRIBUTIONS_SETTLED].filter(([, settled]) => settled.withdrawn > 0 || settled.slotsEnded > 0)).toEqual(
      [
        ["author", { withdrawn: 4 + 2, slotsEnded: 0 }],
        ["star", { withdrawn: 3, slotsEnded: 0 }],
        ["member in the audience", { withdrawn: 2 * 3 + 1, slotsEnded: 2 }],
        ["member who joined after the commit (T8)", { withdrawn: 3, slotsEnded: 0 }],
        ["rejoined member, a new interval (T8)", { withdrawn: 3, slotsEnded: 0 }],
        [
          "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)",
          { withdrawn: 4, slotsEnded: 2 },
        ],
        ["blocked: Cleo blocked the author, both still members", { withdrawn: 2 * 3 + 1, slotsEnded: 2 }],
      ],
    );
  });
});

describe("the reservations' table ran (tests/src/privacy/reservation.ts)", () => {
  it("held, gave back and saw lapse the slots each role's allowance gives, and none for any other role", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from the world (../matrix.ts), apart from the judge. Slots are held only while the day
    // is collecting, in the five states whose day takes them (not a suspended day or club, a cancelled day, or a
    // day held as its star left or asked to delete their account before the reveal, FQ63), and never by a viewer
    // whose own account is being deleted: the author where it is the author's, so the author takes slots in four.
    // The author has a photo and a link in the day (neither when both were withdrawn), the member in the audience
    // a link, and the star and the two who joined afresh nothing; so the table holds the author one (a photo,
    // which fills the friend's three; three when both were withdrawn: two photos and a link), the star six (three
    // photos, two links, then a photo to six), the member in the audience two photos, and each of the two who
    // joined three (two photos and a link). Cleo, who blocked the author and stayed, holds as the member in the
    // audience: a block takes nothing from Cleo's own allowance. Every slot but the first is given back live.
    // The first holds the upload the commit's table adds in the same phase, so it is consumed by that drop and given back after the reveal as consumed, naming it
    // (T20), in each of those states; until the commit was built it lapsed at the reveal and came back
    // expired. A lapsed slot coming back expired is still asked in every cell: Cleo's, below. After the commit's
    // table, with that drop added, its link and its two photos hold where the limits leave room, each given back
    // live: the star all three (the drop added and at most two slots at once, of six; one link of two); each of the
    // two who joined the link and the first photo (the second refused, below); the member in the audience the
    // first photo alone (the link refused, below), and so does Cleo who blocked the author; and the author the link
    // and the first photo once both of Ben's drops were withdrawn, and nothing in the three states that keep them,
    // where the drop added fills the friend's three.
    expect(SLOTS.size).toBe(ROLES.length);
    expect([...SLOTS].filter(([, table]) => table.held > 0)).toEqual([
      ["author", { held: 6 + 2, released: 2 + 2, expired: 0, consumed: 4 }],
      ["star", { held: 6 * 5 + 3 * 5, released: 5 * 5 + 3 * 5, expired: 0, consumed: 5 }],
      ["member in the audience", { held: 2 * 5 + 5, released: 5 + 5, expired: 0, consumed: 5 }],
      [
        "member who joined after the commit (T8)",
        { held: 3 * 5 + 2 * 5, released: 2 * 5 + 2 * 5, expired: 0, consumed: 5 },
      ],
      [
        "rejoined member, a new interval (T8)",
        { held: 3 * 5 + 2 * 5, released: 2 * 5 + 2 * 5, expired: 0, consumed: 5 },
      ],
      [
        "blocked: Cleo blocked the author, both still members",
        { held: 2 * 5 + 5, released: 5 + 5, expired: 0, consumed: 5 },
      ],
    ]);
    expect(
      [...SLOTS].filter(
        ([, table]) => table.held === 0 && (table.released > 0 || table.expired > 0 || table.consumed > 0),
      ),
    ).toEqual([]);
  });

  it("refused each role at the limits its allowance reaches: a friend's link and photos, the star's links, and the whole", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from the world (../matrix.ts) and the table's order (three photos, three links, two photos),
    // apart from the judge, in the five states whose day takes slots (the author in four, not where the author's own
    // account is being deleted); QUOTA_FULL comes first where several limits are met. Cleo, who blocked the author
    // and stayed, meets them as the member in the audience does. The author, with a photo and a link in the day,
    // holds a photo and is refused the other seven as the
    // friend's three are full, in the three states that keep both drops; once both were withdrawn, two photos,
    // the third refused at the friend's two (PHOTO_LIMIT), a link, then four refused as full. The star holds three
    // photos and two links, is refused the third link at the star's two (EXTERNAL_LIMIT), holds a photo to six and
    // is refused the last as full. The member in the audience, with a link in the day, holds two photos and is
    // refused the other six as full. Each of the two who joined afresh holds two photos, is refused the third at
    // the friend's two, holds a link and is refused the other four as full. Then, after the commit's table added
    // a photo under the first slot (review round 3, F3 and F4), a link, given back at once, and two photos: the
    // member in the audience, with Cleo's link and the photo added, is refused the link at the friend's one with
    // the three not full (EXTERNAL_LIMIT), holds a photo and is refused the second as full; each of the two who
    // joined holds the link and the first photo and is refused the second at the friend's two, one photo added
    // and one held (PHOTO_LIMIT); so is the author once both of Ben's drops were withdrawn; the author is refused
    // all three as full where Ben's drops stay; the star holds all three. Every other role is asked too, and so is
    // every role in the other states: each gets the neutral not-found, the gate, or a held day's MEMBERSHIP_CHANGED
    // (FQ63), as in the table, and holds nothing (T9, T17, addendum 2). The star's photo limit is the star's six, so QUOTA_FULL always comes
    // first: every other limit of the allowance is met, and each of a friend's three with a drop already in the
    // day counted.
    expect(LIMITS.size).toBe(ROLES.length);
    expect([...LIMITS].filter(([, met]) => Object.values(met).some((n) => n > 0))).toEqual([
      ["author", { QUOTA_FULL: 3 * 7 + 4 + 3 * 3, PHOTO_LIMIT: 1 + 1, EXTERNAL_LIMIT: 0 }],
      ["star", { QUOTA_FULL: 5, PHOTO_LIMIT: 0, EXTERNAL_LIMIT: 5 }],
      ["member in the audience", { QUOTA_FULL: 5 * 6 + 5, PHOTO_LIMIT: 0, EXTERNAL_LIMIT: 5 }],
      ["member who joined after the commit (T8)", { QUOTA_FULL: 5 * 4, PHOTO_LIMIT: 5 + 5, EXTERNAL_LIMIT: 0 }],
      ["rejoined member, a new interval (T8)", { QUOTA_FULL: 5 * 4, PHOTO_LIMIT: 5 + 5, EXTERNAL_LIMIT: 0 }],
      [
        "blocked: Cleo blocked the author, both still members",
        { QUOTA_FULL: 5 * 6 + 5, PHOTO_LIMIT: 0, EXTERNAL_LIMIT: 5 },
      ],
    ]);
  });

  it("gave Cleo's lapsed slot back to Cleo's first interval alone, in every phase of the seven states that keep it", () => {
    // Counted by hand from ../matrix.ts: three roles' viewer is Cleo still in the interval that held it, the
    // member in the audience and Cleo who blocked the author and stayed, in all four phases, and Cleo once the
    // author has blocked Cleo and left by the block as the day opened, in its three phases from the reveal on.
    // The day and the club answer a release in the seven states that neither suspend nor cancel them: a held day
    // takes nothing new but gives a slot back (reservation.ts), and neither the author's deletion nor the star's
    // touches Cleo's own slot. Cleo after leaving, after rejoining in a new interval, or after blocking the author
    // and leaving by it has nothing, nor does anyone else (T9, T14).
    expect(CLEOS_SLOT.size).toBe(ROLES.length);
    expect([...CLEOS_SLOT].filter(([, answers]) => answers > 0)).toEqual([
      ["member in the audience", 4 * 7],
      ["blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)", 3 * 7],
      ["blocked: Cleo blocked the author, both still members", 4 * 7],
    ]);
  });
});

describe("the devices' table ran (tests/src/privacy/device.ts)", () => {
  it("registered, moved, refused and removed for every role the gate lets through, and only removed nothing for the others", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from ../matrix.ts, apart from the judge. A device belongs to no club, so every state of the
    // drop and every phase runs the same table: ten states, in four phases (three for the role whose block
    // comes as the day opens). In each cell a role the gate lets through registers four times (the first
    // sign-in twice, the second once, which moves the token from the first, the third once, which moves the
    // other club's author's), is refused three times (the first sign-in after the move, the other club's
    // author's secret, the second sign-in after its removal), removes once and finds nothing once. The account
    // whose deletion has begun gets the gate's 401 to every registration, so its removals find nothing: two a
    // cell; so do the author where the state is the author's deletion and the star where it is the star's, in its
    // four phases. The account that hasn't finished its profile gets the 403 until the last phase, where its own
    // updateMe finishes it before the table (account.ts's updateMeCases).
    const full = (cells: number) => ({
      registered: 4 * cells,
      moved: 2 * cells,
      refused: 3 * cells,
      removed: cells,
      none: cells,
    });
    expect(DEVICES.size).toBe(ROLES.length);
    expect(Object.fromEntries(DEVICES)).toEqual({
      author: { ...full(9 * 4), none: 9 * 4 + 2 * 4 },
      star: { ...full(9 * 4), none: 9 * 4 + 2 * 4 },
      "member in the audience": full(40),
      "member who joined after the commit (T8)": full(40),
      "rejoined member, a new interval (T8)": full(40),
      "former member": full(40),
      "invited, not yet a member (T7)": full(40),
      "stranger from another club": full(40),
      "blocked: Cleo blocked the author, leaving by the block": full(40),
      "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)": full(30),
      "blocked: Cleo blocked the author, both still members": full(40),
      "deletion pending, the membership not yet ended (T27)": {
        registered: 0,
        moved: 0,
        refused: 0,
        removed: 0,
        none: 2 * 40,
      },
      "signed in, profile not finished (FQ13, FQ69)": { ...full(10), none: 10 + 2 * 30 },
    });
  });
});

describe("the uploads' table ran (tests/src/privacy/upload.ts)", () => {
  it("made, completed, retried and found again the uploads each role's slots allow, and refused them once the day revealed", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from the world (../matrix.ts), apart from the judge. An upload is made only under a photo
    // slot the reservations' table held, live, while the day is collecting: in the five states whose day takes
    // slots (four for the author, as one is the author's own deletion), for the six roles that hold one (the
    // reservations' table ran, above). Under the first slot the table held, in each of those states; and under the
    // table's other photo slot, left pending, wherever the role holds a second photo: the star, a member who
    // joined after the commit and the rejoined member hold two photos and more in all five states, the member in
    // the audience and Cleo who blocked the author and stayed (whose link in the day leaves the photos free, and
    // whose lapsed slot the reservations' table settled first) in all five, and the author, whose photo is in the
    // drop, only in the state that withdrew it. A second upload under a slot that holds
    // one, with a new key, finds nothing (T17, T18). The first upload's retry once its bytes are in, before it is
    // completed, gets the first answer with no URL, as Storage signs nothing for them (T12); then it is completed
    // into preparing once, and the worker prepares it into ready once. The one left pending never is either, as
    // its bytes are never put. Each upload is found again in the two phases after (open,
    // and past at the close), as it lives 24 hours from a microsecond before the reveal, and is nobody's a year
    // on; and its retry under its key gets the first answer in all three later phases, as its slot's interval may
    // still add to the day (a revealed day refuses only something new), with a new signed upload only for the one
    // left pending, while it lives: open and past (T12, T19). From the reveal on, the day refuses an upload with
    // OCCURRENCE_CLOSED to whoever owns the slot asked for: each of those six roles in the open phase, under the
    // slot it held while collecting; the author in the three phases from the reveal under Ben's slot given back;
    // and Cleo under Cleo's lapsed slot in the same three phases, as the member in the audience, as Cleo who
    // blocked the author and stayed, and once the author has blocked Cleo and left by the block (the slot is Cleo's
    // first interval's: the reservations' table, above), each in the five states whose day takes slots (the
    // author in four); a held day refuses with MEMBERSHIP_CHANGED instead, whatever the time (FQ63). Another member's live slot is never the viewer's (othersLiveSlot). Nobody else is refused
    // for it, and nobody else makes one (T9, T14). A link's slot the reservations' table held, live, is asked for
    // an upload once in each state that holds one (the neutral not-found: upload.ts): the star's and each of the
    // two who joined afresh in all five, the author's only once both drops were withdrawn, and never the member in
    // the audience's or that of Cleo who blocked the author, who hold only photos (the reservations' table ran,
    // above).
    expect(UPLOADS.size).toBe(ROLES.length);
    const one = {
      made: 4 + 1,
      unsigned: 4,
      preparing: 4,
      ready: 4,
      later: 2 * (4 + 1),
      replayed: 3 * (4 + 1),
      signedLater: 2 * 1,
    };
    const two = {
      made: 5 + 5,
      unsigned: 5,
      preparing: 5,
      ready: 5,
      later: 2 * (5 + 5),
      replayed: 3 * (5 + 5),
      signedLater: 2 * 5,
    };
    expect([...UPLOADS].filter(([, table]) => Object.values(table).some((n) => n > 0))).toEqual([
      ["author", { ...one, closed: 4 + 12, linkSlots: 1 }],
      ["star", { ...two, closed: 5, linkSlots: 5 }],
      ["member in the audience", { ...two, closed: 5 + 3 * 5, linkSlots: 0 }],
      ["member who joined after the commit (T8)", { ...two, closed: 5, linkSlots: 5 }],
      ["rejoined member, a new interval (T8)", { ...two, closed: 5, linkSlots: 5 }],
      [
        "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)",
        {
          made: 0,
          unsigned: 0,
          preparing: 0,
          ready: 0,
          closed: 3 * 5,
          later: 0,
          replayed: 0,
          signedLater: 0,
          linkSlots: 0,
        },
      ],
      ["blocked: Cleo blocked the author, both still members", { ...two, closed: 5 + 3 * 5, linkSlots: 0 }],
    ]);
  });
});

describe("the commit's table ran (tests/src/privacy/drop.ts)", () => {
  it("added, replayed and refused the drops each role's uploads allow, and refused every body once the day revealed", () => {
    // As the roster's table above: it reads what the role tests left, so it holds only when the whole file runs.
    // Counted by hand from the world (../matrix.ts), apart from the judge. A drop is added only while the day is
    // collecting, in the five states whose day takes slots (four for the author, as one is the author's own
    // deletion), by the six roles that hold one (the reservations' table ran, above): the upload the worker made
    // ready under the first slot, once in each of those states.
    // Its retry under its key gets the first answer then and in each of the three phases after it (T19), and
    // another caption under that key conflicts once; the same upload under a new key is DUPLICATE_DROP with it
    // (T21), once in each state; and another member's commit of it is answered once in each state (every one of
    // those roles has another member with a session and an active account: Ana, or for the star Ben, or Cleo where
    // Ben's account is being deleted). While collecting, the upload the uploads' table left pending is
    // MEDIA_NOT_READY wherever it was made (the author only once the world's drop was withdrawn; the others in all
    // five states), and so, for the author alone, is Ben's own upload still pending under the slot Ben gave back,
    // in all four. The world's drop's photo is the author's too: a
    // duplicate of that drop while it is active or held, and an upload another drop used, the neutral
    // not-found, once it was withdrawn or removed. From the reveal on, every body the table sends to someone who
    // may still add to the day is OCCURRENCE_CLOSED, whatever it names (T3, T4): the seven it sends in every
    // phase and each upload the viewer made while collecting (two, or the author's one but where the drop was
    // withdrawn), in each of the three phases after collecting, in the five states (the author's four); and the
    // seven alone to Cleo once the author has blocked Cleo, as that role's three phases are from the reveal on and
    // Cleo's first interval may still add to the day (the uploads' table ran, above), in the same five. A held day
    // refuses each body with MEMBERSHIP_CHANGED instead, whatever the time (FQ63), and a viewer whose own account is
    // being deleted gets the gate. Nobody else adds, is refused for the day, or meets a duplicate (T9, T14).
    expect(DROPS.size).toBe(ROLES.length);
    const one = { added: 4, replayed: 4 + 3 * 4, conflicts: 4, duplicates: 4, notReady: 4, others: 4 };
    const five = { added: 5, replayed: 5 + 3 * 5, conflicts: 5, duplicates: 5, notReady: 5, others: 5 };
    expect([...DROPS].filter(([, table]) => Object.values(table).some((n) => n > 0))).toEqual([
      ["author", { ...one, duplicates: 4 + 2, notReady: 4 + 1, closed: 3 * ((7 + 1) * 3 + (7 + 2)) }],
      ["star", { ...five, closed: 3 * (7 + 2) * 5 }],
      ["member in the audience", { ...five, closed: 3 * (7 + 2) * 5 }],
      ["member who joined after the commit (T8)", { ...five, closed: 3 * (7 + 2) * 5 }],
      ["rejoined member, a new interval (T8)", { ...five, closed: 3 * (7 + 2) * 5 }],
      [
        "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)",
        { added: 0, replayed: 0, conflicts: 0, duplicates: 0, notReady: 0, closed: 3 * 7 * 5, others: 0 },
      ],
      ["blocked: Cleo blocked the author, both still members", { ...five, closed: 3 * (7 + 2) * 5 }],
    ]);
  });
});

describe("Home while a drop of the open day has a comment (B6's reply previews; the outside audit's A4)", () => {
  // Home's open page carries each drop's reply preview, which B6 builds. Until then its handler refuses a page
  // whose drops have a comment (packages/domain/src/clubs/home.ts, `laterRows`), so getHome is held to that
  // refusal in REFUSES_COMMENTS rather than in ACTS_ON (bindings.ts), and the cells' worlds have no comment to
  // meet. Here each role the gate lets through meets Ana's comment, written as the day opened, on Ben's photo in
  // one world and on Ben's video link in another (review round 4, R4-5: a refusal that looked at photos alone),
  // and asks for Home in the open phase. Each world is made as a cell's is, up to the role and the active state;
  // the slots, avatars and bound rows the cells add for other routes are left out, since Home reads none of them.
  // Home's judge (home.ts `pageFor`) says who must get the refusal: whoever may see the commented drop. Everyone
  // else gets their own page or the neutral not-found, as without the comment, so the refusal tells nobody that a
  // drop they can't see has one. A handler that drops the comment from its refusal, as B6's slice will, answers a
  // page here and fails until the judge and the pins below change with it (review round 3, F1). The two roles the
  // gate stops never reach Home's handler, and the cells hold them to the gate.
  it("refuses the open page to each role that may see the commented drop, and gives every other role its own", async () => {
    expect(Object.keys(REFUSES_COMMENTS)).toContain("getHome");
    const operation = operations.find((one) => one.id === "getHome");
    if (operation === undefined) throw new Error("the contract has no getHome");
    const wrong: string[] = [];
    const counted = { answers: 0 };
    const got: [string, string, string][] = [];
    const undeclared: [string, string][] = [];
    const now = PHASES.open;
    const passing = ROLES.filter(
      (role) => (role.session ?? "active") === "active" && (!role.phases || role.phases.includes("open")),
    );
    const targets = [
      { name: "Ben's photo", of: (made: { drop: string; video: string }) => made.drop },
      { name: "Ben's video link", of: (made: { drop: string; video: string }) => made.video },
    ];
    for (const target of targets)
      for (const role of passing) {
        const cell = await db.begin(async (tx) => {
          const w = await newWorld(plain(tx), suffix());
          await anaNextSaturday(tx, w);
          const drop = target.of(await twoContributors(tx, w));
          await addFirstDays(tx, w);
          const viewer = await role.make(tx, w);
          await checkAsAtCommit(plain(tx));
          await tx`
          INSERT INTO app.comments (id, drop_id, author_interval_id, body, created_at, updated_at)
          VALUES (${newId("cmt")}, ${drop}, ${w.ana.interval}, ${named(w, "Lovely")}, ${AT.reveal}, ${AT.reveal})`;
          return { w, viewer, drop };
        });
        clock.set(now);
        const [account] = await db<{ subject: string | null }[]>`
        SELECT auth_subject AS subject FROM app.users WHERE id = ${cell.viewer}`;
        if (account === undefined || account.subject === null)
          throw new Error("the role's account has no sign-in subject");
        const authorization = bearer(await keys.signer.token(account.subject));
        const clubs = [cell.w.club, elsewhere.club];
        const world = db as unknown as WorldTx;
        const facts = await factsOf(clubs, cell.viewer, {
          accounts: [cell.w.dan.user],
          secrets: [authorization.slice("Bearer ".length)],
        });
        const seen: HomeSeen = {
          world: facts.world,
          schedule: await scheduleWorldOf(world, clubs),
          rows: await clubRowsOf(world, clubs),
          home: await homeRowsOf(world, clubs),
          account: cell.viewer,
          now,
        };
        // The comment is in the world the scanner and the judge read: the target's one, the only drop among B6's rows.
        expect(facts.world.drops.get(cell.drop)?.comments).toEqual([named(cell.w, "Lovely")]);
        expect(seen.home.shared).toEqual(new Set([cell.drop]));
        const want = homeFor(seen, cell.w.club);
        const outcome = want === undefined ? "the neutral not-found" : want === "refused" ? "refused" : "Home";
        got.push([target.name, role.name, outcome]);
        const spec: Spec = { operation, path: { club_id: cell.w.club }, query: {}, headers: { authorization } };
        const step = await cellStep(
          app,
          spec,
          homeExpected(() => seen, cell.w.club),
        );
        // Home's refusal is the server's empty 500 (home.ts: a surprise refuses rather than shows), which the
        // contract doesn't declare, so the scanner says so of each refused answer; the judge (homeExpected) holds its
        // status, its empty body and its caching. That one finding is set aside for a refused answer alone, and pinned
        // below to the roles refused; the judge's problems and every other finding of the scanner's fail the test.
        const where = `${role.name}, open, a comment on ${target.name}`;
        const found: string[] = [];
        scanner(found, where, () => facts, now, counted)(step);
        const status = `${where}, getHome: shape at status: 500 isn't an answer getHome declares`;
        if (want === "refused" && found.includes(status)) undeclared.push([target.name, role.name]);
        wrong.push(...found.filter((finding) => !(want === "refused" && finding === status)));
      }
    expect(wrong).toEqual([]);
    expect(counted.answers).toBe(targets.length * passing.length);
    const refused = ["author", "star", "member in the audience"];
    expect(undeclared).toEqual(targets.flatMap((target) => refused.map((role) => [target.name, role])));
    // Counted by hand from the world (../matrix.ts): Ben's photo's audience and Ben's video link's are both Ana,
    // Ben and Cleo's first interval. The author, the star and the member in the audience may see either, so the
    // page is B6's. The member who joined after the commit and the rejoined member are in neither audience, and a
    // block either way hides Ben's drops from Cleo, who stays a member when the author leaves by the block or when
    // both stay: each gets Home with a page that holds no commented drop. The former member, the invited person, the stranger and
    // Cleo once Cleo has left by Cleo's own block are no members of the club.
    expect(got).toEqual(
      targets.flatMap((target) =>
        [
          ["author", "refused"],
          ["star", "refused"],
          ["member in the audience", "refused"],
          ["member who joined after the commit (T8)", "Home"],
          ["rejoined member, a new interval (T8)", "Home"],
          ["former member", "the neutral not-found"],
          ["invited, not yet a member (T7)", "the neutral not-found"],
          ["stranger from another club", "the neutral not-found"],
          ["blocked: Cleo blocked the author, leaving by the block", "the neutral not-found"],
          [
            "blocked: the author blocked Cleo as the day opened, leaving by the block and keeping the drop (FQ88)",
            "Home",
          ],
          ["blocked: Cleo blocked the author, both still members", "Home"],
        ].map(([role, outcome]) => [target.name, role, outcome]),
      ),
    );
  });
});

describe("who removes someone invited who hasn't joined, as each role in each state (FQ148; T14, T27; FQ80; the outside audit's A10)", () => {
  // The cells ask every role to remove a candidate who has joined, whom nobody may remove, and remove an open
  // candidate only where the viewer proposed someone, which no viewer can in a suspended club; so they never ask who
  // may remove an open candidate (review P1). Here each world is made as a cell's is, up to the role and the state of
  // the drop, with Mo invited by Ana and accepted, Mo's link live (../matrix.ts `invite`): the invited role is Mo, and
  // every other role's world gets a Mo of its own once the role's rows are in, since a club has one open revision at a
  // time. The slots, avatars and bound rows the cells add for other routes are left out, since the removal reads none
  // of them. In each phase the role has, the viewer asks to remove Mo. The gate answers first (account.ts `gateOf`),
  // then the judge (roster.ts `candidateRemovalOutcome`) from the rows before the request: "removed" for Ana while
  // Ana is an active member of a club that isn't suspended, and the neutral not-found for everyone else. The rows
  // after it say what moved: the first removal ends Mo and Mo's revision, `did_not_go_ahead` since nobody else was
  // invited, and moves the club's roster version by one; a repeat is the first answer byte for byte, and neither a
  // repeat nor a refusal moves anything. Then Mo previews the link (invitation.ts `previewExpected`), and once Mo is
  // removed is told only that the roster didn't go ahead. Every answer is scanned with its caller's own facts. Who
  // removed Mo, and what Ana got where Ana couldn't, are pinned by hand below.
  it("removes Mo for Ana alone, while Ana is an active member of a club that isn't suspended", async () => {
    const operation = operations.find((one) => one.id === "removeCandidate");
    const previewOperation = operations.find((one) => one.id === "previewInvitation");
    if (operation === undefined || previewOperation === undefined)
      throw new Error("the contract has no removeCandidate or previewInvitation");
    const wrong: string[] = [];
    const counted = { answers: 0 };
    let asked = 0;
    let repeats = 0;
    const removed: [string, string][] = [];
    const starGot: [string, string][] = [];
    const waiting = new Map<string, Set<string>>();
    const stateOf = (answer: Answer): string => {
      try {
        const body = JSON.parse(answer.body) as Record<string, unknown>;
        return typeof body["state"] === "string" ? body["state"] : `${String(answer.status)} ${answer.body}`;
      } catch {
        return `${String(answer.status)} ${answer.body}`;
      }
    };
    for (const role of ROLES)
      for (const state of STATES) {
        const cell = await db.begin(async (tx) => {
          const w = await newWorld(plain(tx), suffix());
          await anaNextSaturday(tx, w);
          const ben = await twoContributors(tx, w);
          await addFirstDays(tx, w);
          const viewer = await role.make(tx, w);
          const mo = INVITE_TOKENS.has(viewer) ? viewer : await invite(tx, w, LATER);
          await putInState(tx, w, state, ben);
          await checkAsAtCommit(plain(tx));
          const [candidate] = await tx<{ id: string }[]>`
            SELECT candidate_id AS id FROM app.invitations WHERE bound_user_id = ${mo}`;
          if (candidate === undefined) throw new Error("Mo has no candidate");
          return { w, viewer, mo, candidate: candidate.id };
        });
        const accounts = await db<
          { id: string; state: string; age_confirmed: boolean; name: string | null; subject: string | null }[]
        >`
          SELECT id, state, age_confirmed_at IS NOT NULL AS age_confirmed, display_name AS name, auth_subject AS subject
            FROM app.users WHERE id IN (${cell.viewer}, ${cell.mo})`;
        const row = (id: string) => {
          const found = accounts.find((account) => account.id === id);
          if (found === undefined || found.subject === null) throw new Error("an account has no sign-in subject");
          return { ...found, subject: found.subject };
        };
        const viewerRow = row(cell.viewer);
        const moRow = row(cell.mo);
        const session = sessionOf({
          state: viewerRow.state,
          ageConfirmed: viewerRow.age_confirmed,
          name: viewerRow.name,
        });
        if (sessionOf({ state: moRow.state, ageConfirmed: moRow.age_confirmed, name: moRow.name }) !== "active")
          throw new Error("Mo has no session");
        const authorization = bearer(await keys.signer.token(viewerRow.subject));
        const moAuthorization = bearer(await keys.signer.token(moRow.subject));
        const token = INVITE_TOKENS.get(cell.mo);
        if (token === undefined) throw new Error("Mo's link token wasn't kept");
        const clubs = [cell.w.club, elsewhere.club];
        const world = db as unknown as WorldTx;
        const secrets = [authorization, moAuthorization].map((one) => one.slice("Bearer ".length)).concat(token);
        const remove: Spec = {
          operation,
          path: { candidate_id: cell.candidate },
          query: {},
          headers: { authorization },
        };
        const preview: Spec = {
          operation: previewOperation,
          path: {},
          query: {},
          headers: { authorization: moAuthorization, "content-type": "application/json" },
          body: JSON.stringify({ token }),
        };
        const rowsOf = async () => {
          const roster = await rosterWorldOf(world, clubs);
          const rows = await clubRowsOf(world, clubs);
          return {
            schedule: await scheduleWorldOf(world, clubs),
            roster,
            rows,
            said: canonical({
              candidate: roster.candidates.get(cell.candidate),
              version: rows.get(cell.w.club)?.rosterVersion,
              open: rows.get(cell.w.club)?.openRevision,
              revisions: [...roster.revisions.values()].filter((one) => one.club === cell.w.club),
            }),
          };
        };
        let first: string | undefined;
        const phases = (Object.keys(PHASES) as Phase[]).filter((phase) => !role.phases || role.phases.includes(phase));
        for (const [index, phase] of phases.entries()) {
          const now = PHASES[phase];
          clock.set(now);
          const where = `${role.name}, ${state.name}, ${phase}`;
          const before = await rowsOf();
          const gate = gateOf(session, operation);
          const outcome = gate ?? candidateRemovalOutcome(before.schedule, before.roster, cell.candidate, cell.viewer);
          const step = await cellStep(
            app,
            remove,
            gate ?? candidateRemovalExpected(() => ({ ...before, account: cell.viewer, now }), cell.candidate),
          );
          asked += 1;
          const facts = await factsOf(clubs, cell.viewer, { accounts: [cell.w.dan.user], secrets });
          scanner(wrong, where, () => facts, now, counted)(step);
          const answer = step.answers[0]?.answer;
          if (answer === undefined) throw new Error("a step with no answer");
          if (role.name === "star" && index === 0)
            starGot.push([state.name, outcome === "removed" ? "removed" : stateOf(outcome)]);
          const after = await rowsOf();
          const was = before.roster.candidates.get(cell.candidate)?.state;
          if (outcome === "removed" && was === "open") {
            removed.push([role.name, state.name]);
            first = said(answer);
            const revisions = [...after.roster.revisions.values()].filter((one) =>
              one.candidates.some((listed) => listed.id === cell.candidate),
            );
            if (after.roster.candidates.get(cell.candidate)?.state !== "ended") wrong.push(`${where}: Mo isn't ended`);
            if (revisions.length !== 1 || revisions[0]?.state !== "did_not_go_ahead")
              wrong.push(`${where}: Mo's revision didn't end did_not_go_ahead`);
            if (after.rows.get(cell.w.club)?.openRevision !== null)
              wrong.push(`${where}: the club still has an open revision`);
            if (after.rows.get(cell.w.club)?.rosterVersion !== (before.rows.get(cell.w.club)?.rosterVersion ?? -1) + 1)
              wrong.push(`${where}: the club's roster version didn't move by one`);
          } else {
            if (outcome === "removed") {
              repeats += 1;
              if (said(answer) !== first) wrong.push(`${where}: a repeat got another answer than the first removal`);
            }
            if (after.said !== before.said)
              wrong.push(`${where}: a removal that removed nobody changed the roster's rows`);
          }
          // Mo previews the link, judged from the rows after the removal.
          const previewStep = await cellStep(
            app,
            preview,
            previewExpected(() => ({ schedule: after.schedule, roster: after.roster, now }), token, cell.mo),
          );
          const moFacts = await factsOf(clubs, cell.mo, { accounts: [cell.w.dan.user], secrets });
          scanner(wrong, `${where}, Mo's preview`, () => moFacts, now, counted)(previewStep);
          const previewed = previewStep.answers[0]?.answer;
          if (previewed === undefined) throw new Error("a step with no answer");
          const told = stateOf(previewed);
          if (after.roster.candidates.get(cell.candidate)?.state === "ended") {
            if (told !== "did_not_go_ahead") wrong.push(`${where}: Mo, removed, previewed ${told}`);
          } else waiting.set(told, (waiting.get(told) ?? new Set()).add(`${role.name}, ${state.name}`));
        }
      }
    expect(wrong).toEqual([]);
    expect(counted.answers).toBe(asked * 2);
    // Counted by hand from STATES (../matrix.ts): Ana removes Mo in every state but the three where Ana can't, in each
    // of the star's four phases, the first time in the first phase and the same answer in the three after it.
    const removable = [
      "active",
      "withdrawn",
      "removed by moderation",
      "held (T29)",
      "its day suspended",
      "its day cancelled",
      "its author's account being deleted (T27)",
    ];
    expect(removed).toEqual(removable.map((state) => ["star", state]));
    expect(repeats).toBe(removable.length * 3);
    // Where Ana can't: a suspended club is nothing to remove from (FQ80), Ana gone is no member, and an account whose
    // deletion has begun has no session (T27).
    expect(starGot).toEqual([
      ...removable.slice(0, 5).map((state) => [state, "removed"]),
      ["its club suspended", `404 ${NEUTRAL.body}`],
      ["its day cancelled", "removed"],
      ["its author's account being deleted (T27)", "removed"],
      ["its star gone before the reveal (FQ63)", `404 ${NEUTRAL.body}`],
      ["its star's account deletion asked before the reveal (FQ63, T27)", `401 ${UNAUTHENTICATED.body}`],
    ]);
    // Where Mo isn't removed, Mo's preview is the roster Mo accepted, waiting for the members, in every world but a
    // suspended club's, where it is the neutral not-found, as everything of a suspended club is (FQ80). (Where Ana
    // removes Mo, it is in the first phase, before Mo's first preview.)
    const worlds = (suspended: boolean) =>
      ROLES.flatMap((role) =>
        STATES.filter(
          (state) =>
            (state.name === "its club suspended") === suspended &&
            !(role.name === "star" && removable.includes(state.name)),
        ).map((state) => `${role.name}, ${state.name}`),
      );
    expect([...waiting].map(([told, where]) => [told, [...where]])).toEqual([
      ["waiting", worlds(false)],
      [`404 ${NEUTRAL.body}`, worlds(true)],
    ]);
  });
});

describe("a roster applied through the app (spec 04; T7, T8, T33; FQ65)", () => {
  // The second time the club's first days are open with nobody confirmed, so the join revises them, and so
  // does a leave after it (FQ55, FQ102): the one place the routes and the scanner meet a revision's rows.
  it.each([
    { firstDays: false, title: "" },
    { firstDays: true, title: ", and revises the open first days for the join and for a leave after it" },
  ])(
    "joins the person who accepted once the last member approves, and answers each caller as the rows say$title",
    async ({ firstDays }) => {
      const wrong: string[] = [];
      const counted = { answers: 0 };
      const w = await db.begin(async (tx) => {
        const made = await newWorld(plain(tx), suffix());
        await twoContributors(tx, made);
        if (firstDays) await addFirstDays(tx, made, false);
        await checkAsAtCommit(plain(tx));
        return made;
      });
      const now = PHASES.collecting;
      clock.set(now);
      const sessionsOf = await db<{ account: string; subject: string; name: string | null; interval: string | null }[]>`
      SELECT u.id AS account, u.auth_subject AS subject, u.display_name AS name,
             (SELECT m.interval_id FROM app.memberships m
               WHERE m.user_id = u.id AND m.club_id = ${w.club} AND m.state = 'active') AS interval
        FROM app.users u
       WHERE u.id = ${w.dan.user}
          OR u.id IN (SELECT user_id FROM app.memberships WHERE club_id = ${w.club} AND state = 'active')`;
      const callers = new Map<string, { authorization: string; name: string; interval: string | null }>();
      const secrets: string[] = [];
      for (const row of sessionsOf) {
        const authorization = bearer(await keys.signer.token(row.subject));
        secrets.push(authorization.slice("Bearer ".length));
        callers.set(row.account, { authorization, name: row.name ?? "", interval: row.interval });
      }
      const joiner = w.dan.user;
      const proposer = w.ana.user;
      const others = [...callers].filter(([account, one]) => one.interval !== null && account !== proposer);
      expect(callers.get(joiner)?.interval).toBeNull();
      expect(callers.get(joiner)?.name).not.toBe("");
      expect(others.length).toBeGreaterThanOrEqual(2);
      const clubs = [w.club, elsewhere.club];
      const world = db as unknown as WorldTx;
      let schedule = await scheduleWorldOf(world, clubs);
      let rosterWorld = await rosterWorldOf(world, clubs);
      let clubRows = await clubRowsOf(world, clubs);
      const reload = async () => {
        schedule = await scheduleWorldOf(world, clubs);
        rosterWorld = await rosterWorldOf(world, clubs);
        clubRows = await clubRowsOf(world, clubs);
      };
      const spec = (id: string, path: Record<string, string>, body?: unknown): Spec => {
        const operation = operations.find((one) => one.id === id);
        if (operation === undefined) throw new Error(`the contract has no ${id}`);
        return {
          operation,
          path,
          query: {},
          headers: {
            "idempotency-key": randomUUID(),
            ...(body === undefined ? {} : { "content-type": "application/json" }),
          },
          ...(body === undefined ? {} : { body: JSON.stringify(body) }),
        };
      };
      // Each answer, sent as `account` (null: signed out), judged, and scanned with that caller's own facts
      // read from the world after it.
      const ask = async (
        account: string | null,
        sent: Spec,
        expected: (answer: Answer) => Expected | string[],
        note: string,
        key?: string,
      ): Promise<Answer> => {
        const request = render(sent);
        const caller = account === null ? undefined : callers.get(account);
        if (caller !== undefined) request.headers["authorization"] = caller.authorization;
        if (key !== undefined) request.headers["idempotency-key"] = key;
        const answer = await answerOf(app, request);
        await reload();
        const want = expected(answer);
        const problems = Array.isArray(want)
          ? want
          : typeof want === "function"
            ? want(answer)
            : pinnedProblems(answer, want);
        const facts = await factsOf(clubs, account, { secrets: [...secrets] });
        scanner(
          wrong,
          note,
          () => facts,
          now,
          counted,
        )({
          problems: problems.map((problem) => `${sent.operation.id}: ${problem}`),
          answers: [{ spec: sent, answer }],
        });
        return answer;
      };
      const seen = () => ({ schedule, roster: rosterWorld, now });
      const rosterSeen = (account: string) => (): RosterSeen => ({
        schedule,
        account,
        now,
        roster: rosterWorld,
        rows: clubRows,
      });

      // Ana proposes the joiner under the joiner's own profile name, and makes the link.
      const label = callers.get(joiner)?.name ?? "";
      const version = clubRows.get(w.club)?.rosterVersion ?? -1;
      await ask(
        proposer,
        spec("proposeRoster", { club_id: w.club }, { expected_roster_version: version, add: [{ label }] }),
        (answer) => (answer.status === 201 ? [] : [`status ${String(answer.status)}, not 201`]),
        "the proposal",
      );
      const revision = clubRows.get(w.club)?.openRevision ?? "";
      const candidate = rosterWorld.revisions.get(revision)?.candidates.at(-1)?.id ?? "";
      const linked = await ask(
        proposer,
        spec("createInvitation", { club_id: w.club }, { candidate_id: candidate }),
        (answer) => madeLink(answer, rosterWorld, candidate, now).problems,
        "the link",
      );
      const token = madeLink(linked, rosterWorld, candidate, now).token ?? "";
      expect(token).not.toBe("");
      secrets.push(token);
      const preview = () => spec("previewInvitation", {}, { token });
      const accept = (at: number) =>
        spec("acceptInvitation", {}, { token, revision_id: revision, expected_version: at });
      const stateOf = (answer: Answer) => (JSON.parse(answer.body) as Record<string, unknown>)["state"];

      // The joiner previews the exact roster and accepts it: waiting, while the members haven't all approved.
      const opened = await ask(joiner, preview(), () => previewExpected(seen, token, joiner), "the joiner's preview");
      expect(stateOf(opened)).toBe("open");
      const acceptKey = randomUUID();
      const before = acceptOutcome(schedule, rosterWorld, token, joiner, label, revision, 1, now);
      expect(before).toBe("waiting");
      const waited = await ask(
        joiner,
        accept(1),
        () =>
          sameAnswer("the acceptance", 200, {
            invitation_id:
              linked.body === "" ? "" : (JSON.parse(linked.body) as { invitation_id: string }).invitation_id,
            state: "waiting",
          }),
        "the joiner's acceptance",
        acceptKey,
      );
      expect(
        stateOf(await ask(joiner, preview(), () => previewExpected(seen, token, joiner), "the joiner waits")),
      ).toBe("waiting");

      // Each other member approves: the revision stays open until the last, whose approval applies it.
      const unjoined = schedule;
      for (const [index, [account]] of others.entries()) {
        const last = index === others.length - 1;
        expect(decisionOutcome(schedule, rosterWorld, revision, account, now, 1)).toBe("decides");
        const answer = await ask(
          account,
          spec("approveRoster", { revision_id: revision }, { expected_version: 1 }),
          () => {
            const want = revisionFor(schedule, rosterWorld, revision, account, now);
            return want === undefined
              ? ["the member can't read the revision they approved"]
              : sameAnswer("the revision", 200, want);
          },
          `approval ${String(index + 1)}`,
        );
        expect(stateOf(answer)).toBe(last ? "applied" : "open");
      }

      // Applied: the joiner is a member, with a new interval that joined by this revision (T8); the club's
      // roster version moved once; the revision is at its next version; nothing is left open.
      const [joined] = await db<{ interval: string; via: string | null; origin: string }[]>`
      SELECT interval_id AS interval, joined_via_revision_id AS via, origin FROM app.memberships
       WHERE club_id = ${w.club} AND user_id = ${joiner} AND state = 'active'`;
      expect(joined).toMatchObject({ via: revision, origin: "roster" });
      // The club's first days after the join, row by row: revised to include the new member when nobody had
      // confirmed, and no proposal made or changed when none were open.
      wrong.push(
        ...firstDaysJoinProblems(unjoined, schedule, w.club, [joined?.interval ?? ""]).map(
          (problem) => `the join: ${problem}`,
        ),
        ...weekChangeProblems(unjoined, schedule, w.club, await changeDatesAt(db, w.club, now)).map(
          (problem) => `the join: ${problem}`,
        ),
      );
      expect(rosterWorld.revisions.get(revision)).toMatchObject({ state: "applied", version: 2 });
      expect(clubRows.get(w.club)).toMatchObject({ rosterVersion: version + 2, openRevision: null });
      expect(rosterWorld.candidates.get(candidate)?.state).toBe("joined");

      // The joiner now: the link says joined, with the club; the retry is still the first answer (T19); the
      // revision named as it ended says joined; the club's roster lists them; the signed-out page says nothing.
      const club = {
        id: w.club,
        name: schedule.clubs.get(w.club)?.name,
        timezone: schedule.clubs.get(w.club)?.timezone,
      };
      expect(
        stateOf(await ask(joiner, preview(), () => previewExpected(seen, token, joiner), "the joiner, joined")),
      ).toBe("joined");
      const retry = await ask(
        joiner,
        accept(1),
        (answer) => (said(answer) === said(waited) ? [] : ["a retry got another answer (T19)"]),
        "the acceptance again",
        acceptKey,
      );
      expect(stateOf(retry)).toBe("waiting");
      expect(acceptOutcome(schedule, rosterWorld, token, joiner, label, revision, 2, now)).toBe("joined again");
      await ask(
        joiner,
        accept(2),
        () =>
          sameAnswer("the acceptance", 200, {
            invitation_id: (JSON.parse(waited.body) as { invitation_id: string }).invitation_id,
            state: "joined",
            club: { ...club, my_membership_id: joined?.interval },
          }),
        "accepting the applied roster again",
      );
      const facts = await factsOf(clubs, joiner, { secrets: [...secrets] });
      await ask(
        joiner,
        spec("listMembers", { club_id: w.club }),
        () =>
          membersExpected(
            () => ({
              schedule,
              account: joiner,
              now,
              nextOf: (star) => daysOf(facts.world, w.club, now, star).next,
              openRevision: () => undefined,
            }),
            w.club,
          ),
        "the club's roster, by its new member",
      );
      // FQ119: the applied revision lists the members who approved it, not the person it brought in.
      await ask(
        joiner,
        spec("getRosterRevision", { revision_id: revision }),
        () => NEUTRAL,
        "the revision, by its new member",
      );
      await ask(
        proposer,
        spec("getRosterRevision", { revision_id: revision }),
        () => revisionExpected(rosterSeen(proposer), revision, proposer),
        "the applied revision, by its proposer",
      );
      await ask(null, spec("previewInvitationWeb", {}, { token }), () => NEUTRAL, "the used link, signed out");
      await ask(proposer, preview(), () => previewExpected(seen, token, proposer), "the used link, by its proposer");

      if (firstDays) {
        // The revised week, as the new member and as a member who was there read it: each from the rows.
        const weekOf = (account: string) => () => weekExpected(() => ({ schedule, account, now }), w.club);
        const mine = (answer: Answer) =>
          (JSON.parse(answer.body) as { proposal?: { version?: unknown; my_days?: unknown } }).proposal;
        const revised = await ask(joiner, spec("getSchedule", { club_id: w.club }), weekOf(joiner), "the week, joined");
        expect(mine(revised)).toMatchObject({ version: 2 });
        expect((mine(revised)?.my_days as unknown[]).length).toBe(1);
        await ask(proposer, spec("getSchedule", { club_id: w.club }), weekOf(proposer), "the week, by its proposer");
        // A member who was there leaves: a revision again, without them, judged row by row; the club then
        // answers the leaver nothing, and those who stay their week with nobody who left in it.
        const [leaver, gone] = others[0] ?? ["", { interval: null }];
        const stayed = schedule;
        await ask(
          leaver,
          spec("leaveClub", { club_id: w.club }, { contributions: "keep" }),
          () => leftExpected(w.club, now, "keep"),
          "a member's leave",
        );
        wrong.push(
          ...firstDaysProblems(stayed, schedule, w.club, gone.interval ?? "").map((problem) => `the leave: ${problem}`),
          ...weekChangeProblems(stayed, schedule, w.club, await changeDatesAt(db, w.club, now)).map(
            (problem) => `the leave: ${problem}`,
          ),
        );
        await ask(leaver, spec("getSchedule", { club_id: w.club }), () => NEUTRAL, "the week, by the member who left");
        const again = await ask(joiner, spec("getSchedule", { club_id: w.club }), weekOf(joiner), "the week, after it");
        expect(mine(again)).toMatchObject({ version: 3 });
        expect((mine(again)?.my_days as unknown[]).length).toBe(2);
        // The world's week in force keeps the leaver's day, named (FQ102); the first days name them nowhere.
        expect(JSON.stringify(mine(again))).not.toContain(gone.interval ?? "none");
        await ask(
          proposer,
          spec("getSchedule", { club_id: w.club }),
          weekOf(proposer),
          "the proposer's week, after it",
        );
      }

      expect({ count: wrong.length, first: wrong.slice(0, 40) }).toEqual({ count: 0, first: [] });
      expect(counted.answers).toBe(13 + others.length + (firstDays ? 6 : 0));
    },
  );
});

describe("a new member's pick through the app (spec 05; T9, T14, T19, T33; FQ125 to FQ127, FQ129 to FQ131)", () => {
  // The one place the routes and the scanner meet a pick. The club is made by the commands themselves
  // (../db/club-world.ts): Ben and Maya confirmed their first days, the days were made, and Alex joined, so a
  // pick is open for Alex alone. Each answer is judged from the rows (schedule.ts) and scanned with its
  // caller's own facts, at three instants: before any day has opened; during Maya's open Friday, when Sam
  // joins (four take one day each, and the two free days are enough for Alex and Sam, so nobody's day is
  // freed and the pick is replaced) and Maya leaves (replacing it again), and the two new members confirm,
  // which leaves all six days held; and when Omar joins as a fourth, which frees the others' second days from
  // next week, their days then cancelled, and Thursday 19 November, a freed day's date, in the morning. What
  // each join and leave did to the week and the pick is judged row by row, and the freed days' statuses and
  // the club's next day by their literal dates. Then a member's account is being deleted, and the club is
  // suspended.
  it("answers each caller the pick as the rows say, asks nobody already in the week, and replaces it as the club's size changes", async () => {
    const wrong: string[] = [];
    const counted = { answers: 0 };
    const world = db as unknown as WorldTx;
    // Wednesday 11 November 2026, midnight in New York, the club's zone.
    const start = Temporal.Instant.from("2026-11-11T05:00:00Z");
    const tag = suffix();
    const [ben, maya, alex, sam, omar] = [`Ben${tag}`, `Maya${tag}`, `Alex${tag}`, `Sam${tag}`, `Omar${tag}`];
    const built = await db.begin(async (tx) => {
      clock.set(start);
      const c = await foundedBy(tx, clock, ben);
      clock.set(start.add({ minutes: 1 }));
      await joinAs(tx, clock, c, maya, ben);
      await confirmOwnDays(tx, clock, c, ben);
      await confirmOwnDays(tx, clock, c, maya);
      clock.set(start.add({ hours: 1 }));
      await tx.savepoint((sp) => makeDays(sp, clock, c.club));
      await checkAsAtCommit(plain(tx));
      const before = await scheduleWorldOf(tx, [c.club]);
      const joinedAt = start.add({ hours: 1, minutes: 1 });
      clock.set(joinedAt);
      await joinAs(tx, clock, c, alex, ben);
      await checkAsAtCommit(plain(tx));
      const after = await scheduleWorldOf(tx, [c.club]);
      // The join: a pick for Alex, judged from the rows before and after it.
      wrong.push(
        ...weekChangeProblems(before, after, c.club, await changeDatesAt(tx, c.club, joinedAt)).map(
          (problem) => `Alex's join: ${problem}`,
        ),
      );
      const stranger = await newUser(plain(tx), `Nina${tag}`);
      return { c, stranger };
    });
    const { c, stranger } = built;
    const club = c.club;
    // Two hours in, before any day of the club has opened; later, the Friday of that week, during a day.
    let now = start.add({ hours: 2 });
    clock.set(now);
    const today = async () => (await changeDatesAt(db, club, now)).today;
    const account = (name: string) => c.user[name] ?? "";
    // Sam and Omar join later: accounts made now, so the callers can be signed in from the start.
    const samsAccount = await newUser(plain(world), sam);
    const omarsAccount = await newUser(plain(world), omar);
    const accounts = [
      account(ben),
      account(maya),
      account(alex),
      samsAccount,
      omarsAccount,
      stranger,
      elsewhere.account,
    ];
    const subjects = await db<{ account: string; subject: string }[]>`
      SELECT id AS account, auth_subject AS subject FROM app.users WHERE id IN ${db(accounts)}`;
    const callers = new Map<string, string>();
    const secrets: string[] = [];
    for (const row of subjects) {
      const authorization = bearer(await keys.signer.token(row.subject));
      secrets.push(authorization.slice("Bearer ".length));
      callers.set(row.account, authorization);
    }
    expect(callers.size).toBe(7);
    const clubs = [club, elsewhere.club];
    let schedule = await scheduleWorldOf(world, clubs);
    const spec = (id: string, path: Record<string, string>, body?: unknown): Spec => {
      const operation = operations.find((one) => one.id === id);
      if (operation === undefined) throw new Error(`the contract has no ${id}`);
      return {
        operation,
        path,
        query: {},
        headers: {
          "idempotency-key": randomUUID(),
          ...(body === undefined ? {} : { "content-type": "application/json" }),
        },
        ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      };
    };
    // Each answer, sent as `as` (null: signed out), judged from the rows after it, and scanned with that
    // caller's own facts.
    const ask = async (
      as: string | null,
      sent: Spec,
      expected: (answer: Answer, facts: Facts) => Expected | string[],
      note: string,
      key?: string,
    ): Promise<Answer> => {
      const request = render(sent);
      const authorization = as === null ? undefined : callers.get(as);
      if (authorization !== undefined) request.headers["authorization"] = authorization;
      if (key !== undefined) request.headers["idempotency-key"] = key;
      const answer = await answerOf(app, request);
      schedule = await scheduleWorldOf(world, clubs);
      const facts = await factsOf(clubs, as, {
        accounts: [stranger, samsAccount, omarsAccount],
        secrets: [...secrets],
      });
      const want = expected(answer, facts);
      const problems = Array.isArray(want)
        ? want
        : typeof want === "function"
          ? want(answer)
          : pinnedProblems(answer, want);
      scanner(
        wrong,
        note,
        () => facts,
        now,
        counted,
      )({
        problems: problems.map((problem) => `${sent.operation.id}: ${problem}`),
        answers: [{ spec: sent, answer }],
      });
      return answer;
    };
    const openPick = () => [...schedule.proposals].find(([, each]) => each.club === club && each.state === "open");
    const first = openPick()?.[0] ?? "";
    expect(schedule.proposals.get(first)).toMatchObject({ reason: "membership_change", version: 1 });
    // getSchedule and listClubs, as the rows and the club's days say.
    const week = (as: string | null, note: string) =>
      ask(
        as,
        spec("getSchedule", { club_id: club }),
        () => weekExpected(() => ({ schedule, account: as, now }), club),
        note,
      );
    const clubsOf = (as: string, note: string) =>
      ask(
        as,
        spec("listClubs", {}),
        (_answer, facts) => clubsJudge(() => ({ world: facts.world, viewer: facts.viewer, now })),
        note,
      );
    const proposalIn = (answer: Answer) =>
      (JSON.parse(answer.body) as { proposal?: Record<string, unknown> }).proposal ?? null;
    // A command, judged by `outcomeOf` on the rows before it; an accepted one by the rows after it too.
    const command = async (
      as: string | null,
      id: ScheduleCommand,
      proposal: string,
      body: {
        expected_version: number;
        weekdays: readonly ("monday" | "tuesday" | "wednesday" | "thursday" | "friday" | "saturday")[];
      },
      note: string,
      key?: string,
    ): Promise<Answer> => {
      const before = schedule;
      const outcome = as === null ? UNAUTHENTICATED : outcomeOf(before, id, proposal, as, body);
      const date = await today();
      return ask(
        as,
        spec(id, { proposal_id: proposal }, body),
        (answer) => {
          if (outcome !== "ok") return outcome;
          const viewer = viewerIn(schedule, club, as) ?? "";
          return [
            ...sameBody("the proposal", proposalFor(schedule, proposal, viewer))(answer),
            ...changeProblems(before, schedule, id, proposal, as, body.weekdays, date, now),
          ];
        },
        note,
        key,
      );
    };
    const status = async (answer: Promise<Answer>) => (await answer).status;

    // Reading it: the members already in the week see none, the new member sees it, and nobody else anything.
    const bens = await week(account(ben), "the week, by a member already in it");
    expect(proposalIn(bens)).toBeNull();
    const mayas = await week(account(maya), "the week, by another member already in it");
    expect(proposalIn(mayas)).toBeNull();
    const alexes = await week(account(alex), "the week, by the new member");
    expect(proposalIn(alexes)).toMatchObject({ id: first, my_days: ["wednesday", "saturday"], my_state: "choosing" });
    for (const [who, note] of [
      [stranger, "a stranger"],
      [elsewhere.account, "a member of another club"],
    ] as const) {
      expect((await week(who, `the week, by ${note}`)).status).toBe(404);
      const days = { expected_version: 1, weekdays: ["wednesday", "saturday"] } as const;
      expect(await status(command(who, "confirmScheduleDays", first, days, `a confirmation by ${note}`))).toBe(404);
    }
    await ask(null, spec("getSchedule", { club_id: club }), () => UNAUTHENTICATED, "the week, signed out");
    await command(null, "confirmScheduleDays", first, { expected_version: 1, weekdays: ["monday"] }, "signed out");
    // The members already in the week aren't in it (FQ126): the neutral answer, as to a stranger (T14).
    const bensDays = { expected_version: 1, weekdays: ["monday", "thursday"] } as const;
    expect(await status(command(account(ben), "confirmScheduleDays", first, bensDays, "Ben's confirmation"))).toBe(404);
    expect(
      await status(
        command(account(maya), "chooseScheduleDays", first, { ...bensDays, weekdays: ["tuesday"] }, "Maya's choice"),
      ),
    ).toBe(404);

    // Refused in the contract's order, for the new member.
    const alexsDays = { expected_version: 1, weekdays: ["wednesday", "saturday"] } as const;
    expect(
      await status(
        command(account(alex), "confirmScheduleDays", first, { ...alexsDays, expected_version: 2 }, "a version"),
      ),
    ).toBe(409);
    expect(
      await status(command(account(alex), "confirmScheduleDays", first, bensDays, "a confirmation of Ben's days")),
    ).toBe(403);
    expect(
      await status(
        command(
          account(alex),
          "chooseScheduleDays",
          first,
          { ...alexsDays, weekdays: ["tuesday"] },
          "a choice of Maya's day",
        ),
      ),
    ).toBe(403);
    expect(
      await status(
        command(
          account(alex),
          "confirmScheduleDays",
          first,
          { ...alexsDays, weekdays: ["wednesday"] },
          "one day of two",
        ),
      ),
    ).toBe(403);
    // Alex chooses Saturday alone, then both again: nothing moves for anyone else (T33).
    const key = randomUUID();
    const chosen = await command(
      account(alex),
      "chooseScheduleDays",
      first,
      { ...alexsDays, weekdays: ["saturday"] },
      "a choice",
      key,
    );
    expect(JSON.parse(chosen.body)).toMatchObject({ version: 1, my_days: ["saturday"] });
    await ask(
      account(alex),
      spec("chooseScheduleDays", { proposal_id: first }, { ...alexsDays, weekdays: ["saturday"] }),
      (answer) => (said(answer) === said(chosen) ? [] : ["a retry got another answer (T19)"]),
      "the choice again, under its key",
      key,
    );
    expect(await status(command(account(alex), "chooseScheduleDays", first, alexsDays, "the days again"))).toBe(200);
    expect(said(await week(account(ben), "the week, after the new member chose"))).toBe(said(bens));
    expect(said(await week(account(maya), "the week, after the new member chose, again"))).toBe(said(mayas));

    // Friday 13 November, noon in New York: Maya's Friday is open. Sam joins: four members take one day each,
    // and Wednesday and Saturday, the two days nobody has, are enough for Alex and Sam, so Ben and Maya keep
    // both their days (FQ125, FQ131), no week is written, and the pick is replaced for one day each.
    now = Temporal.Instant.from("2026-11-13T17:00:00Z");
    clock.set(now);
    const unjoined = schedule;
    await db.begin(async (tx) => {
      await joinAs(tx, clock, c, sam, ben, samsAccount);
      await checkAsAtCommit(plain(tx));
    });
    schedule = await scheduleWorldOf(world, clubs);
    wrong.push(
      ...weekChangeProblems(unjoined, schedule, club, await changeDatesAt(db, club, now)).map(
        (problem) => `Sam's join: ${problem}`,
      ),
    );
    const second = openPick()?.[0] ?? "";
    expect(second).not.toBe(first);
    expect(schedule.proposals.get(first)).toMatchObject({ state: "superseded", replacedBy: second });
    expect(schedule.proposals.get(second)).toMatchObject({ daysPerMember: 1, version: 1 });
    await clubsOf(account(ben), "the clubs, by a member already in the week, during the open day");
    await week(account(ben), "the week, after the fourth member joined");
    expect(proposalIn(await week(account(sam), "the week, by the fourth member"))).toMatchObject({
      id: second,
      my_days: ["saturday"],
    });
    const replaced = await command(account(alex), "confirmScheduleDays", first, alexsDays, "the replaced pick");
    expect(JSON.parse(replaced.body)).toEqual({ code: "MEMBERSHIP_CHANGED", current_id: second });
    // Sam, whom the first pick never included, and Ben, whom neither does, get the neutral answer (T14).
    expect(await status(command(samsAccount, "confirmScheduleDays", first, alexsDays, "Sam, on the first pick"))).toBe(
      404,
    );
    expect(
      await status(
        command(
          account(ben),
          "confirmScheduleDays",
          second,
          { ...bensDays, weekdays: ["monday"] },
          "Ben, on the second",
        ),
      ),
    ).toBe(404);

    // Maya leaves during the open day: three members take two days each again. Nobody's days come back; Alex
    // and Sam pick two each in a third pick, each holding first the day they held in the second: Alex's
    // Wednesday and Sam's Saturday (FQ125, FQ126; FQ131's reading of a replaced pick).
    const stayed = schedule;
    await ask(
      account(maya),
      spec("leaveClub", { club_id: club }, { contributions: "keep" }),
      () => leftExpected(club, now, "keep"),
      "a member's leave",
    );
    wrong.push(
      ...weekChangeProblems(stayed, schedule, club, await changeDatesAt(db, club, now)).map(
        (problem) => `Maya's leave: ${problem}`,
      ),
      ...firstDaysProblems(stayed, schedule, club, c.member[maya] ?? "").map((problem) => `Maya's leave: ${problem}`),
    );
    const third = openPick()?.[0] ?? "";
    expect(third).not.toBe(second);
    expect(schedule.proposals.get(second)).toMatchObject({ state: "superseded", replacedBy: third });
    expect((await week(account(maya), "the week, by the member who left")).status).toBe(404);
    for (const id of [first, second]) {
      const named = await command(account(alex), "confirmScheduleDays", id, alexsDays, "an earlier pick");
      expect(JSON.parse(named.body)).toEqual({ code: "MEMBERSHIP_CHANGED", current_id: third });
    }
    const alexNow = proposalIn(await week(account(alex), "the week, after the leave"));
    expect(alexNow).toMatchObject({ id: third, version: 1, my_days: ["tuesday", "wednesday"] });
    expect(proposalIn(await week(samsAccount, "the week, by the fourth member, after the leave"))).toMatchObject({
      id: third,
      my_days: ["friday", "saturday"],
    });
    // Nothing of the third pick names Maya.
    expect(JSON.stringify(alexNow)).not.toContain(c.member[maya] ?? "none");

    // Alex and Sam confirm: each a new week, Alex's days from Tuesday 17 and Wednesday 18 November; Sam's
    // confirmation applies the pick.
    const alexsNew = { expected_version: 1, weekdays: ["tuesday", "wednesday"] } as const;
    const alexConfirmed = await command(
      account(alex),
      "confirmScheduleDays",
      third,
      alexsNew,
      "the new member's confirmation",
    );
    expect(JSON.parse(alexConfirmed.body)).toMatchObject({ state: "open", version: 1, my_state: "confirmed" });
    const samsNew = { expected_version: 1, weekdays: ["friday", "saturday"] } as const;
    const samConfirmed = await command(samsAccount, "confirmScheduleDays", third, samsNew, "the last confirmation");
    expect(JSON.parse(samConfirmed.body)).toMatchObject({ state: "applied", version: 2, my_state: "confirmed" });
    await week(account(ben), "the week, once the pick applied");
    await clubsOf(account(alex), "the clubs, by a new member");

    // Ben, Alex and Sam hold all six days. Omar joins: no day is free for a fourth, so each keeps their first
    // day from Monday (Ben's Monday, Alex's Tuesday, Sam's Friday), and the others leave the week from next
    // week, their days then cancelled (the founder's answer on three to four members, FQ131). Ben's Thursdays
    // were made at the start, four weeks ahead. Omar joins a minute after the others' confirmations, so after
    // Sam by the clock, not by their ids: the fourth to join is the fourth in spec 05's table, whose day is
    // Thursday, one of the three freed.
    now = now.add({ minutes: 1 });
    clock.set(now);
    const beforeOmar = schedule;
    await db.begin(async (tx) => {
      await joinAs(tx, clock, c, omar, ben, omarsAccount);
      await checkAsAtCommit(plain(tx));
    });
    schedule = await scheduleWorldOf(world, clubs);
    wrong.push(
      ...weekChangeProblems(beforeOmar, schedule, club, await changeDatesAt(db, club, now)).map(
        (problem) => `Omar's join: ${problem}`,
      ),
    );
    const bensThursdays = await db<{ local_date: string; status: string }[]>`
      SELECT local_date::text AS local_date, status FROM app.occurrences
       WHERE club_id = ${club} AND star_interval_id = ${c.member[ben] ?? ""} AND EXTRACT(isodow FROM local_date) = 4
       ORDER BY local_date`;
    expect(bensThursdays).toEqual([
      { local_date: "2026-11-12", status: "scheduled" },
      { local_date: "2026-11-19", status: "cancelled" },
      { local_date: "2026-11-26", status: "cancelled" },
      { local_date: "2026-12-03", status: "cancelled" },
      { local_date: "2026-12-10", status: "cancelled" },
    ]);
    const fourth = openPick()?.[0] ?? "";
    expect(schedule.proposals.get(fourth)).toMatchObject({ daysPerMember: 1, version: 1 });
    expect(proposalIn(await week(omarsAccount, "the week, by a fourth member with no day free"))).toMatchObject({
      id: fourth,
      my_days: ["thursday"],
    });
    await week(account(ben), "the week, by a member whose second day was freed");
    // Thursday 19 November, 6 AM in New York: Ben's Thursday was freed, so the club's next day is Ben's
    // Monday 23 November, never the 19th (T9).
    now = Temporal.Instant.from("2026-11-19T11:00:00Z");
    clock.set(now);
    const onTheFreedDate = await clubsOf(account(ben), "the clubs, on a freed day's date");
    const listed = (JSON.parse(onTheFreedDate.body) as { clubs: { id: string; next_day?: { local_date: string } }[] })
      .clubs;
    expect(listed.find((each) => each.id === club)?.next_day?.local_date).toBe("2026-11-23");

    // A member whose account is being deleted: the gate's 401 before anything of the club (T27).
    await db`UPDATE app.users SET state = 'deleting', deletion_requested_at = ${now}
              WHERE id = ${account(alex)}`;
    // Judged as the gate's answer (./account.ts `gateOf`), which comes before the rows of any club.
    expect(
      (
        await ask(
          account(alex),
          spec("getSchedule", { club_id: club }),
          () => UNAUTHENTICATED,
          "the week, by a member whose account is being deleted",
        )
      ).status,
    ).toBe(401);
    expect(
      (
        await ask(
          account(alex),
          spec("confirmScheduleDays", { proposal_id: third }, alexsNew),
          () => UNAUTHENTICATED,
          "a confirmation by a member whose account is being deleted",
        )
      ).status,
    ).toBe(401);
    await week(account(ben), "the week, beside an account being deleted");
    // The club suspended: nothing for its own members either.
    await db`UPDATE app.clubs SET suspended_at = ${now} WHERE id = ${club}`;
    expect((await week(account(ben), "the week, in a suspended club")).status).toBe(404);
    expect(
      await status(command(samsAccount, "confirmScheduleDays", third, samsNew, "a confirmation in a suspended club")),
    ).toBe(404);

    expect({ count: wrong.length, first: wrong.slice(0, 40) }).toEqual({ count: 0, first: [] });
    expect(counted.answers).toBe(44);
  });
});

describe("callers without a session, in each state of the drop and phase of the day (T14, T27, T53)", () => {
  it("answers each the same whatever the ids name, the gate's one 401, the neutral not-found for a public route that names something, or the health check's 204, and leaks nothing the scanner can find", async () => {
    const wrong: string[] = [];
    const counted = { answers: 0, expected: 0 };
    // Each way a token fails to be a session, signed by real keys and naming an account that exists, beside
    // the callers that need none (harness.ts): none of them may get what that account would.
    const callers = [...SIGNED_OUT, ...(await tokenCallers(keys, elsewhere.subject))];
    expect(callers.length).toBeGreaterThanOrEqual(19);
    const secrets = callers.flatMap((caller) =>
      caller.authorization === null ? [] : [caller.authorization.slice("Bearer ".length)],
    );
    for (const state of STATES) {
      const cell = await db.begin(async (tx) => {
        const w = await newWorld(plain(tx), suffix());
        const { drop, video } = await twoContributors(tx, w);
        const { reservation, upload } = await releasedSlot(tx, w);
        const proposal = await addFirstDays(tx, w);
        await putInState(tx, w, state, { drop, video });
        await checkAsAtCommit(plain(tx));
        const targets: Targets = {
          club: w.club,
          drop,
          video,
          day: w.day,
          author: w.ben.interval,
          star: w.ana.interval,
          proposal,
          reservation,
          upload,
          ...(await rosterTargets(tx, w)),
        };
        await checkBoundRows(tx, targets);
        return { w, targets };
      });
      const facts = await factsOf([cell.w.club, elsewhere.club], null, { accounts: [cell.w.dan.user], secrets });
      // The signed-out page's route reads a body: a token nobody made, so it names nothing (T14).
      const noToken = freshToken();
      const specs = operations
        .flatMap((operation) => specsFor(operation, cell.targets, "Bearer unused"))
        .map((spec) => genericBodyFor(spec, cell.targets.revision, noToken));
      for (const phase of Object.keys(PHASES) as Phase[]) {
        const now = PHASES[phase];
        clock.set(now);
        const record = scanner(wrong, `${state.name}, ${phase}`, () => facts, now, counted);
        for (const spec of specs) {
          const expected: Expected = HEALTH_JUDGED.has(spec.operation.id)
            ? healthExpected
            : PUBLIC.has(spec.operation.id)
              ? NEUTRAL
              : UNAUTHENTICATED;
          counted.expected += signedOutCount(spec, callers);
          record(await signedOutStep(app, spec, elsewhere, expected, callers));
        }
        // An update is refused at the gate before its body is read: a valid body, a broken one and none.
        const update = specs.find((spec) => spec.operation.id === "updateMe");
        if (update === undefined) throw new Error("the contract has no updateMe");
        const step: Step = { problems: [], answers: [] };
        for (const caller of callers) {
          for (const payload of ['{"expected_version":0,"display_name":"Ana"}', "{bad", ""]) {
            const headers = Object.fromEntries(
              Object.entries(update.headers).filter(([name]) => name !== "authorization"),
            );
            if (caller.authorization !== null) headers["authorization"] = caller.authorization;
            const sent: Spec = {
              ...update,
              headers: { ...headers, "content-type": "application/json" },
              body: payload,
            };
            const answer = await answerOf(app, render(sent));
            step.answers.push({ spec: sent, answer });
            for (const problem of pinnedProblems(answer, UNAUTHENTICATED))
              step.problems.push(`updateMe, ${caller.name}, a body of ${String(payload.length)} bytes: ${problem}`);
          }
        }
        counted.expected += step.answers.length;
        record(step);
      }
    }
    console.log(`callers without a session: ${String(counted.answers)} answers scanned`);
    expect({ count: wrong.length, first: wrong.slice(0, 40) }).toEqual({ count: 0, first: [] });
    expect(counted.answers).toBe(counted.expected);
    expect(counted.answers).toBeGreaterThan(STATES.length * Object.keys(PHASES).length * operations.length * 3);
  });
});

describe("the API's log, at production's level (T52, T16; the outside audit's A14)", () => {
  it("wrote one request line for every request, and no line holds content, a kept-back value or a token", () => {
    const wrong: string[] = [];
    readLog(wrong, "after every cell");
    // Every line again, against all the matrix gathered: a token an answer gave after its line was read, or
    // text a later request carried.
    for (const [index, line] of logLines.entries())
      for (const problem of logProblems(line, logFacts)) wrong.push(`line ${String(index)}, read again: ${problem}`);
    console.log(
      `the API's log: ${String(logLines.length)} lines read twice, for ${String(sentTo(app))} requests, against ` +
        `${String(logFacts.texts.size)} texts, ${String(logFacts.keptBack.size)} kept-back values and ` +
        `${String(logFacts.secrets.size)} tokens, with ${String(madeIds.size)} request ids the app's generator made`,
    );
    // What the run asked of each route and what it answered, from the request lines, for Gate A's report on the club
    // routes (docs/plans/api-b2-gate-a-half.md section 2): a print, which the assertions below don't read.
    console.log(`the API's requests by operation and status: ${JSON.stringify(requestsByOperation(logLines))}`);
    expect(wrong.slice(0, 40)).toEqual([]);
    expect(logAnswers).toBeGreaterThan(0);
    expect(lineCounts(0, 0)).toEqual([]);
    expect(logLines.filter(isRequestLine)).toHaveLength(sentTo(app));
    // One id from the wrapped generator for each request: none made elsewhere, and none twice.
    expect(madeIds.size).toBe(sentTo(app));
    expect(sentTo(app)).toBeGreaterThanOrEqual(logAnswers);
    // The scan had something to look for.
    expect(logFacts.texts.size).toBeGreaterThan(0);
    expect(logFacts.keptBack.size).toBeGreaterThan(0);
    expect(logFacts.secrets.size).toBeGreaterThan(0);
  });
});
