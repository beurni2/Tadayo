/// <reference lib="esnext.temporal" />
// The leak scanner's own tests (TECH-DESIGN section 8; T10, T12, T14, T16; Q07): clean answers
// pass, and each planted leak is caught by the check meant to catch it, so a check removed or
// loosened fails here. No database: the world is written out below, as the matrix reads it from its
// rows.

import { Buffer } from "node:buffer";
import { createHash } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { STATUS_CODES } from "node:http";
import { join, posix } from "node:path";
import Fastify from "fastify";
import ts from "typescript";
import { describe, expect, it } from "vitest";
import { answerOf } from "./harness.ts";
import { contractOperations, isObject, readDocument, resolve, type Json, type JsonObject } from "./operations.ts";
import {
  BEFORE_REVEAL,
  BEFORE_REVEAL_OPERATIONS,
  ERROR_CLASSES,
  LOG_KEYS,
  LOG_KINDS,
  LOG_LINES,
  LONG_OPENSSL_CODES,
  Needles,
  PINO_KEYS,
  SERVED_FOR_A_REASON,
  keyWords,
  logProblems,
  neverKey,
  scan,
  worldTexts,
  type Answer,
  type Check,
  type MediaClass,
  type ScanContext,
  type Viewer,
  type WorldAccount,
  type WorldDay,
  type WorldDrop,
  type WorldFacts,
  type WorldInvitation,
  type WorldUpload,
  type WorldReservation,
} from "./scanner.ts";

const document = readDocument();
/** T10's never-list as the scanner read it before the outside audit's A14: a word between underscores. */
const OLD_NEVER_KEY = new RegExp(
  "(^|_)(url|uri|href|src|link|token|thumbnail|thumb|poster|blur|blurhash|hash|colour|color|width|height|" +
    "dimension|aspect|ratio|embed|html|source|provider|alt|exif|captured|capture|duration|size|bytes|highlight|" +
    "title|waveform|original|media_version)s?(_|$)",
  "i",
);
const operations = new Map(contractOperations(document).map((operation) => [operation.id, operation]));

function operation(id: string) {
  const found = operations.get(id);
  if (!found) throw new Error(id);
  return found;
}

const REVEAL = Temporal.Instant.from("2026-11-07T07:00:00Z");
const COLLECTING = REVEAL.subtract({ microseconds: 1 });
const OPEN = REVEAL.add({ hours: 2 });

// Ana's club: Ana, Ben and Cleo; Fay, who left it after the drops were committed; Eve, who joined
// after them; and Gus and Hal, who joined after Fay left. Stan is in another club, with a day and a drop
// of Stan's own. Each has an account (`acct_ana`, and so on), and so have Dan, who is in no club and
// hasn't finished their profile, and Mo, who accepted an invitation to Ana's club and waits on the roster.
const ana = "itv_ana";
const ben = "itv_ben";
const cleo = "itv_cleo";
const eve = "itv_eve";
const fay = "itv_fay";
const gus = "itv_gus";
const hal = "itv_hal";
const stan = "itv_stan";

const instant = (text: string) => Temporal.Instant.from(text);

function drop(
  author: string,
  day: string,
  media: MediaClass,
  caption: string | null,
  audience: string[],
  comments: string[] = [],
): WorldDrop {
  return { author, day, media, state: "active", endedAt: null, caption, audience: new Set(audience), comments };
}

function member(club: string, name: string, joined: string, left: string | null = null) {
  return {
    club,
    account: `acct_${name.toLowerCase()}`,
    name,
    joinedAt: instant(joined),
    leftAt: left === null ? null : instant(left),
  };
}

function reservation(
  interval: string,
  state: WorldReservation["state"],
  expiresAt: Temporal.Instant,
): WorldReservation {
  return { interval, day: "occ_sat", media: "photo", state, expiresAt, drop: null };
}

function day(club: string, star: string, reveal: string, close: string, collecting: string): WorldDay {
  return {
    club,
    star,
    localDate: reveal.slice(0, 10),
    revealAt: instant(reveal),
    closeAt: instant(close),
    collectingFrom: instant(collecting),
    status: "scheduled",
  };
}

/** The account of the person named `who`: `acct_cleo` for Cleo's interval `itv_cleo`. */
const acct = (who: string) => `acct_${who.replace(/^itv_/, "")}`;

function accountOf(name: string | null, version: number, over: Partial<WorldAccount> = {}): WorldAccount {
  return { state: "active", deletionRequestedAt: null, name, avatar: null, ageConfirmed: true, version, ...over };
}

/** The token of the link Ben made, which its row keeps only the SHA-256 of, and another link's. */
const BENS_TOKEN = "b".repeat(43);
const OTHER_TOKEN = "o".repeat(43);
const sha256 = (token: string) => createHash("sha256").update(token).digest("hex");

function invitationOf(
  boundTo: string | null,
  joined: boolean,
  inviterName: string,
  proposedBy: string,
  token = OTHER_TOKEN,
  candidate = "cand_other",
): WorldInvitation {
  return {
    candidate,
    boundTo,
    club: "clb_sat",
    joined,
    clubName: "Saturday People",
    inviterName,
    proposedBy,
    tokenSha256: sha256(token),
    dead: false,
    expiresAt: instant("2026-11-13T12:00:00Z"),
    roster: null,
  };
}

/** The objects of Ben's and Cleo's pending uploads: 32 base64url characters, as the server makes them. */
const BENS_OBJECT = "BenObjectKey0123456789abcdefghij";
const CLEOS_OBJECT = "CleoObjectKey123456789abcdefghij";

function uploadOf(owner: string, state: WorldUpload["state"], objectKey: string): WorldUpload {
  return {
    owner,
    purpose: "drop_photo",
    reservation: `rsv_${objectKey.slice(0, 8)}`,
    state,
    rejection: null,
    expiresAt: instant("2026-11-08T06:59:59Z"),
    objectKey,
    contentType: "image/jpeg",
    byteSize: 2_500_000,
  };
}

const world: WorldFacts = {
  drops: new Map([
    ["drp_ben", drop(ben, "occ_sat", "photo", "From Ben", [ana, ben, cleo])],
    ["drp_cleo", drop(cleo, "occ_sat", "external_video", "See https://example.org/x", [ana, ben, cleo])],
    ["drp_secret", drop(ana, "occ_sat", "photo", "Only for Ben", [ana, ben])],
    [
      "drp_quote",
      drop(ben, "occ_sat", "photo", "Like https://www.tiktok.com/@cleo/video/7312345678901234567", [ana, ben, cleo]),
    ],
    ["drp_old", drop(ben, "occ_old", "photo", null, [ana, ben, cleo], ["Lovely light"])],
    // Fay's own, on the day before Fay left; Fay's interval has ended, so it is in no audience of Fay's.
    ["drp_fay", drop(fay, "occ_old", "photo", "From Fay", [ana, ben, cleo], ["Nice one"])],
    ["drp_stan", drop(stan, "occ_far", "photo", "Far away", [stan])],
    // Cleo's photo, withdrawn while collecting: its slot is released (spec 11).
    [
      "drp_cleo_gone",
      {
        ...drop(cleo, "occ_sat", "photo", null, [ana, ben, cleo]),
        state: "withdrawn",
        endedAt: instant("2026-11-05T12:00:00Z"),
      },
    ],
    // Cleo's photo on last week's day, withdrawn after it opened: its slot stays taken (spec 11).
    [
      "drp_cleo_late",
      {
        ...drop(cleo, "occ_old", "photo", null, [ana, ben, cleo]),
        state: "withdrawn",
        endedAt: instant("2026-10-31T09:00:00Z"),
      },
    ],
  ]),
  days: new Map([
    ["occ_sat", day("clb_sat", ana, "2026-11-07T07:00:00Z", "2026-11-08T01:00:00Z", "2026-11-02T08:00:00Z")],
    ["occ_old", day("clb_sat", ana, "2026-10-31T07:00:00Z", "2026-11-01T01:00:00Z", "2026-10-26T08:00:00Z")],
    ["occ_next", day("clb_sat", ana, "2026-11-14T07:00:00Z", "2026-11-15T01:00:00Z", "2026-11-09T08:00:00Z")],
    ["occ_far", day("clb_far", stan, "2026-11-07T07:00:00Z", "2026-11-08T01:00:00Z", "2026-11-02T08:00:00Z")],
  ]),
  members: new Map([
    [ana, member("clb_sat", "Ana", "2026-10-01T10:00:00Z")],
    [ben, member("clb_sat", "Ben", "2026-10-01T12:00:00Z")],
    [cleo, member("clb_sat", "Cleo", "2026-10-01T12:00:00Z")],
    [eve, member("clb_sat", "Eve", "2026-11-06T20:10:00Z")],
    [fay, member("clb_sat", "Fay", "2026-10-01T12:00:00Z", "2026-11-06T21:00:00Z")],
    [gus, member("clb_sat", "Gus", "2026-11-06T22:00:00Z")],
    [hal, member("clb_sat", "Hal", "2026-11-06T23:00:00Z")],
    [stan, member("clb_far", "Stan", "2026-10-01T10:00:00Z")],
  ]),
  clubs: new Map([
    // Mo, a label from a revision long ago; and Gus's own name, the label of the revision that
    // brought Gus in, made after Fay left (FQ66: a joiner's label is their profile name).
    [
      "clb_sat",
      {
        name: "Saturday People",
        suspendedAt: null,
        labels: new Map([
          ["Mo", instant("2026-10-01T09:00:00Z")],
          ["Gus", instant("2026-11-06T21:30:00Z")],
        ]),
      },
    ],
    ["clb_far", { name: "Far Club", suspendedAt: null, labels: new Map<string, Temporal.Instant>() }],
  ]),
  // Cleo's live slot, one Cleo's photo used, and one past its expiry not yet marked; Ana's live slot.
  reservations: new Map([
    ["rsv_cleo", reservation(cleo, "live", REVEAL)],
    ["rsv_cleo_used", reservation(cleo, "consumed", REVEAL)],
    ["rsv_cleo_lapsed", reservation(cleo, "live", instant("2026-11-07T06:00:00Z"))],
    ["rsv_ana", reservation(ana, "live", REVEAL)],
  ]),
  // Ben's photo waiting for its bytes, Ben's earlier one being prepared, and Cleo's waiting too.
  uploads: new Map([
    ["upl_ben", uploadOf(acct(ben), "pending", BENS_OBJECT)],
    ["upl_ben_prep", uploadOf(acct(ben), "preparing", "BenPreparingObject0123456789abcd")],
    ["upl_cleo", uploadOf(acct(cleo), "pending", CLEOS_OBJECT)],
  ]),
  canaries: new Map([
    [BENS_OBJECT, []],
    ["BenPreparingObject0123456789abcd", []],
    [CLEOS_OBJECT, []],
    ["https://www.tiktok.com/@cleo/video/7312345678901234567", ["drp_cleo"]],
    ["7312345678901234567", ["drp_cleo"]],
    ["v_q1w2e3", ["drp_ben"]],
    ["v_old", ["drp_old"]],
    ["uploads/raw_q1w2e3", []],
    ["v_pending", []],
  ]),
  // Each person's account, Dan's with no name yet and Mo's; Cleo's has an avatar.
  accounts: new Map([
    [acct(ana), accountOf("Ana", 1)],
    [acct(ben), accountOf("Ben", 3)],
    [acct(cleo), accountOf("Cleo", 4, { avatar: "v_avatar_cleo" })],
    [acct(eve), accountOf("Eve", 1)],
    [acct(fay), accountOf("Fay", 2)],
    [acct(gus), accountOf("Gus", 1)],
    [acct(hal), accountOf("Hal", 1)],
    [acct(stan), accountOf("Stan", 1)],
    ["acct_dan", accountOf(null, 0, { ageConfirmed: false })],
    ["acct_mo", accountOf("Mo", 1)],
  ]),
  // Mo's, from Ana, which waits on the roster; one Fay accepted, from Hal, who joined after Fay left; and Eve's.
  invitations: new Map<string, WorldInvitation>([
    ["inv_mo", invitationOf("acct_mo", false, "Ana", ana)],
    ["inv_fay", invitationOf(acct(fay), false, "Hal", hal)],
    // Eve's, which Eve used to join: a membership now.
    ["inv_eve", invitationOf(acct(eve), true, "Ana", ana)],
    // A link Ben made for someone Ben proposed, which nobody has used; and one Fay made before Fay left.
    ["inv_bens", invitationOf(null, false, "Ben", ben, BENS_TOKEN, "cand_new")],
    // Another link Ben made, for another candidate Ben proposed.
    ["inv_bens_other", invitationOf(null, false, "Ben", ben, OTHER_TOKEN, "cand_second")],
    ["inv_fays", invitationOf(null, false, "Fay", fay)],
  ]),
};

/** A caller with a session whose account is `account` and who holds no interval. */
const alone = (account: string, texts: string[] = []): Viewer => ({
  account,
  intervals: new Set(),
  texts: new Set(texts),
});

function context(id: string, viewer: string, overrides: Partial<ScanContext> = {}): ScanContext {
  return {
    document,
    operation: operation(id),
    skeleton: false,
    viewer: { account: acct(viewer), intervals: new Set([viewer]), texts: new Set() },
    world,
    now: COLLECTING,
    ...overrides,
  };
}

const person = (interval: string, name: string) => ({ membership_id: interval, display_name: name });
/** Cleo as members see her while her interval is active: her name, and her account's avatar (FQ74). */
const cleosPerson = () => ({ ...person(cleo, "Cleo"), avatar_version: "v_avatar_cleo" });
const club = (viewer = cleo) => ({
  id: "clb_sat",
  name: "Saturday People",
  timezone: "Europe/London",
  my_membership_id: viewer,
});
const occurrence = (id: string, date: string, reveal: string, close: string, phase: string) => ({
  id,
  club_id: "clb_sat",
  star: person(ana, "Ana"),
  local_date: date,
  reveal_at: reveal,
  close_at: close,
  phase,
});
const saturday = occurrence("occ_sat", "2026-11-07", "2026-11-07T07:00:00Z", "2026-11-08T01:00:00Z", "collecting");
const lastSaturday = occurrence("occ_old", "2026-10-31", "2026-10-31T07:00:00Z", "2026-11-01T01:00:00Z", "past");
const nextSaturday = occurrence("occ_next", "2026-11-14", "2026-11-14T07:00:00Z", "2026-11-15T01:00:00Z", "collecting");

const bensCard = () => ({
  view: "caption",
  id: "drp_ben",
  author: person(ben, "Ben"),
  media_class: "photo",
  caption: "From Ben",
});
const cleosCard = () => ({
  view: "caption",
  id: "drp_cleo",
  author: cleosPerson(),
  media_class: "external_video",
  caption: "See https://example.org/x",
});
const bensOwnCard = () => ({
  view: "own",
  id: "drp_ben",
  author: person(ben, "Ben"),
  media_class: "photo",
  caption: "From Ben",
  highlight: true,
  state: "added",
  version: 1,
});
const bensRevealedCard = (reactions: unknown[] = []) => ({
  view: "revealed",
  id: "drp_ben",
  author: person(ben, "Ben"),
  media_class: "photo",
  caption: "From Ben",
  highlight: true,
  photo: { width: 1200, height: 900, media_version: "v_q1w2e3" },
  reactions,
  viewer_favourite: false,
});

/** The viewer's own place in Saturday: Ana's day, which Eve and Gus joined after it started collecting. */
const placeIn = (viewer: string) => ({ is_star: viewer === ana, joined_later: viewer === eve || viewer === gus });

function upcomingDay(drops: unknown[], viewer = cleo) {
  return {
    stage: "upcoming",
    server_now: "2026-11-07T06:59:59Z",
    occurrence: saturday,
    club: club(viewer),
    viewer: placeIn(viewer),
    drops,
  };
}

/** A revealed day's card carries its section: Ana's own drops are the star's, everyone else's friends' (T35). */
const inSaturday = (drop: unknown) => {
  const card = drop as { author: { membership_id: string } };
  return { ...card, section: card.author.membership_id === ana ? "star" : "friends" };
};

function revealedDay(drops: unknown[], highlights: unknown[], viewer = cleo) {
  return {
    stage: "revealed",
    server_now: "2026-11-07T09:00:00Z",
    occurrence: { ...saturday, phase: "open" },
    club: club(viewer),
    viewer: placeIn(viewer),
    drops: drops.map(inSaturday),
    highlights,
  };
}

function ownContribution(id: string, caption: string, viewer = cleo) {
  return {
    drop_id: id,
    club: club(viewer),
    occurrence: saturday,
    media_class: world.drops.get(id)?.media ?? "photo",
    caption,
    state: "added",
    version: 1,
  };
}

const AFTER_CLOSE = Temporal.Instant.from("2026-11-08T02:00:00Z");
const pastSaturday = { ...saturday, phase: "past" };
/** An allowance by role (T17): Cleo, a friend in Ana's Saturday, has three drops, two photos and one link. */
const allowance = (
  added: number,
  external: number,
  reserved: number,
  externalReserved: number,
  role: "star" | "friend" = "friend",
) => ({
  added,
  reserved,
  limit: role === "star" ? 6 : 3,
  photo_added: added - external,
  photo_reserved: reserved - externalReserved,
  photo_limit: role === "star" ? 6 : 2,
  external_added: external,
  external_reserved: externalReserved,
  external_limit: role === "star" ? 2 : 1,
  is_star: role === "star",
});
const cleosOwnCard = () => ({
  view: "own",
  id: "drp_cleo",
  author: cleosPerson(),
  media_class: "external_video",
  caption: "See https://example.org/x",
  highlight: false,
  state: "added",
  version: 1,
});
const ownDay = (counts: ReturnType<typeof allowance>) => ({
  server_now: "2026-11-07T06:59:59Z",
  occurrence: saturday,
  club: club(),
  allowance: counts,
  highlight: { version: 1 },
  drops: [cleosOwnCard()],
});
const waitingHome = (now: string, recent: unknown[], viewer = cleo) => ({
  mode: "waiting",
  server_now: now,
  club: club(viewer),
  club_today: now.slice(0, 10),
  next: nextSaturday,
  recent_days: recent,
});
const comments = (author: unknown, text: string) => ({
  items: [{ id: "cmt_1", author, text, edited: false }],
  thread_muted: false,
});
const clubSummary = (viewer: string) => ({ ...club(viewer), state: "active", member_count: 5 });

const HEADERS = { "content-type": "application/json; charset=utf-8", "cache-control": "private, no-store" };

function answer(body: unknown, status = 200, headers: Record<string, string> = {}): Answer {
  return {
    status,
    reason: STATUS_CODES[status] ?? "",
    headers: { ...HEADERS, ...headers },
    body: JSON.stringify(body),
  };
}

/** An answer with no body. */
function bare(status: number, headers: Record<string, string> = {}): Answer {
  return { status, reason: STATUS_CODES[status] ?? "", headers, body: "" };
}

function checks(found: { check: Check }[]): Check[] {
  return [...new Set(found.map((finding) => finding.check))].sort();
}

function at(found: { check: Check; at: string }[], check: Check): string[] {
  return found.filter((finding) => finding.check === check).map((finding) => finding.at);
}

describe("the leak scanner passes what may be shown", () => {
  it("passes a day before the reveal with Ben's and Cleo's caption cards, to Cleo", () => {
    expect(scan(answer(upcomingDay([bensCard(), cleosCard()])), context("getOccurrence", cleo))).toEqual([]);
  });

  it("passes the author's own card beside another's caption card, to the author (TECH-DESIGN section 8)", () => {
    const body = upcomingDay([bensOwnCard(), cleosCard()], ben);
    expect(scan(answer(body), context("getOccurrence", ben))).toEqual([]);
  });

  it("passes a caption that holds a link of its own, as the world stored it (T13)", () => {
    expect(scan(answer(upcomingDay([cleosCard()])), context("getOccurrence", cleo))).toEqual([]);
  });

  it("passes a caption card whose author carries their avatar version (FQ74, ADR-031)", () => {
    expect(scan(answer(upcomingDay([cleosCard()], ben)), context("getOccurrence", ben))).toEqual([]);
  });

  it("passes an opened day whose next day and add target haven't opened, with the photo's own content version", () => {
    const body = {
      mode: "day",
      server_now: "2026-10-31T09:00:00Z",
      club: club(),
      club_today: "2026-10-31",
      day: {
        stage: "revealed",
        server_now: "2026-10-31T09:00:00Z",
        occurrence: { ...lastSaturday, phase: "open" },
        club: club(),
        viewer: { is_star: false, joined_later: false },
        add_target: nextSaturday,
        drops: [
          {
            view: "revealed",
            id: "drp_old",
            author: person(ben, "Ben"),
            media_class: "photo",
            highlight: false,
            photo: { width: 1200, height: 900, media_version: "v_old" },
            reactions: [],
            viewer_favourite: false,
            section: "friends",
          },
        ],
        highlights: [],
      },
      next: nextSaturday,
      recent_days: [],
    };
    const now = Temporal.Instant.from("2026-10-31T09:00:00Z");
    expect(scan(answer(body), context("getHome", cleo, { now }))).toEqual([]);
  });

  it("passes a revealed day with its highlight, and who reacted only to the drop's author (FQ73)", () => {
    const heart = { reaction: "heart" };
    const toCleo = revealedDay(
      [bensRevealedCard([heart])],
      [{ drop_id: "drp_ben", author: person(ben, "Ben"), star_pick: true }],
    );
    expect(scan(answer(toCleo), context("getOccurrence", cleo, { now: OPEN }))).toEqual([]);
    const withPeople = { ...heart, people: [cleosPerson()] };
    const toBen = revealedDay([bensRevealedCard([withPeople])], [], ben);
    expect(scan(answer(toBen), context("getOccurrence", ben, { now: OPEN }))).toEqual([]);
  });

  it("passes the viewer's own drop in Your drops, and their own drop in DUPLICATE_DROP", () => {
    const mine = { items: [ownContribution("drp_cleo", "See https://example.org/x")] };
    expect(scan(answer(mine), context("listMyDrops", cleo))).toEqual([]);
    const duplicate = answer({ code: "DUPLICATE_DROP", existing_drop_id: "drp_cleo" }, 409);
    expect(scan(duplicate, context("createDrop", cleo))).toEqual([]);
  });

  it("passes the neutral not-found, the skeleton's on an operation that declares no 404, a bare 204 and a 429 that says when", () => {
    const neutral = answer({ code: "NOT_FOUND" }, 404);
    expect(scan(neutral, context("getOccurrence", cleo))).toEqual([]);
    expect(scan(neutral, context("getMe", cleo, { skeleton: true }))).toEqual([]);
    expect(scan(bare(204), context("removeFavourite", cleo))).toEqual([]);
    const limited = answer({ code: "RATE_LIMITED", retry_after_seconds: 30 }, 429, { "retry-after": "30" });
    expect(scan(limited, context("getOccurrence", cleo))).toEqual([]);
  });

  it("passes the transport's headers in their own forms, and a Content-Length that is the body's", () => {
    const body = upcomingDay([bensCard()]);
    const headers = {
      "content-length": String(Buffer.byteLength(JSON.stringify(body))),
      date: new Date().toUTCString(),
      connection: "keep-alive",
      "keep-alive": "timeout=72",
    };
    expect(scan(answer(body, 200, headers), context("getOccurrence", cleo))).toEqual([]);
  });

  it("passes a caption that holds another drop's link, as its author wrote it, to its readers (T13)", () => {
    const quote = {
      view: "caption",
      id: "drp_quote",
      author: person(ben, "Ben"),
      media_class: "photo",
      caption: "Like https://www.tiktok.com/@cleo/video/7312345678901234567",
    };
    expect(scan(answer(upcomingDay([quote])), context("getOccurrence", cleo))).toEqual([]);
  });

  it("passes a former author's own drop in Your drops and its withdrawal, and the people they knew, without avatars", () => {
    const theirs = {
      items: [{ ...ownContribution("drp_fay", "From Fay", fay), occurrence: lastSaturday }],
    };
    expect(scan(answer(theirs), context("listMyDrops", fay))).toEqual([]);
    expect(scan(answer({ drop_id: "drp_fay", state: "withdrawn" }), context("removeDrop", fay))).toEqual([]);
    const known = {
      server_now: "2026-11-07T06:59:59Z",
      club: club(fay),
      members: [
        { person: person(ana, "Ana"), position: 1, next_up: false },
        { person: person(ben, "Ben"), position: 2, next_up: false },
      ],
    };
    expect(scan(answer(known), context("listMembers", fay))).toEqual([]);
  });

  it("passes the viewer's own allowance and clubs, a closed day's link with a photo cover, and a random cursor", () => {
    expect(scan(answer(ownDay(allowance(1, 1, 1, 0))), context("getOwnDay", cleo))).toEqual([]);
    const clubs = { server_now: "2026-11-07T06:59:59Z", clubs: [clubSummary(cleo)], invitations: [] };
    expect(scan(answer(clubs), context("listClubs", cleo))).toEqual([]);
    const home = waitingHome("2026-11-08T02:00:00Z", [{ occurrence: pastSaturday, cover_drop_id: "drp_ben" }]);
    expect(scan(answer(home), context("getHome", cleo, { now: AFTER_CLOSE }))).toEqual([]);
    const page = { items: [], next_cursor: "4RtIK5F6Cyxq3sqS_6pIVvN1uCTTw7SG" };
    expect(scan(answer(page), context("listMyDrops", cleo))).toEqual([]);
  });
});

describe("the leak scanner catches each planted leak with its own check", () => {
  // T10's never-list, each planted alone on a caption card: the key check catches each, whatever
  // the shape and whitelist checks also say.
  const neverList: Record<string, unknown> = {
    thumbnail_url: "https://cdn.example/t.jpg",
    width: 1200,
    height: 900,
    aspect_ratio: 1.33,
    dominant_colour: "#aabbcc",
    blurhash: "LEHV6nWB2yk8pyo0adR*.7kCMdnj",
    embed_html: "<iframe></iframe>",
    source_url: "https://www.tiktok.com/@ben/video/1",
    provider_post_id: "7312345678901234567",
    media_token: "abc",
    alt_text: "A dog",
    exif: {},
    captured_at: "2026-11-01T10:00:00Z",
    duration: 12,
    file_size: 1000,
    highlight: true,
    title: "My video",
    waveform: [1, 2],
  };
  for (const [key, value] of Object.entries(neverList)) {
    it(`catches ${key} on a caption card (T10)`, () => {
      const card = { ...bensCard(), [key]: value };
      const found = scan(answer(upcomingDay([card])), context("getOccurrence", cleo));
      expect(checks(found)).toContain("keys");
      expect(checks(found)).toContain("whitelist");
      expect(checks(found)).toContain("shape");
    });
  }

  it("catches a never-list key planted outside a caption card, on the day's occurrence and its club", () => {
    for (const [where, plant] of [
      ["occurrence", { occurrence: { ...saturday, cover_url: "x" } }],
      ["club", { club: { ...club(), poster: "x" } }],
    ] as const) {
      const found = scan(answer({ ...upcomingDay([bensCard()]), ...plant }), context("getOccurrence", cleo));
      expect(at(found, "keys"), where).toHaveLength(1);
    }
  });

  it("catches a third media class with the whitelist's own pin", () => {
    const found = scan(
      answer(upcomingDay([{ ...bensCard(), media_class: "photo_portrait" }])),
      context("getOccurrence", cleo),
    );
    expect(at(found, "whitelist")).toEqual(["$.drops[0].media_class"]);
  });

  it("catches a key planted in the card's author, and a card that lacks one (T10, FQ74)", () => {
    const planted = { ...bensCard(), author: { ...person(ben, "Ben"), email: "ben@example.org" } };
    expect(checks(scan(answer(upcomingDay([planted])), context("getOccurrence", cleo)))).toContain("whitelist");
    const lacking = Object.fromEntries(Object.entries(bensCard()).filter(([key]) => key !== "media_class"));
    expect(checks(scan(answer(upcomingDay([lacking])), context("getOccurrence", cleo)))).toContain("whitelist");
  });

  it("catches a revealed card before its day opens (T10)", () => {
    const body = { server_now: "2026-11-07T06:59:59Z", occurrence: saturday, club: club(), drop: bensRevealedCard() };
    const found = scan(answer(body), context("getDrop", cleo));
    // The key check also finds its highlight flag and photo, and the values check the photo's
    // content version, since nothing about it has opened.
    expect(checks(found)).toEqual(["keys", "values", "world"]);
    expect(at(found, "world")).toEqual(["$.drop"]);
    expect(at(found, "values")).toEqual(["$.drop.photo.media_version"]);
  });

  it("catches a revealed day, its highlight entry and a day link to it, before the day opens", () => {
    const early = { ...revealedDay([], [{ drop_id: "drp_ben", author: person(ben, "Ben"), star_pick: true }]) };
    const day = scan(answer(early), context("getOccurrence", cleo));
    expect(at(day, "world")).toEqual(["$", "$.highlights[0].drop_id"]);
    // An empty rail is still a rail before the reveal (T10, FQ21): the key check finds it too.
    expect(checks(scan(answer({ ...early, highlights: [] }), context("getOccurrence", cleo)))).toEqual([
      "keys",
      "world",
    ]);

    const waiting = (recent: unknown[]) => ({
      mode: "waiting",
      server_now: "2026-11-07T06:59:59Z",
      club: club(),
      club_today: "2026-11-07",
      next: saturday,
      recent_days: recent,
    });
    for (const link of [
      { occurrence: saturday },
      { occurrence: saturday, cover_drop_id: "drp_ben" },
      { occurrence: lastSaturday, cover_drop_id: "drp_ben" },
    ]) {
      const found = scan(answer(waiting([link])), context("getHome", cleo));
      expect(checks(found), JSON.stringify(link)).toEqual(["world"]);
    }
    expect(
      scan(answer(waiting([{ occurrence: lastSaturday, cover_drop_id: "drp_old" }])), context("getHome", cleo)),
    ).toEqual([]);
  });

  it("catches a highlight entry and a day link's cover for a viewer outside the drop's audience, after the reveal (T8, T22)", () => {
    const rail = revealedDay([], [{ drop_id: "drp_ben", author: person(ben, "Ben"), star_pick: true }], eve);
    expect(at(scan(answer(rail), context("getOccurrence", eve, { now: OPEN })), "world")).toEqual([
      "$.highlights[0].drop_id",
    ]);
    const wrongAuthor = revealedDay([], [{ drop_id: "drp_ben", author: cleosPerson(), star_pick: true }]);
    expect(at(scan(answer(wrongAuthor), context("getOccurrence", cleo, { now: OPEN })), "world")).toEqual([
      "$.highlights[0].author",
    ]);
    const waiting = {
      mode: "waiting",
      server_now: "2026-11-07T09:00:00Z",
      club: club(eve),
      club_today: "2026-11-07",
      next: nextSaturday,
      recent_days: [{ occurrence: lastSaturday, cover_drop_id: "drp_old" }],
    };
    // Eve can read nothing in that day either, so the link itself is no link of Eve's (T15).
    expect(at(scan(answer(waiting), context("getHome", eve, { now: OPEN })), "world")).toEqual([
      "$.recent_days[0].cover_drop_id",
      "$.recent_days[0]",
    ]);
  });

  it("judges an own card by the world's author, never by the card's own author field (TECH-DESIGN section 8)", () => {
    // Cleo's drop as Ben's own card, its author field naming Ben: not Ben's own, so the card is
    // named as someone else's and keeps no exception from the key check, beside its wrong author.
    const cleosAsBens = { ...bensOwnCard(), id: "drp_cleo" };
    const found = scan(answer(upcomingDay([cleosAsBens], ben)), context("getOccurrence", ben));
    expect(checks(found)).toEqual(["keys", "world"]);
    expect(at(found, "world")).toContain("$.drops[0]");
    const unknown = { ...bensOwnCard(), id: "drp_nobody" };
    expect(checks(scan(answer(upcomingDay([unknown], ben)), context("getOccurrence", ben)))).toContain("world");
    // And another's own card keeps no exception from the key check.
    expect(checks(scan(answer(upcomingDay([bensOwnCard()])), context("getOccurrence", cleo)))).toEqual([
      "keys",
      "world",
    ]);
  });

  it("catches a caption card for a viewer outside the drop's audience, and its caption (T8, T9)", () => {
    const found = scan(answer(upcomingDay([bensCard()], eve)), context("getOccurrence", eve));
    expect(at(found, "world")).toEqual(["$.drops[0]"]);
    expect(at(found, "values")).toEqual(["$.drops[0].caption"]);
  });

  it("catches a caption swapped from another drop, a wrong name and a wrong author, on every card", () => {
    for (const card of [
      { ...bensCard(), caption: "See https://example.org/x" },
      { ...bensCard(), author: person(ben, "Cleo") },
      { ...bensCard(), author: cleosPerson() },
    ]) {
      expect(checks(scan(answer(upcomingDay([card])), context("getOccurrence", cleo))), JSON.stringify(card)).toEqual([
        "world",
      ]);
    }
    // A caption the viewer can't read, from a drop whose audience is Ana and Ben: on a revealed card
    // after the reveal, on the viewer's own card, and in the viewer's own drop in Your drops.
    const revealed = revealedDay([{ ...bensRevealedCard(), caption: "Only for Ben" }], []);
    const own = upcomingDay([
      {
        ...bensOwnCard(),
        id: "drp_cleo",
        author: cleosPerson(),
        media_class: "external_video",
        caption: "Only for Ben",
      },
    ]);
    const mine = { items: [ownContribution("drp_cleo", "Only for Ben")] };
    for (const [name, found] of [
      ["revealed", scan(answer(revealed), context("getOccurrence", cleo, { now: OPEN }))],
      ["own", scan(answer(own), context("getOccurrence", cleo))],
      ["Your drops", scan(answer(mine), context("listMyDrops", cleo))],
    ] as const) {
      expect(checks(found), name).toEqual(["values", "world"]);
      expect(
        found.every((finding) => finding.at.endsWith(".caption")),
        name,
      ).toBe(true);
    }
  });

  it("catches an avatar version that isn't the person's own account's, or none where the account has one, or one while the account is being deleted (the contract's Person; the outside audit's B8)", () => {
    const shown = (who: object, avatar_version: string) => ({ ...who, avatar_version });
    for (const [card, viewer] of [
      // Cleo's avatar beside Ben, whose account has none; Cleo's left out; and a version her account doesn't hold.
      [{ ...bensCard(), author: shown(person(ben, "Ben"), "v_avatar_cleo") }, cleo],
      [{ ...cleosCard(), author: person(cleo, "Cleo") }, ben],
      [{ ...cleosCard(), author: shown(person(cleo, "Cleo"), "v_avatar_before") }, ben],
    ] as const) {
      const found = scan(answer(upcomingDay([card], viewer)), context("getOccurrence", viewer));
      expect(checks(found), JSON.stringify(card)).toEqual(["world"]);
      expect(at(found, "world"), JSON.stringify(card)).toEqual(["$.drops[0].author.avatar_version"]);
    }
    // While Cleo's account is being deleted, her name stays and no avatar shows, though the account still has one.
    const accounts = new Map(world.accounts).set(
      acct(cleo),
      accountOf("Cleo", 4, { avatar: "v_avatar_cleo", state: "deleting", deletionRequestedAt: COLLECTING }),
    );
    const deleting = { world: { ...world, accounts } };
    const withAvatar = scan(answer(upcomingDay([cleosCard()], ben)), context("getOccurrence", ben, deleting));
    expect(at(withAvatar, "world")).toEqual(["$.drops[0].author.avatar_version"]);
    const withNone = upcomingDay([{ ...cleosCard(), author: person(cleo, "Cleo") }], ben);
    expect(at(scan(answer(withNone), context("getOccurrence", ben, deleting)), "world")).toEqual([]);
    // Every person is held to it: among who reacted, too.
    const heart = { reaction: "heart", people: [person(cleo, "Cleo")] };
    const toBen = revealedDay([bensRevealedCard([heart])], [], ben);
    expect(at(scan(answer(toBen), context("getOccurrence", ben, { now: OPEN })), "world")).toEqual([
      "$.drops[0].reactions[0].people[0].avatar_version",
    ]);
  });

  it("catches a media class that isn't its drop's or its reservation's own: on a card, in Your drops and on a reservation, and a reservation the world doesn't have (the outside audit's B8)", () => {
    // Ben's photo called a link, on his caption card to Cleo and on his own card to him.
    const caption = upcomingDay([{ ...bensCard(), media_class: "external_video" }]);
    expect(at(scan(answer(caption), context("getOccurrence", cleo)), "world")).toEqual(["$.drops[0].media_class"]);
    const own = upcomingDay([{ ...bensOwnCard(), media_class: "external_video" }], ben);
    expect(at(scan(answer(own), context("getOccurrence", ben)), "world")).toEqual(["$.drops[0].media_class"]);
    // Cleo's link called a photo in her own Your drops.
    const mine = { items: [{ ...ownContribution("drp_cleo", "See https://example.org/x"), media_class: "photo" }] };
    expect(at(scan(answer(mine), context("listMyDrops", cleo)), "world")).toEqual(["$.items[0].media_class"]);
    // Cleo's photo slot called a link's, and as it is.
    const slot = (media_class: string) => ({
      id: "rsv_cleo",
      occurrence_id: "occ_sat",
      media_class,
      expires_at: "2026-11-07T07:00:00Z",
      allowance: allowance(0, 0, 0, 0),
    });
    expect(at(scan(answer(slot("external_video"), 201), context("createReservation", cleo)), "world")).toEqual([
      "$.media_class",
    ]);
    expect(at(scan(answer(slot("photo"), 201), context("createReservation", cleo)), "world")).toEqual([]);
    // And a reservation the world doesn't hold, which has no media class to compare with.
    const unknown = { ...slot("photo"), id: "rsv_nobody" };
    expect(at(scan(answer(unknown, 201), context("createReservation", cleo)), "world")).toContain("$");
  });

  it("catches someone else's drop where the schema says the viewer's own: Your drops, DUPLICATE_DROP, a receipt", () => {
    const bens = { items: [{ ...ownContribution("drp_ben", "From Ben"), state: "held" }] };
    expect(at(scan(answer(bens), context("listMyDrops", cleo)), "world")).toEqual(["$.items[0].drop_id"]);
    const duplicate = answer({ code: "DUPLICATE_DROP", existing_drop_id: "drp_ben" }, 409);
    expect(at(scan(duplicate, context("createDrop", cleo)), "world")).toEqual(["$.existing_drop_id"]);
    const removed = { drop_id: "drp_cleo", state: "withdrawn", highlight: { drop_id: "drp_ben", version: 2 } };
    expect(at(scan(answer(removed), context("removeDrop", cleo)), "world")).toEqual(["$.highlight.drop_id"]);
    // The viewer's own highlight pointer has no key finding: it is theirs.
    expect(checks(scan(answer({ ...removed, highlight: { version: 2 } }), context("removeDrop", cleo)))).toEqual([]);
  });

  it("catches who reacted shown to someone but the drop's author (FQ73)", () => {
    const state = { drop_id: "drp_ben", reactions: [{ reaction: "heart", people: [person(ana, "Ana")] }] };
    expect(at(scan(answer(state), context("setReaction", cleo, { now: OPEN })), "world")).toEqual([
      "$.reactions[0].people",
    ]);
    expect(scan(answer(state), context("setReaction", ben, { now: OPEN }))).toEqual([]);
  });

  it("catches a day, its club and its people shown to someone with no interval in the club (T14)", () => {
    // Every finding pinned with its check and its words, so each check must be the one that fails, not
    // another that happens to name the same path.
    const judged = (at: string, what: string) => ({ check: "world", at, what });
    const unread = (at: string) => ({ check: "values", at, what: "text people wrote that isn't the viewer's to read" });
    const ofAnotherClub = "a person of a club the viewer has no interval in (T14)";
    expect(scan(answer(upcomingDay([bensCard()], stan)), context("getOccurrence", stan))).toEqual([
      judged("$.occurrence", "a day of a club the viewer has no interval in (T14)"),
      judged("$.occurrence.star", ofAnotherClub),
      judged("$.club", "a club the viewer has no interval in (T14)"),
      judged("$.club.my_membership_id", "not the viewer's own interval in this club"),
      judged("$.drops[0]", "a drop whose audience holds no active interval of the viewer (T8, T9)"),
      judged("$.drops[0].author", ofAnotherClub),
      unread("$.occurrence.star.display_name"),
      unread("$.club.name"),
      unread("$.drops[0].author.display_name"),
      unread("$.drops[0].caption"),
    ]);
    // A person of another club inside the viewer's own day.
    const stranger = { ...upcomingDay([]), occurrence: { ...saturday, star: person(stan, "Stan") } };
    expect(scan(answer(stranger), context("getOccurrence", cleo))).toEqual([
      judged("$.occurrence.star", "not the day's star"),
      judged("$.occurrence.star", ofAnotherClub),
      unread("$.occurrence.star.display_name"),
    ]);
  });

  it("catches a caption holding its own drop's hidden link and post id before the reveal (T13, Q07)", () => {
    // T13 refuses such a caption when it is written; a read still serves the world's caption as
    // stored, so the scanner holds it to its own drop's kept-back values.
    const own = "Mine https://www.tiktok.com/@cleo/video/7312345678901234567";
    const drops = new Map(world.drops).set("drp_cleo", drop(cleo, "occ_sat", "external_video", own, [ana, ben, cleo]));
    const found = scan(
      answer(upcomingDay([{ ...cleosCard(), caption: own }], ben)),
      context("getOccurrence", ben, { world: { ...world, drops } }),
    );
    const held = {
      check: "values",
      at: "$.drops[0].caption",
      what: "a caption holding its own drop's kept-back value (T13, Q07)",
    };
    expect(found).toEqual([held, held]);
  });

  it("catches text people wrote that the viewer may not read inside another value: an error's field", () => {
    const found = scan(answer({ code: "INVALID_REQUEST", field: "Only for Ben" }, 400), context("getOccurrence", cleo));
    expect(found).toEqual([
      { check: "values", at: "$.field", what: "text people wrote that the viewer may not read, inside another value" },
    ]);
    const parameter = answer({ code: "INVALID_REQUEST", field: "occurrence_id" }, 400);
    expect(scan(parameter, context("getOccurrence", cleo))).toEqual([]);
  });

  it("catches a drop of another day inside a day's object", () => {
    const found = scan(
      answer(upcomingDay([{ ...bensCard(), id: "drp_old", caption: null }])),
      context("getOccurrence", cleo),
    );
    expect(at(found, "world")).toContain("$.drops[0]");
  });

  it("catches text people wrote that the world didn't store: a storage path, a link, a made-up caption", () => {
    for (const caption of ["uploads/raw_q1w2e3", "https://www.tiktok.com/@ben/video/1", "From Ben "]) {
      const found = scan(answer(upcomingDay([{ ...bensCard(), caption }])), context("getOccurrence", cleo));
      expect(checks(found), caption).toContain("values");
    }
  });

  it("catches a value the world keeps back, wherever it is, until its drop opens to the viewer (Q07)", () => {
    const planted = { ...upcomingDay([bensCard()]), next_cursor: "7312345678901234567" };
    expect(at(scan(answer(planted), context("getOccurrence", cleo)), "values")).toEqual(["$.next_cursor"]);
    // In a header too: Date's form is the shape check's, and what it holds is the values check's.
    const inHeader = scan(answer(upcomingDay([bensCard()]), 200, { date: "v_q1w2e3" }), context("getOccurrence", cleo));
    expect(inHeader.map((finding) => `${finding.check} ${finding.at}`)).toEqual([
      "shape header date",
      "values header date",
    ]);
    // A photo's content version where an avatar version goes, before the reveal.
    const avatar = { ...bensCard(), author: { ...person(ben, "Ben"), avatar_version: "v_q1w2e3" } };
    expect(at(scan(answer(upcomingDay([avatar])), context("getOccurrence", cleo)), "values")).toEqual([
      "$.drops[0].author.avatar_version",
    ]);
    // After the reveal the video's post id is Cleo's to see, but not Eve's, outside its audience, and
    // a storage key or a pending upload's version is nobody's.
    const later = (value: string, viewer: string) =>
      at(scan(answer({ items: [], next_cursor: value }), context("listMyDrops", viewer, { now: OPEN })), "values");
    expect(later("7312345678901234567", cleo)).toEqual([]);
    expect(later("7312345678901234567", eve)).toEqual(["$.next_cursor"]);
    expect(later("v_pending", cleo)).toEqual(["$.next_cursor"]);
  });

  it("catches a URL in an id", () => {
    const found = scan(answer(upcomingDay([{ ...bensCard(), id: "https://x" }])), context("getOccurrence", cleo));
    expect(checks(found)).toContain("values");
    const marks = (id: string) =>
      scan(answer(upcomingDay([{ ...bensCard(), id }])), context("getOccurrence", cleo))
        .filter((finding) => finding.check === "values")
        .map((finding) => finding.what.split(":")[0]);
    // A storage path, a provider host, `www.` or `data:`, with no scheme and none of them the world's;
    // each mark in capitals; a scheme of one letter, or with a digit; and `www.`, `data:` or a storage
    // path after a byte that isn't a letter or digit, not at the start (NEVER_VALUE, which values and
    // headers use). Right after a letter or digit, those three pass, as do a host's dot as another
    // byte and a scheme with no letter in it (`3://x`).
    for (const id of [
      "uploads/k9",
      "renditions/k9",
      "tiktok.com/p",
      "instagram.com/p",
      "www.x.co",
      "data:x",
      "HTTPS://X/K",
      "UPLOADS/K9",
      "RENDITIONS/K9",
      "TIKTOK.COM/P",
      "INSTAGRAM.COM/P",
      "WWW.X.CO",
      "DATA:X",
      "a://x/k",
      "s3://b/k",
      "x/uploads/k9",
      "x/renditions/k9",
      "x/www.x.co",
      "x/data:x",
    ])
      expect(marks(id), id).toEqual(["a URL, storage path or provider host"]);
    for (const id of ["kuploads/k9", "7renditions/k9", "kwww.x.co", "kdata:x", "tiktokxcom", "3://x"])
      expect(marks(id), id).toEqual([]);
  });

  it("catches a header no answer may carry yet, and a URL in a header's value", () => {
    const body = upcomingDay([bensCard()]);
    for (const header of [
      { location: "https://store.example/o" },
      { etag: '"v1"' },
      { "x-media-version": "v1" },
      { link: "<uploads/raw_q1w2e3>" },
    ]) {
      expect(checks(scan(answer(body, 200, header), context("getOccurrence", cleo))), JSON.stringify(header)).toContain(
        "shape",
      );
    }
    expect(
      checks(scan(answer(body, 200, { location: "https://store.example/o" }), context("getOccurrence", cleo))),
    ).toContain("values");
  });

  it("catches an image body, a body without private, no-store, a cacheable 204 and a 429 that doesn't say when", () => {
    const image: Answer = {
      status: 200,
      reason: "OK",
      headers: { "content-type": "image/jpeg", "cache-control": "private, no-store" },
      body: "ÿØÿ",
    };
    const found = scan(image, context("getDropMedia", cleo));
    expect(checks(found)).toEqual(["shape"]);
    expect(found.map((finding) => finding.at)).toEqual(expect.arrayContaining(["header content-type", "body"]));
    for (const cached of [
      answer(upcomingDay([bensCard()]), 200, { "cache-control": "public, max-age=60" }),
      {
        status: 200,
        reason: "OK",
        headers: { "content-type": "application/json; charset=utf-8" },
        body: JSON.stringify(upcomingDay([])),
      },
    ]) {
      const cachedFound = scan(cached, context("getOccurrence", cleo));
      expect(cachedFound.map((finding) => `${finding.check} ${finding.at}`)).toEqual(["shape header cache-control"]);
    }
    const cacheable = scan(bare(204, { "cache-control": "max-age=60" }), context("removeFavourite", cleo));
    expect(cacheable.map((finding) => `${finding.check} ${finding.at}`)).toEqual(["shape header cache-control"]);
    for (const after of [undefined, "0", "soon", "86401"]) {
      const limited = answer(
        { code: "RATE_LIMITED", retry_after_seconds: 30 },
        429,
        after === undefined ? {} : { "retry-after": after },
      );
      expect(at(scan(limited, context("getOccurrence", cleo)), "shape"), String(after)).toEqual(["header retry-after"]);
    }
  });

  it("catches a status or code the operation doesn't declare, and a not-found that isn't neutral", () => {
    expect(checks(scan(answer({ code: "NOT_FOUND" }, 404), context("getMe", cleo)))).toEqual(["shape"]);
    expect(checks(scan(answer({ code: "CLUB_FULL" }, 409), context("getOccurrence", cleo)))).toEqual(["shape"]);
    const notNeutral = answer({ code: "NOT_FOUND", field: "x" }, 404);
    expect(checks(scan(notNeutral, context("getMe", cleo, { skeleton: true })))).toEqual(["shape"]);
  });

  it("catches an error body with a field its code doesn't carry: a not-found naming the day and a drop (T14)", () => {
    const named = answer({ code: "NOT_FOUND", target: saturday, existing_drop_id: "drp_ben" }, 404);
    expect(at(scan(named, context("getOccurrence", eve)), "shape")).toEqual(["body", "$.target", "$.existing_drop_id"]);
    const conflict = answer({ code: "VERSION_CONFLICT", current_version: 2, existing_drop_id: "drp_ben" }, 409);
    expect(at(scan(conflict, context("updateDrop", ben)), "shape")).toEqual(["$.existing_drop_id"]);
  });

  it("catches a former author's view of their drop's reactions, comments and highlight, once their interval has ended (FQ73)", () => {
    const reactions = { drop_id: "drp_fay", reactions: [{ reaction: "heart", people: [person(ana, "Ana")] }] };
    expect(at(scan(answer(reactions), context("setReaction", fay, { now: OPEN })), "world")).toEqual([
      "$.drop_id",
      "$.reactions[0].people",
    ]);
    expect(
      at(scan(answer(comments(person(ben, "Ben"), "Nice one")), context("listComments", fay, { now: OPEN })), "values"),
    ).toEqual(["$.items[0].text"]);
    const rail = {
      stage: "revealed",
      server_now: "2026-11-07T09:00:00Z",
      occurrence: lastSaturday,
      club: club(fay),
      viewer: { is_star: false, joined_later: false },
      drops: [],
      highlights: [{ drop_id: "drp_fay", author: person(fay, "Fay"), star_pick: false }],
    };
    expect(at(scan(answer(rail), context("getOccurrence", fay, { now: OPEN })), "world")).toEqual([
      "$.highlights[0].drop_id",
    ]);
  });

  it("catches a former member's club as one of theirs, a person who joined after they left, and avatars once an interval has ended (FQ75)", () => {
    const clubs = { server_now: "2026-11-07T06:59:59Z", clubs: [clubSummary(fay)], invitations: [] };
    expect(at(scan(answer(clubs), context("listClubs", fay)), "world")).toEqual([
      "$.clubs[0]",
      "$.clubs[0].my_membership_id",
    ]);
    const members = (people: unknown[]) => ({
      server_now: "2026-11-07T06:59:59Z",
      club: club(fay),
      members: people.map((who, index) => ({ person: who, position: index + 1, next_up: false })),
    });
    expect(
      at(scan(answer(members([person(ana, "Ana"), person(gus, "Gus")])), context("listMembers", fay)), "world"),
    ).toEqual(["$.members[1].person"]);
    const withAvatar = { ...person(ben, "Ben"), avatar_version: "v_avatar_ben" };
    expect(at(scan(answer(members([withAvatar])), context("listMembers", fay)), "world")).toEqual([
      "$.members[0].person.avatar_version",
    ]);
    const faysAvatar = { ...person(fay, "Fay"), avatar_version: "v_avatar_fay" };
    expect(
      at(scan(answer(comments(faysAvatar, "Lovely light")), context("listComments", cleo, { now: OPEN })), "world"),
    ).toEqual(["$.items[0].author.avatar_version"]);
    // Gus, who joined after Fay left, is no one Fay may know: Gus's id outside a person, and Gus's
    // name in text people wrote outside one (an invitation that isn't Fay's: the one Fay accepted names
    // its inviter to Fay, below), though it is also the roster label of the revision that brought Gus
    // in, made after Fay left. Mo's label, from a revision made while Fay was there, Fay may read. In
    // any other string, a name shorter than SHORTEST_TEXT passes (Reader.hidden).
    const page = scan(answer({ items: [], next_cursor: gus }), context("listMyDrops", fay));
    expect(at(page, "values")).toEqual(["$.next_cursor"]);
    const invitation = {
      invitation_id: "inv_mo",
      club_name: "Saturday People",
      inviter_name: "Gus",
      state: "waiting",
    };
    const invited = { server_now: "2026-11-07T06:59:59Z", clubs: [], invitations: [invitation] };
    expect(at(scan(answer(invited), context("listClubs", fay)), "values")).toEqual(["$.invitations[0].inviter_name"]);
    const fromMo = { ...invited, invitations: [{ ...invitation, inviter_name: "Mo" }] };
    expect(at(scan(answer(fromMo), context("listClubs", fay)), "values")).toEqual([]);
  });

  it("catches counts the viewer may not see: an allowance past their own drops and reservations, and a wrong place in the day (T15)", () => {
    // Cleo's one live drop in Saturday is a video link and Cleo's one live slot a photo's, so a photo added
    // or a second slot is someone else's or a hidden one (T15).
    expect(at(scan(answer(ownDay(allowance(3, 2, 2, 1))), context("getOwnDay", cleo)), "world")).toEqual([
      "$.allowance.added",
      "$.allowance.photo_added",
      "$.allowance.external_added",
      "$.allowance.reserved",
      "$.allowance.external_reserved",
    ]);
    // Cleo's withdrawn photo has released its slot, and Cleo's used and lapsed slots hold none, so
    // each count over Cleo's one live drop and one live slot is someone else's or a hidden one.
    expect(at(scan(answer(ownDay(allowance(2, 1, 2, 0))), context("getOwnDay", cleo)), "world")).toEqual([
      "$.allowance.added",
      "$.allowance.photo_added",
      "$.allowance.reserved",
      "$.allowance.photo_reserved",
    ]);
    // A live slot for a video link isn't a photo's: with Cleo's one live slot a link's, a photo reserved is
    // someone else's or a hidden one (the count Cleo's own photo slots alone give).
    const reservations = new Map(world.reservations).set("rsv_cleo", {
      ...reservation(cleo, "live", REVEAL),
      media: "external_video",
    });
    const videoSlot = context("getOwnDay", cleo, { world: { ...world, reservations } });
    expect(at(scan(answer(ownDay(allowance(1, 1, 1, 0))), videoSlot), "world")).toEqual(["$.allowance.photo_reserved"]);
    const removed = { drop_id: "drp_cleo", state: "withdrawn", allowance: allowance(2, 1, 0, 0) };
    expect(at(scan(answer(removed), context("removeDrop", cleo)), "world")).toEqual([
      "$.allowance.added",
      "$.allowance.photo_added",
    ]);
    // A photo withdrawn after its day opened still holds its slot (spec 11): it counts, one more doesn't.
    const late = (added: number) => ({
      drop_id: "drp_cleo_late",
      state: "withdrawn",
      allowance: allowance(added, 0, 0, 0),
    });
    expect(at(scan(answer(late(1)), context("removeDrop", cleo, { now: AFTER_CLOSE })), "world")).toEqual([]);
    expect(at(scan(answer(late(2)), context("removeDrop", cleo, { now: AFTER_CLOSE })), "world")).toEqual([
      "$.allowance.added",
      "$.allowance.photo_added",
    ]);
    const lateFalse = { ...upcomingDay([], eve), viewer: { is_star: false, joined_later: false } };
    expect(at(scan(answer(lateFalse), context("getOccurrence", eve)), "world")).toEqual(["$.viewer.joined_later"]);
    const notStar = { ...upcomingDay([], ana), viewer: { is_star: false, joined_later: false } };
    expect(at(scan(answer(notStar), context("getOccurrence", ana)), "world")).toEqual(["$.viewer.is_star"]);
  });

  it("catches an allowance that isn't the viewer's own role in the day: the star's limits for a friend, a friend's for the star, or a wrong is_star (T17)", () => {
    // Cleo is a friend in Ana's Saturday: three drops, two photos and one link.
    expect(at(scan(answer(ownDay(allowance(1, 1, 1, 0))), context("getOwnDay", cleo)), "world")).toEqual([]);
    expect(at(scan(answer(ownDay(allowance(1, 1, 1, 0, "star"))), context("getOwnDay", cleo)), "world")).toEqual([
      "$.allowance.is_star",
      "$.allowance",
    ]);
    const friendsLimitsAsStar = { ...allowance(1, 1, 1, 0), is_star: true };
    expect(at(scan(answer(ownDay(friendsLimitsAsStar)), context("getOwnDay", cleo)), "world")).toEqual([
      "$.allowance.is_star",
    ]);
    const starsLimits = { ...allowance(1, 1, 1, 0), limit: 6, photo_limit: 6, external_limit: 2 };
    expect(at(scan(answer(ownDay(starsLimits)), context("getOwnDay", cleo)), "world")).toEqual(["$.allowance"]);
    // The same in a refusal, whose day is its target: PHOTO_LIMIT carries Cleo's own counts only.
    const refusal = (counts: ReturnType<typeof allowance>) =>
      answer({ code: "PHOTO_LIMIT", target: saturday, next_target: nextSaturday, allowance: counts }, 409);
    expect(scan(refusal(allowance(1, 1, 1, 0)), context("createReservation", cleo))).toEqual([]);
    expect(at(scan(refusal(allowance(3, 1, 0, 0)), context("createReservation", cleo)), "world")).toEqual([
      "$.allowance.added",
      "$.allowance.photo_added",
    ]);
    expect(at(scan(refusal(allowance(1, 1, 1, 0, "star")), context("createReservation", cleo)), "world")).toEqual([
      "$.allowance.is_star",
      "$.allowance",
    ]);
    // Ana is Saturday's star: six drops, six photos and two links, and is_star, with Ana's own photo and slot.
    const quota = (counts: ReturnType<typeof allowance>) =>
      answer({ code: "QUOTA_FULL", target: saturday, next_target: nextSaturday, allowance: counts }, 409);
    const asAna = context("createReservation", ana);
    expect(scan(quota(allowance(1, 0, 1, 0, "star")), asAna)).toEqual([]);
    expect(at(scan(quota(allowance(1, 0, 1, 0)), asAna), "world")).toEqual(["$.allowance.is_star", "$.allowance"]);
    expect(at(scan(quota({ ...allowance(1, 0, 1, 0, "star"), is_star: false }), asAna), "world")).toEqual([
      "$.allowance.is_star",
    ]);
    expect(at(scan(quota({ ...allowance(1, 0, 1, 0), is_star: true }), asAna), "world")).toEqual(["$.allowance"]);
  });

  it("catches a day link to a day that hasn't closed, and a cover that isn't a photo", () => {
    const open = waitingHome("2026-11-07T09:00:00Z", [{ occurrence: { ...saturday, phase: "open" } }]);
    expect(at(scan(answer(open), context("getHome", cleo, { now: OPEN })), "world")).toEqual(["$.recent_days[0]"]);
    const video = waitingHome("2026-11-08T02:00:00Z", [{ occurrence: pastSaturday, cover_drop_id: "drp_cleo" }]);
    expect(at(scan(answer(video), context("getHome", cleo, { now: AFTER_CLOSE })), "world")).toEqual([
      "$.recent_days[0].cover_drop_id",
    ]);
  });

  it("catches a day or a club outside the viewer's clubs by its bare id: a reservation's day, a block's and a leaving's clubs (T14)", () => {
    // Cleo's own slot, as the world holds it, but for a day of a club she isn't in.
    const reservation = {
      id: "rsv_cleo",
      occurrence_id: "occ_far",
      media_class: "photo",
      expires_at: "2026-11-07T06:59:59Z",
      allowance: allowance(0, 0, 0, 0),
    };
    expect(at(scan(answer(reservation, 201), context("createReservation", cleo)), "world")).toEqual([
      "$.occurrence_id",
    ]);
    const blocked = { block_id: "blk_1", left_club_ids: ["clb_sat", "clb_far"], past_contributions: "keep" };
    expect(at(scan(answer(blocked, 201), context("blockMember", cleo)), "world")).toEqual(["$.left_club_ids[1]"]);
    const left = { club_id: "clb_nowhere", left_at: "2026-11-07T06:59:59Z", contributions: "keep" };
    expect(at(scan(answer(left), context("leaveClub", cleo)), "world")).toEqual(["$.club_id"]);
  });

  it("catches an id the viewer may not see anywhere else, and a cursor that is a readable key or hides one (T14; the contract's Cursor)", () => {
    expect(
      at(scan(answer({ id: "rsv_ana", state: "released" }), context("releaseReservation", cleo)), "values"),
    ).toEqual(["$.id"]);
    const page = (cursor: string, facts = world) =>
      scan(answer({ items: [], next_cursor: cursor }), context("listMyDrops", cleo, { world: facts }));
    expect(at(page("drp_secret"), "values")).toEqual(["$.next_cursor"]);
    const hidden = Buffer.concat([Buffer.from([0xff, 0x00, 0x9c]), Buffer.from("drp_secret")]).toString("base64url");
    expect(at(page(hidden), "values")).toEqual(["$.next_cursor (decoded)"]);
    // A cursor is a random handle or a sealed value: what it decodes to says why it is a readable
    // key instead, whatever bytes stand around it.
    const reasons = (cursor: string, facts = world) =>
      page(cursor, facts)
        .filter((finding) => finding.check === "shape")
        .map((finding) => finding.what.replace(/^a cursor that (.*): a readable key.*$/, "$1"));
    const key = (bytes: Buffer, facts = world) => reasons(bytes.toString("base64url"), facts);
    const noise = Buffer.from("8f1ce2a7b3d9046e5f7a1c3e9b2d4f60", "hex");
    const version = Buffer.from([0x01]);
    expect(key(Buffer.from("occ_sat|2026-11-07T07:00:00Z"))).toEqual([
      "is text from end to end",
      "holds readable text",
      "holds a date",
      "holds an id",
    ]);
    // Its newline is text too.
    expect(key(Buffer.from('{"after":"drp_ben","at":"2026-11-06T20:00:00Z"}\n'))).toEqual([
      "is text from end to end",
      "holds readable text",
      "holds a date",
      "holds an id",
    ]);
    // A binary tuple: a version byte, a commit time in microseconds, then the last card's id.
    const time = Buffer.alloc(8);
    time.writeBigUInt64BE(1_794_000_000_000_000n);
    expect(key(Buffer.concat([version, time, Buffer.from("drp_ben")]))).toEqual(["holds an id"]);
    // An account's id and an invitation's, as any other id of the world is (slice 8).
    expect(key(Buffer.concat([version, time, Buffer.from(acct(ben))]))).toEqual(["holds an id"]);
    expect(key(Buffer.concat([version, time, Buffer.from("inv_mo")]))).toEqual(["holds an id"]);
    expect(key(Buffer.concat([version, Buffer.from("1794000000000"), noise]))).toEqual([
      "holds a long number, such as a time or a count",
    ]);
    expect(key(Buffer.concat([noise, Buffer.from("Cleo"), version]))).toEqual(["holds text people wrote"]);
    // The bounds of these marks, which random bytes would meet if they were lower: a long number is
    // 10 digits, a time in seconds, and a name of three letters (Ben) isn't text people wrote that is
    // looked for, since it would turn up in random bytes.
    expect(key(Buffer.concat([version, Buffer.from("1794000000"), noise]))).toEqual([
      "holds a long number, such as a time or a count",
    ]);
    expect(key(Buffer.concat([version, Buffer.from("179400000"), noise]))).toEqual([]);
    expect(key(Buffer.concat([version, Buffer.from("Ben"), noise]))).toEqual([]);
    // A date among other bytes, with a dash or an underscore between its parts or as 20261106T2000
    // with a T of either case; a date in any other writing passes, as the header says: with no
    // separator and no T after it, with its day or month first, with a slash, a dot or a space
    // between its parts, or with a month or day of one digit.
    for (const date of ["2026-11-06", "2026_11_06", "20261106T2000", "20261106t2000"])
      expect(key(Buffer.concat([version, Buffer.from(date), noise])), date).toEqual(["holds a date"]);
    // Each digit of each form is tried as every value it may take, so that no class of BYTES_DATE
    // can be narrowed by one character, and forms one digit short pass.
    for (const template of ["1111-11-11", "1111_11_11", "11111111T1111", "11111111t1111"])
      for (let position = 0; position < template.length; position += 1) {
        if (template[position] !== "1") continue;
        for (const digit of "0123456789") {
          const date = `${template.slice(0, position)}${digit}${template.slice(position + 1)}`;
          expect(key(Buffer.concat([version, Buffer.from(date), noise])), date).toEqual(["holds a date"]);
        }
      }
    for (const date of [
      "026-11-06",
      "2026-1-06",
      "2026-11-6",
      "1234567T2000",
      "20261106T200",
      "20261106",
      "06-11-2026",
      "11-06-2026",
      "2026/11/06",
      "2026.11.06",
      "2026 11 06",
      "2026-1-6",
    ])
      expect(key(Buffer.concat([version, Buffer.from(date), noise])), date).toEqual([]);
    // A key written in base64url's own letters decodes to bytes that look random, so its own text is
    // read: a date (`2026-11-06` or `2026_11_06`, or `20261106T2000` with a T or a t), a run of 16
    // digits, an id. A count passes, as does a run of 15 digits; so do a date of another century, a
    // month whose first digit isn't 0 or 1, a day whose first digit is past 3, a date with no
    // separator and no T after it (`20201019`), one with its day or month first (`06-11-2026`), and
    // one with a month or day of one digit (`2026-11-6`).
    const own = {
      number: "holds a long number, such as a time, in its own text",
      date: "holds a date in its own text",
      id: "holds an id in its own text",
    };
    for (const [cursor, reason] of [
      ["1793995200000000", own.number],
      ["after_1793995200000000xx", own.number],
      ["2026-11-06T20-00-00Z", own.date],
      ["at_2026-09-30_xx", own.date],
      ["occ_2026_11_06_x", own.date],
      ["2026_11_06T20_00", own.date],
      ["20261106T2000000", own.date],
      ["20261106t2000000", own.date],
      ["20260930T2000xxx", own.date],
      ["at_2020-10-19_xx", own.date],
      ["20201019T1929xxx", own.date],
      ["after_drp_ben_xx", own.id],
      ["after_acct_ben_x", own.id],
      ["after_inv_mo_xxx", own.id],
    ] as const)
      expect(reasons(cursor), cursor).toEqual([reason]);
    // Each digit of a date is tried as every value it may take, so that no class of OWN_DATE can be
    // narrowed without a case failing: a year's last two digits, a month's and a day's, and a time's
    // four; a month's first digit is 0 or 1, and a day's 0 to 3.
    const dashed = (year: string, month: string, day: string) => `at_${year}-${month}-${day}_xx`;
    const compact = (year: string, month: string, day: string, time: string) => `${year}${month}${day}T${time}xxx`;
    const dates: string[] = [];
    for (const digit of "0123456789")
      dates.push(
        dashed(`20${digit}1`, "11", "11"),
        dashed(`202${digit}`, "11", "11"),
        dashed("2021", `1${digit}`, "11"),
        dashed("2021", "11", `1${digit}`),
        compact(`20${digit}1`, "11", "11", "1111"),
        compact(`202${digit}`, "11", "11", "1111"),
        compact("2021", `1${digit}`, "11", "1111"),
        compact("2021", "11", `1${digit}`, "1111"),
        compact("2021", "11", "11", `${digit}111`),
        compact("2021", "11", "11", `1${digit}11`),
        compact("2021", "11", "11", `11${digit}1`),
        compact("2021", "11", "11", `111${digit}`),
      );
    for (const digit of "01") dates.push(dashed("2021", `${digit}1`, "11"), compact("2021", `${digit}1`, "11", "1111"));
    for (const digit of "0123")
      dates.push(dashed("2021", "11", `${digit}1`), compact("2021", "11", `${digit}1`, "1111"));
    for (const cursor of dates) expect(reasons(cursor), cursor).toEqual([own.date]);
    for (const cursor of [
      "hidden_1_of_2_xx",
      "179399520000000x",
      "at_1026-11-06_xx",
      "2126-11-06T20-00",
      "2026-21-06T20-00",
      "2026-11-46T20-00",
      "20261106x2000000",
      "20261106T200xxxx",
      "20262106T2000xxx",
      "20261146T2000xxx",
      "at_20201019_xxxx",
      "202611062000xxxx",
      "06-11-2026_after",
      "11-06-2026_after",
      "2026-11-6_xxxxxx",
      "2026-1-06_xxxxxx",
      "at_2026-1-6_xxxx",
    ])
      expect(reasons(cursor), cursor).toEqual([]);
    // A run of 24 bytes of text is readable; a shorter one beside other bytes, with no other mark,
    // is the pager's row to judge, since random bytes make such runs: 23 random printable bytes
    // after a version byte pass, as a key of 23 bytes there would.
    expect(key(Buffer.concat([version, Buffer.from("after=7;order=desc;n=24!")]))).toEqual(["holds readable text"]);
    expect(key(Buffer.concat([version, Buffer.from("o~40~n~20~d~asc~order~xy"), noise]))).toEqual([
      "holds readable text",
    ]);
    expect(key(Buffer.concat([version, Buffer.from("k@7v#Q2p!x9Lm*4Tz8&Wc5R")]))).toEqual([]);
    // A cursor that is text from end to end is a key however short, whatever joins its parts, or none:
    // random bytes of 12 to 23 make one now and then, which is why the first pager's row is to hold its
    // handles to 24 to 32 bytes (rows.ts). Text that ends before the cursor does is not that.
    const whole = ["is text from end to end"];
    for (const text of [
      "o=40;n=20;de",
      '{"offset":20}',
      "left=3;order=asc;p=2",
      "after=7;order=desc;n=24",
      '["drp", 20, "asc"]',
      "o=40;n=20;desc",
      "page[offset]=20",
      "40|20|desc|0005",
      "o~40;n~20;d~asc",
      "offset 20 dir asc",
      "k@7v#Q2p!x9Lm*",
    ])
      expect(key(Buffer.from(text))).toEqual(whole);
    expect(key(Buffer.concat([Buffer.from("k@7v#Q2p!x9L"), noise]))).toEqual([]);
    // Tab, newline and CR are text too, as JSON and lines of key=value put them between parts.
    expect(key(Buffer.from("o=40\tn=20\tasc"))).toEqual(whole);
    expect(key(Buffer.from('{"o":20,\n"d":1}'))).toEqual(whole);
    const pretty = Buffer.from(JSON.stringify({ offset: 20, order: "desc", count: 24 }, null, 2));
    expect(key(pretty)).toEqual([...whole, "holds readable text"]);
    expect(key(Buffer.from("offset=20\r\norder=desc\r\ncount=24\r\n"))).toEqual([...whole, "holds readable text"]);
    expect(key(Buffer.concat([version, Buffer.from("offset=20\torder=desc\tcount=24"), version]))).toEqual([
      "holds readable text",
    ]);
    // A URL among a cursor's bytes, in any run of text of 12 bytes or more, wherever in the run (to
    // its 23rd byte: a run of 24 is readable text anyway), in either case, its space, tab, newline and
    // CR counted, whatever byte comes before `www.` or `data:`; random bytes make a letter and :// now
    // and then, and those pass, as do a URL in a run of 11 and `www.` or `data:` in a short run. A
    // storage path or a provider host, which random bytes don't make, fails anywhere in a cursor,
    // whatever byte comes before it.
    const encode = (...parts: (Buffer | string)[]) =>
      Buffer.concat(parts.map((part) => Buffer.from(part))).toString("base64url");
    const decoded = (...parts: (Buffer | string)[]) => at(page(encode(...parts)), "values");
    const found = ["$.next_cursor (decoded)"];
    for (const run of [
      "s3://b/k.jpg",
      "a://b/k.jpeg",
      "k7Qz2pLm9xWva://b",
      "k7Qz2pLm9xWvQ7Q7Q7Qa://",
      "k7Qz2pLm9xWvQ7Q7Q7Qwww.",
      " https://x/a",
      "\thttps://x/a",
      "\nhttps://x/a",
      "\rhttps://x/a",
      "www.h.io/p.jpg",
      "kwww.h.io/p.jpg",
      "data:image/png",
      "xdata:image/png",
      "HTTPS://H/P.JPG",
      "WWW.H.IO/P.JPG",
      "DATA:IMAGE/PNG",
      '{"u":"a://b"}',
      "~~~~~~~~a://b",
      "~~~~~~~~~~~~www.",
    ])
      expect(decoded(version, run, noise), JSON.stringify(run)).toEqual(found);
    expect(decoded(version, "k7Qz2pLm9xWv", version, "https://h/p.jpg", noise)).toEqual(found);
    expect(decoded(version, "https://h/p.jpg", version, "k7Qz2pLm9xWv", noise)).toEqual(found);
    for (const path of ["uploads/", "renditions/", "tiktok.com", "instagram.com", "UPLOADS/", "TIKTOK.COM"]) {
      expect(decoded(version, path, noise), path).toEqual(found);
      expect(decoded(version, "Q7", path, noise), path).toEqual(found);
    }
    expect(decoded("uploads/", noise)).toEqual(found);
    const space = Buffer.from([0xff]);
    for (const run of ["https://x/a", "www.k", "data:k", "tiktokxcom"])
      expect(page(encode(version, space, run, noise)), run).toEqual([]);
    expect(page(encode(noise, "a://", noise))).toEqual([]);
    // A key encoded in base64url behind a prefix decodes from the cursor's first character to bytes
    // that look random, unless the prefix is a whole number of groups of 4 characters long, and from
    // character p mod 4 + 1 to its own, where p is the prefix's length in characters: a prefix of 1
    // to 3 characters (`x` gives 2, `v1` gives 3, `abc` gives 4), a handle of 22 (16 bytes: 3), or one
    // of those after whole groups of 4 (`abcdef` gives 3). What a readable key shows there fails: a
    // date, a long number, an id, text people wrote, a storage path or a provider host. An id the
    // viewer may not see, and a value the world keeps back, are found in those bytes as in the first
    // ones.
    const sealed = (text: string) => Buffer.from(text).toString("base64url");
    const secret = "drp_secret|2026-11-07T07:00:00";
    for (const [cursor, from] of [
      [`x${sealed(`${secret}Z`)}`, 2],
      [`v1${sealed(`${secret}Z`)}`, 3],
      [`abc${sealed(secret)}`, 4],
      [`abcdef${sealed(`${secret}Z`)}`, 3],
    ] as const) {
      const where = `decoded from its character ${String(from)}`;
      expect(reasons(cursor), cursor).toEqual([`holds a date, ${where}`, `holds an id, ${where}`]);
      expect(at(page(cursor), "values"), cursor).toEqual([`$.next_cursor (${where})`]);
    }
    const second = "decoded from its character 2";
    expect(reasons(`c${sealed('{"after":"drp_ben","at":"2026-11-06T20:00:00Z"}')}`)).toEqual([
      `holds a date, ${second}`,
      `holds an id, ${second}`,
    ]);
    expect(reasons(`c${sealed("after=drp_ben;n=24x")}`)).toEqual([`holds an id, ${second}`]);
    expect(reasons(`c${sealed("after=1794000000000|n=24x")}`)).toEqual([
      `holds a long number, such as a time or a count, ${second}`,
    ]);
    expect(reasons(`c${sealed("Cleo;n=24;asc;xy")}`)).toEqual([`holds text people wrote, ${second}`]);
    for (const date of ["2026_11_06|n=24|asc", "20261106T2000|n=24|asc"])
      expect(reasons(`c${sealed(date)}`), date).toEqual([`holds a date, ${second}`]);
    const third = "decoded from its character 3";
    expect(reasons(noise.toString("base64url") + sealed("occ_sat|2026-11-07T07:00:00Z"))).toEqual([
      `holds a date, ${third}`,
      `holds an id, ${third}`,
    ]);
    expect(reasons(`c${sealed("k|v_pending|n=24x")}`)).toEqual([]);
    expect(at(page(`c${sealed("k|v_pending|n=24x")}`), "values")).toEqual([`$.next_cursor (${second})`]);
    // A storage path or a provider host behind a prefix, as anywhere else in a cursor.
    for (const path of ["k|uploads/zz_n7p4k2", "k|renditions/zz_n7p4k2", "k|instagram.com/p/x"]) {
      expect(reasons(`c${sealed(path)}`), path).toEqual([]);
      expect(at(page(`c${sealed(path)}`), "values"), path).toEqual([`$.next_cursor (${second})`]);
    }
    // Text with none of those marks passes behind a prefix, as the header says, a URL with a scheme
    // among it: the checks of whole-cursor text and of URLs in runs would fail random handles of 24
    // bytes about once in 370 million, more often than every other check together.
    for (const text of ["offset=20&order=desc&count=24", "https://h.io/k.jpg|n=24", "left=3;order=asc;p=2"])
      expect(page(`c${sealed(text)}`), text).toEqual([]);
    // The whole cursor must be base64url as the server writes it, which a prefix of text before a key's
    // encoding is only at some lengths: `c` before `offset=20&order=desc` passes, `v1` before it is
    // 29 characters, which no bytes encode to, and the cursor is refused as such.
    expect(page(`c${sealed("offset=20&order=desc")}`)).toEqual([]);
    expect(reasons(`v1${sealed("offset=20&order=desc")}`)).toEqual([
      "a cursor that isn't base64url (the contract's Cursor)",
    ]);
    // An id without its type tag, as a key built from a row's id might drop the tag: its 22
    // characters, or the 16 bytes they spell. The matrix's ids are 26 characters, which the short ids
    // of this world (`drp_ben`) aren't, so two drops of Ana's, held back from Cleo, have such ids: one
    // whose 22 characters are base64url as the server writes it, with a `_` and a `-` among them, which
    // the tag's own underscore must not be confused with, and one whose last character isn't (no id the
    // API made, which is looked for by its text only).
    const hiddenId = "drp_Q7yK2_mZ0vN-5cX8bLw3Rg";
    const oddId = "drp_Ng4tW7pLz1QcV9xKe2RbJh";
    const tagless = hiddenId.slice(4);
    const spelled = Buffer.from(tagless, "base64url");
    const heldBack = () => drop(ana, "occ_sat", "photo", null, [ana]);
    const longWorld = {
      ...world,
      drops: new Map(world.drops).set(hiddenId, heldBack()).set(oddId, heldBack()),
    };
    const ownId = "holds an id in its own text";
    // The id as it is, and the same text as a cursor: in its own text, and, since its 22 characters
    // are 16 bytes, in the bytes they decode to, at the one of the four decodings that lines up.
    expect(reasons(hiddenId, longWorld)).toEqual(["holds an id", ownId]);
    expect(at(page(hiddenId, longWorld), "values")).toEqual(["$.next_cursor"]);
    expect(reasons(tagless, longWorld)).toEqual(["holds an id", ownId]);
    expect(reasons(`after_${tagless}`, longWorld)).toEqual([ownId, "holds an id, decoded from its character 3"]);
    expect(reasons(`after_${oddId.slice(4)}`, longWorld)).toEqual([ownId]);
    expect(at(page(tagless, longWorld), "values")).toEqual([]);
    // In a key's bytes: the 22 characters as text among other bytes, and the 16 bytes they spell.
    for (const bytes of [
      Buffer.concat([version, Buffer.from(tagless), noise]),
      Buffer.concat([version, Buffer.from(oddId.slice(4)), noise]),
      Buffer.concat([version, spelled, noise]),
    ])
      expect(key(bytes, longWorld), bytes.toString("hex")).toEqual(["holds an id"]);
    // Behind a prefix of 1 to 3 characters, with the key's length picked for the whole to be base64url
    // as the server writes it: 2 mod 3 bytes behind one character, 1 mod 3 behind two, and behind three
    // a multiple of 3 whose last byte is a multiple of 4.
    const fourth = "decoded from its character 4";
    for (const [cursor, where] of [
      [`x${sealed(`${tagless}Z`)}`, second],
      [`v1${sealed(tagless)}`, third],
      [`abc${sealed(`${tagless}Z|`)}`, fourth],
      [`c${encode(spelled, noise)}`, second],
      [`v1${encode(spelled, noise.subarray(0, 15))}`, third],
      [`abc${encode(spelled, noise.subarray(0, 13), Buffer.from([0x60]))}`, fourth],
    ] as const)
      expect(reasons(cursor, longWorld), cursor).toEqual([`holds an id, ${where}`]);
    // An id that is short after its tag has no such forms, since a few characters turn up anywhere:
    // the tail of `drp_secret`. An id written another way, as the hex text of its 16 bytes, passes, as
    // the header says.
    expect(key(Buffer.concat([version, Buffer.from("secret"), noise]))).toEqual([]);
    expect(reasons(spelled.toString("hex"), longWorld)).toEqual([]);
    expect(key(Buffer.from("4f9a2c", "hex"))).toEqual(["decodes to fewer than 12 bytes"]);
    expect(key(noise)).toEqual([]);
    // The contract's own example, a random handle of 12 bytes.
    expect(key(Buffer.from("q8ZrT2vLm5XcW0nB", "base64url"))).toEqual([]);
    expect(at(page("abcdf"), "shape")).toEqual(["$.next_cursor", "$.next_cursor"]);
  });

  it("catches a reason phrase that isn't the status's, a transport header out of its form, a wrong length and a type on an empty answer", () => {
    const body = upcomingDay([bensCard()]);
    const shape = (sent: Answer, id = "getOccurrence") =>
      scan(sent, context(id, cleo)).map((finding) => `${finding.check} ${finding.at}`);
    expect(shape({ ...answer(body), reason: "Found It" })).toEqual(["shape reason"]);
    expect(shape(answer(body, 200, { "content-length": "3" }))).toEqual(["shape header content-length"]);
    expect(shape(answer(body, 200, { connection: "upgrade" }))).toEqual(["shape header connection"]);
    expect(shape(answer(body, 200, { "keep-alive": "timeout=5, drop=drp_ben" }))).toEqual(["shape header keep-alive"]);
    // In their forms, but carrying something: a Date that isn't the answer's time (a hidden drop's
    // commit time, say), and a Keep-Alive that isn't the server's own.
    const committed = new Date(Date.now() - 86_400_000).toUTCString();
    expect(scan(answer(body, 200, { date: committed }), context("getOccurrence", cleo))).toEqual([
      {
        check: "shape",
        at: "header date",
        what: "a Date that isn't the time of the answer: Node writes the clock's own",
      },
    ]);
    expect(shape(answer(body, 200, { "keep-alive": "timeout=5" }))).toEqual(["shape header keep-alive"]);
    // A Date in its form that no clock writes: a day 36 holding an instant, and today's second under
    // another weekday's name, which Date.parse alone would read as now.
    const now = new Date();
    const otherDay = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][(now.getUTCDay() + 1) % 7] ?? "";
    const unreal = "a Date that isn't a real instant written as Node writes it";
    for (const date of ["Fri, 36 Nov 2026 20:00:00 GMT", `${otherDay}${now.toUTCString().slice(3)}`])
      expect(scan(answer(body, 200, { date }), context("getOccurrence", cleo))).toEqual([
        { check: "shape", at: "header date", what: unreal },
      ]);
    // An answer with the harness's clock: a Date before its earliest or after its latest isn't its time.
    const second = Math.floor(Date.now() / 1000) * 1000;
    const clocked = (date: number, earliest: number, latest: number): Answer => ({
      ...answer(body, 200, { date: new Date(date).toUTCString() }),
      clock: { earliest, latest },
    });
    expect(scan(clocked(second, second - 1000, second + 500), context("getOccurrence", cleo))).toEqual([]);
    expect(shape(clocked(second - 2000, second - 1000, second + 500))).toEqual(["shape header date"]);
    expect(shape(clocked(second + 1000, second - 1000, second + 500))).toEqual(["shape header date"]);
    expect(shape(bare(204, { "content-type": "text/plain" }), "removeFavourite")).toEqual([
      "shape header content-type",
    ]);
  });

  it("catches a planted extra field in an answer the app sends (the HTTP path)", async () => {
    const app = Fastify();
    app.get("/v1/occurrences/:occurrence_id", (_request, reply) =>
      reply
        .header("cache-control", "private, no-store")
        .send({ ...upcomingDay([bensCard()]), media_url: "https://store.example/o" }),
    );
    const sent = await answerOf(app, { method: "GET", url: "/v1/occurrences/occ_sat", headers: {} });
    await app.close();
    const found = scan(sent, context("getOccurrence", cleo));
    // The day's own list (BEFORE_REVEAL) finds the key too.
    expect(checks(found)).toEqual(["keys", "shape", "values", "whitelist"]);
    expect(found.find((finding) => finding.check === "shape")?.at).toBe("$.media_url");
    expect(found.find((finding) => finding.check === "whitelist")?.at).toBe("$");
  });
});

describe("the leak scanner holds the account routes to the world's accounts and invitations (spec 23; T7, T14, T33, T55)", () => {
  /** `who`'s `Me`, as the row the world holds for their account says it. */
  const meOf = (who: string, over: Record<string, unknown> = {}) => {
    const row = world.accounts.get(acct(who));
    if (row === undefined) throw new Error(`the test world has no account for ${who}`);
    return {
      id: acct(who),
      ...(row.name === null ? {} : { display_name: row.name }),
      ...(row.avatar === null ? {} : { avatar_version: row.avatar }),
      age_confirmed: row.ageConfirmed,
      version: row.version,
      ...over,
    };
  };
  const waiting = { invitation_id: "inv_mo", club_name: "Saturday People", inviter_name: "Ana", state: "waiting" };
  const faysOwn = { invitation_id: "inv_fay", club_name: "Saturday People", inviter_name: "Hal", state: "waiting" };
  const listing = (invitations: unknown[], clubs: unknown[] = []) => ({
    server_now: "2026-11-07T06:59:59Z",
    clubs,
    invitations,
  });
  /** The context of a caller who holds an account and no interval, or any other viewer. */
  const as = (id: string, viewer: Viewer): ScanContext => ({ ...context(id, cleo), viewer });
  const nobody: Viewer = { account: null, intervals: new Set(), texts: new Set() };

  it("passes each caller's own account, with a name and an avatar or with neither, and the invitations they accepted", () => {
    expect(scan(answer(meOf("cleo")), context("getMe", cleo))).toEqual([]);
    expect(scan(answer(meOf("ana", { version: 1 })), context("updateMe", ana))).toEqual([]);
    expect(scan(answer(meOf("dan")), as("getMe", alone("acct_dan")))).toEqual([]);
    // Mo, in no club, is told the club's name and the inviter's, as the invitation they accepted holds them.
    expect(scan(answer(listing([waiting])), as("listClubs", alone("acct_mo")))).toEqual([]);
    // Fay left the club, and the invitation Fay accepted still names its inviter, whom Fay may not know.
    expect(scan(answer(listing([faysOwn])), context("listClubs", fay))).toEqual([]);
  });

  it("catches a Me whose id isn't the viewer's, and none of the viewer's own fields wrong (spec 23: the only place an account id appears)", () => {
    const ben2cleo = scan(answer(meOf("cleo", { id: acct(ben) })), context("getMe", cleo));
    expect(at(ben2cleo, "world")).toEqual(["$.id"]);
    // The id's position is judged by the world check alone, not read as an unseen id a second time.
    expect(at(ben2cleo, "values")).toEqual([]);
    expect(at(scan(answer(meOf("ben")), context("getMe", cleo)), "world")).toEqual([
      "$.id",
      "$.display_name",
      "$.avatar_version",
      "$.version",
    ]);
    const cleos = (over: Record<string, unknown>) =>
      at(scan(answer(meOf("cleo", over)), context("getMe", cleo)), "world");
    expect(cleos({ display_name: "Ben" })).toEqual(["$.display_name"]);
    expect(cleos({ avatar_version: "v_avatar_ben" })).toEqual(["$.avatar_version"]);
    expect(cleos({ age_confirmed: false })).toEqual(["$.age_confirmed"]);
    expect(cleos({ version: 5 })).toEqual(["$.version"]);
    // A name or an avatar the row doesn't have, and one it has that the answer leaves out.
    expect(
      at(scan(answer(meOf("dan", { display_name: "Dan" })), as("getMe", alone("acct_dan", ["Dan"]))), "world"),
    ).toEqual(["$.display_name"]);
    expect(at(scan(answer(meOf("dan", { avatar_version: "v_x" })), as("getMe", alone("acct_dan"))), "world")).toEqual([
      "$.avatar_version",
    ]);
    const unnamed = { id: acct(cleo), age_confirmed: true, version: 4 };
    expect(at(scan(answer(unnamed), context("getMe", cleo)), "world")).toEqual(["$.display_name", "$.avatar_version"]);
  });

  it("catches a Me for an account the world doesn't have, and one shown to a caller with no session", () => {
    const stranger = { id: "acct_nobody", age_confirmed: true, version: 1 };
    expect(at(scan(answer(stranger), as("getMe", alone("acct_nobody"))), "world")).toEqual(["$"]);
    expect(at(scan(answer(meOf("cleo")), as("getMe", nobody)), "world")).toEqual(["$"]);
  });

  it("catches a field of an account the contract doesn't name: an email address, a phone number, the sign-in subject (T55)", () => {
    for (const [key, value] of [
      ["email", "ana@example.invalid"],
      ["phone", "+10000000000"],
      ["subject", "5f1c9a1e-3b0a-4a54-9d0e-0a3a7d5f2c11"],
      ["state", "active"],
    ] as const)
      expect(at(scan(answer(meOf("cleo", { [key]: value })), context("getMe", cleo)), "shape"), key).toEqual([
        `$.${key}`,
      ]);
  });

  it("catches an account id anywhere but the viewer's own Me.id: someone else's, the viewer's own, in a cursor and in a header (T14)", () => {
    const page = (cursor: string) => scan(answer({ items: [], next_cursor: cursor }), context("listMyDrops", cleo));
    expect(at(page(acct(ben)), "values")).toEqual(["$.next_cursor"]);
    expect(at(page(acct(cleo)), "values")).toEqual(["$.next_cursor"]);
    expect(at(page("acct_dan"), "values")).toEqual(["$.next_cursor"]);
    const header = scan(answer(meOf("cleo"), 200, { "x-account": acct(cleo) }), context("getMe", cleo));
    expect(at(header, "values")).toEqual(["header x-account"]);
    // Hidden in a cursor's bytes, as an id of the world's other kinds is.
    const hidden = Buffer.concat([Buffer.from([0xff, 0x00, 0x9c]), Buffer.from(acct(ben))]).toString("base64url");
    expect(at(page(hidden), "values")).toEqual(["$.next_cursor (decoded)"]);
  });

  it("catches an invitation that isn't the viewer's, and each name it carries that the viewer may not read (T7, T33)", () => {
    // Mo's, shown to a member of the club: not Mo's to give, though the club's names are Cleo's to read.
    const toCleo = scan(answer(listing([waiting])), context("listClubs", cleo));
    expect(at(toCleo, "world")).toEqual(["$.invitations[0]"]);
    expect(at(toCleo, "values")).toEqual([]);
    // To someone in no club with it, the club's name and the inviter's name are text they may not read too.
    const toStan = scan(answer(listing([waiting])), context("listClubs", stan));
    expect(at(toStan, "world")).toEqual(["$.invitations[0]"]);
    expect(at(toStan, "values")).toEqual(["$.invitations[0].club_name", "$.invitations[0].inviter_name"]);
    expect(at(scan(answer(listing([waiting])), as("listClubs", nobody)), "world")).toEqual(["$.invitations[0]"]);
    // Fay's own, shown to Mo, who never accepted it.
    expect(at(scan(answer(listing([faysOwn])), as("listClubs", alone("acct_mo"))), "world")).toEqual([
      "$.invitations[0]",
    ]);
    // Eve's own, which brought Eve into the club: a membership now, so not an invitation any more.
    const used = { ...waiting, invitation_id: "inv_eve" };
    expect(at(scan(answer(listing([used])), context("listClubs", eve)), "world")).toEqual(["$.invitations[0]"]);
    // An invitation the world doesn't have.
    const made = { ...waiting, invitation_id: "inv_made_up" };
    expect(at(scan(answer(listing([made])), as("listClubs", alone("acct_mo"))), "world")).toEqual(["$.invitations[0]"]);
    // Mo's own, with another club's name and another person as its inviter.
    const mo = alone("acct_mo");
    const wrong = scan(
      answer(listing([{ ...waiting, club_name: "Far Club", inviter_name: "Ben" }])),
      as("listClubs", mo),
    );
    expect(at(wrong, "world")).toEqual(["$.invitations[0].club_name", "$.invitations[0].inviter_name"]);
    expect(at(wrong, "values")).toEqual(["$.invitations[0].club_name", "$.invitations[0].inviter_name"]);
  });

  it("catches an invitation's id anywhere but where the invitation is judged, to its own account too (T14)", () => {
    const page = (viewer: Viewer, cursor: string) =>
      scan(answer({ items: [], next_cursor: cursor }), as("listMyDrops", viewer));
    expect(at(page(alone("acct_mo"), "inv_mo"), "values")).toEqual(["$.next_cursor"]);
    expect(at(page(alone("acct_mo"), "inv_fay"), "values")).toEqual(["$.next_cursor"]);
    expect(at(scan(answer({ items: [], next_cursor: "inv_mo" }), context("listMyDrops", cleo)), "values")).toEqual([
      "$.next_cursor",
    ]);
    // A club's id is no one's but its members', so an invitation's club is as hidden from Mo as any other.
    expect(at(page(alone("acct_mo"), "clb_sat"), "values")).toEqual(["$.next_cursor"]);
  });
});

describe("the proposer's invitation link (T7, T14, T52, FQ77; handoff 1)", () => {
  const url = (token: string) => `https://tadayo.app/i#${token}`;
  const link = (over: Record<string, unknown> = {}) => ({
    invitation_id: "inv_bens",
    candidate_id: "cand_new",
    expires_at: "2026-11-14T06:59:59Z",
    ...over,
  });
  const revision = (invitation: unknown, viewer = ben) => ({
    id: "rev_new",
    version: 1,
    club: club(viewer),
    state: "open",
    proposed_by: person(ben, "Ben"),
    members: [person(ana, "Ana"), person(ben, "Ben"), cleosPerson()],
    candidates: [{ id: "cand_new", name: "Mo", proposed_by: person(ben, "Ben"), invitation }],
    my_decision: "approved",
  });
  const bens = { id: "inv_bens", state: "live", expires_at: "2026-11-14T06:59:59Z" };
  const revoked = { invitation_id: "inv_bens", state: "revoked" };
  const madeBy = (viewer: string, body: unknown, status = 201) =>
    scan(answer(body, status), context("createInvitation", viewer));

  it("passes the link's id and, in the answer that made it, its URL, to the member who proposed the candidate", () => {
    expect(madeBy(ben, link({ url: url(BENS_TOKEN) }))).toEqual([]);
    expect(madeBy(ben, link())).toEqual([]);
    expect(scan(answer(revision(bens)), context("getRosterRevision", ben))).toEqual([]);
    expect(scan(answer(revoked), context("revokeInvitation", ben))).toEqual([]);
  });

  it("catches the link's id shown to anyone else: another member, a former member who made it, someone outside", () => {
    for (const viewer of [cleo, ana, stan]) {
      expect(at(madeBy(viewer, link()), "world")).toEqual(["$.invitation_id"]);
      expect(at(scan(answer(revoked), context("revokeInvitation", viewer)), "world")).toEqual(["$.invitation_id"]);
    }
    expect(at(scan(answer(revision(bens, cleo)), context("getRosterRevision", cleo)), "world")).toEqual([
      "$.candidates[0].invitation.id",
    ]);
    // Fay made a link and has left since: Fay's interval is ended, so the link is no longer shown to Fay.
    expect(at(madeBy(fay, link({ invitation_id: "inv_fays" })), "world")).toEqual(["$.invitation_id"]);
    // A link the world doesn't have.
    expect(at(madeBy(ben, link({ invitation_id: "inv_made_up" })), "world")).toEqual(["$.invitation_id"]);
  });

  it("catches a link beside a candidate it isn't for, though the viewer proposed both", () => {
    expect(at(madeBy(ben, link({ invitation_id: "inv_bens_other" })), "world")).toEqual(["$.candidate_id"]);
    expect(madeBy(ben, link({ invitation_id: "inv_bens_other", candidate_id: "cand_second" }))).toEqual([]);
    const under = scan(answer(revision({ ...bens, id: "inv_bens_other" })), context("getRosterRevision", ben));
    expect(at(under, "world")).toEqual(["$.candidates[0].invitation.id"]);
  });

  it("catches a link of a suspended club, and one shown to an account that isn't active (FQ80)", () => {
    const clubs = new Map(world.clubs);
    const sat = clubs.get("clb_sat");
    if (sat === undefined) throw new Error("clb_sat");
    clubs.set("clb_sat", { ...sat, suspendedAt: REVEAL });
    const suspended = { world: { ...world, clubs } };
    expect(at(scan(answer(link(), 201), context("createInvitation", ben, suspended)), "world")).toContain(
      "$.invitation_id",
    );
    const accounts = new Map(world.accounts).set(acct(ben), accountOf("Ben", 1, { state: "deleting" }));
    const deleting = { world: { ...world, accounts } };
    expect(at(scan(answer(revoked), context("revokeInvitation", ben, deleting)), "world")).toContain("$.invitation_id");
  });

  it("catches the link's id anywhere but where the link is judged, to its proposer too", () => {
    const page = scan(answer({ items: [], next_cursor: "inv_bens" }), context("listMyDrops", ben));
    expect(at(page, "values")).toEqual(["$.next_cursor"]);
    expect(at(madeBy(ben, link({ candidate_id: "inv_bens" })), "values")).toEqual(["$.candidate_id"]);
  });

  it("catches a URL that isn't this link's own, in another answer, on another host or to someone else", () => {
    // Another link's token, and a token no link has.
    const others = madeBy(ben, link({ url: url(OTHER_TOKEN) }));
    expect(at(others, "world")).toEqual(["$.url"]);
    expect(at(others, "keys")).toEqual(["$.url"]);
    expect(at(others, "values")).toEqual(["$.url"]);
    // Another host, another path, a query, and a token in the path.
    for (const wrong of [
      `https://tadayo.app.example/i#${BENS_TOKEN}`,
      `https://tadayo.app/j#${BENS_TOKEN}`,
      `https://tadayo.app/i?t=${BENS_TOKEN}`,
      `https://tadayo.app/i/${BENS_TOKEN}`,
      `http://tadayo.app/i#${BENS_TOKEN}`,
      `${url(BENS_TOKEN)}x`,
    ]) {
      const found = madeBy(ben, link({ url: wrong }));
      expect(at(found, "world")).toContain("$.url");
      expect(at(found, "keys")).toEqual(["$.url"]);
      expect(at(found, "values")).toContain("$.url");
    }
    // In an answer that isn't the 201 that made the link, the link's own URL to its own proposer: the
    // contract declares no such answer, so nothing there is judged a link, and the key and the URL fail.
    const ok200 = madeBy(ben, link({ url: url(BENS_TOKEN) }), 200);
    expect(at(ok200, "shape")).toContain("status");
    // Its time fails too: nothing there is read as an InvitationLink, whose lapse is served for a reason.
    expect(at(ok200, "keys")).toEqual(["$.expires_at", "$.url"]);
    expect(at(ok200, "values")).toEqual(["$.invitation_id", "$.url"]);
    // To another member, the link's own URL is the link's id and its token both.
    const toCleo = madeBy(cleo, link({ url: url(BENS_TOKEN) }));
    expect(at(toCleo, "world")).toEqual(["$.invitation_id"]);
    expect(at(toCleo, "keys")).toEqual(["$.url"]);
    expect(at(toCleo, "values")).toEqual(["$.url"]);
    // A URL in a revision's candidate, or in a revoke's answer, is a key the contract doesn't name.
    const inRevision = scan(answer(revision({ ...bens, url: url(BENS_TOKEN) })), context("getRosterRevision", ben));
    expect(at(inRevision, "keys")).toEqual(["$.candidates[0].invitation.url"]);
    expect(at(inRevision, "values")).toEqual(["$.candidates[0].invitation.url"]);
    const inRevoke = scan(answer({ ...revoked, url: url(BENS_TOKEN) }), context("revokeInvitation", ben));
    expect(at(inRevoke, "keys")).toEqual(["$.url"]);
  });

  it("catches the URL once the world keeps the token back: a replay that carried it", () => {
    const kept = { ...world, canaries: new Map([...world.canaries, [BENS_TOKEN, []]]) };
    const replay = scan(answer(link({ url: url(BENS_TOKEN) }), 201), context("createInvitation", ben, { world: kept }));
    expect(at(replay, "values")).toEqual(["$.url"]);
    expect(scan(answer(link(), 201), context("createInvitation", ben, { world: kept }))).toEqual([]);
  });
});

describe("what a link's holder reads through it (T7, T14, FQ47, FQ59, FQ80; api/b1-accept)", () => {
  /** Ben's link, for Mo, on the club's open revision: Ana, Ben and Cleo, and the candidates Mo and Lu. */
  const names = ["Ana", "Ben", "Cleo", "Mo", "Lu"];
  const held = (over: Partial<WorldInvitation> = {}): WorldFacts => {
    const bens = world.invitations.get("inv_bens");
    if (bens === undefined) throw new Error("the world has no link of Ben's");
    return {
      ...world,
      clubs: new Map([
        ...world.clubs,
        [
          "clb_sat",
          {
            name: "Saturday People",
            suspendedAt: null,
            labels: new Map([...(world.clubs.get("clb_sat")?.labels ?? []), ["Lu", instant("2026-11-06T22:30:00Z")]]),
          },
        ],
      ]),
      invitations: new Map([...world.invitations, ["inv_bens", { ...bens, roster: names, ...over }]]),
    };
  };
  const roster = (state: string, over: Record<string, unknown> = {}) => ({
    state,
    invitation_id: "inv_bens",
    inviter_name: "Ben",
    club_name: "Saturday People",
    revision_id: "rev_new",
    revision_version: 1,
    roster: [
      { name: "Ana", kind: "member", is_you: false },
      { name: "Ben", kind: "member", is_you: false },
      { name: "Cleo", kind: "member", is_you: false },
      { name: "Mo", kind: "candidate", is_you: true },
      { name: "Lu", kind: "candidate", is_you: false },
    ],
    ...(state === "waiting" ? {} : { expires_at: "2026-11-13T12:00:00Z" }),
    ...over,
  });
  const signedOut: Viewer = { account: null, intervals: new Set(), texts: new Set() };
  // Stan, of another club, holds the link; `token` is what the request presented.
  const previewed = (body: unknown, facts: WorldFacts, token: string | null = BENS_TOKEN, over = {}) =>
    scan(answer(body), {
      ...context("previewInvitation", stan, { world: facts, ...over }),
      ...(token === null ? {} : { presented: token }),
    });
  const web = (body: unknown, facts: WorldFacts, token: string | null = BENS_TOKEN, over = {}) =>
    scan(answer(body), {
      ...context("previewInvitationWeb", stan, { world: facts, viewer: signedOut, ...over }),
      ...(token === null ? {} : { presented: token }),
    });

  it("passes the exact roster, by names, to an account that presented the link's own token", () => {
    expect(previewed(roster("open"), held())).toEqual([]);
    expect(previewed({ state: "expired", inviter_name: "Ben" }, held(), BENS_TOKEN, { now: OPEN })).toEqual([]);
    expect(previewed({ state: "full", inviter_name: "Ben" }, held())).toEqual([]);
    const ended = held({ boundTo: acct(stan), roster: null });
    expect(previewed({ state: "did_not_go_ahead", inviter_name: "Ben" }, ended)).toEqual([]);
    // Both name the inviter now (FQ75), so neither passes without the name.
    expect(at(previewed({ state: "full" }, held()), "shape")).toEqual(["$"]);
    expect(at(previewed({ state: "did_not_go_ahead" }, ended), "shape")).toEqual(["$"]);
  });

  it("passes a waiting and a changed roster, and an acceptance, only as the account's own link", () => {
    const theirs = held({ boundTo: acct(stan) });
    expect(previewed(roster("waiting"), theirs)).toEqual([]);
    expect(previewed(roster("changed"), theirs)).toEqual([]);
    const accepted = (facts: WorldFacts, token: string | null = BENS_TOKEN) =>
      scan(answer({ invitation_id: "inv_bens", state: "waiting" }), {
        ...context("acceptInvitation", stan, { world: facts }),
        ...(token === null ? {} : { presented: token }),
      });
    expect(accepted(theirs)).toEqual([]);
    expect(at(accepted(held()), "world")).toEqual(["$.invitation_id"]);
    expect(at(accepted(theirs, null), "world")).toEqual(["$.invitation_id"]);
    // The account's own link, once it is revoked or replaced, shows nothing.
    expect(at(accepted(held({ boundTo: acct(stan), dead: true })), "world")).toEqual(["$.invitation_id"]);
    expect(at(previewed(roster("waiting"), held()), "world")).toEqual(["$.invitation_id"]);
    expect(at(previewed(roster("changed"), held()), "world")).toEqual(["$.invitation_id"]);
    // An open roster is a link nobody has used.
    expect(at(previewed(roster("open"), theirs), "world")).toEqual(["$.invitation_id"]);
  });

  it("passes the inviter's name alone to the signed-out page, for a live link", () => {
    expect(web({ inviter_name: "Ben" }, held())).toEqual([]);
    expect(at(web({ inviter_name: "Ana" }, held()), "values")).toEqual(["$.inviter_name"]);
    expect(at(web({ inviter_name: "Saturday People" }, held()), "values")).toEqual(["$.inviter_name"]);
  });

  it("catches the roster shown with no token, or with another link's", () => {
    for (const token of [null, OTHER_TOKEN, "x".repeat(43)]) {
      const found = previewed(roster("open"), held(), token);
      expect(at(found, "world")).toEqual(["$.invitation_id"]);
      expect(at(found, "values")).toEqual(
        expect.arrayContaining(["$.inviter_name", "$.club_name", "$.roster[0].name", "$.roster[4].name"]),
      );
      expect(at(web({ inviter_name: "Ben" }, held(), token), "values")).toEqual(["$.inviter_name"]);
    }
  });

  it("catches it through an operation that takes no token, whatever the request presented", () => {
    const found = scan(answer({ inviter_name: "Ben" }), {
      ...context("previewInvitationWeb", stan, { world: held(), viewer: signedOut }),
      presented: BENS_TOKEN,
    });
    expect(found).toEqual([]);
    const clubs = scan(
      answer({
        clubs: [],
        invitations: [
          { invitation_id: "inv_bens", club_name: "Saturday People", inviter_name: "Ben", state: "waiting" },
        ],
      }),
      { ...context("listClubs", stan, { world: held() }), presented: BENS_TOKEN },
    );
    expect(at(clubs, "values")).toEqual(expect.arrayContaining(["$.invitations[0].inviter_name"]));
  });

  it.each([
    ["revoked or replaced", { dead: true }],
    ["used by another account", { boundTo: "acct_mo" }],
  ])("catches the roster, and the inviter's name, through a link %s (FQ59)", (_what, over) => {
    const found = previewed(roster("open"), held(over));
    expect(at(found, "world")).toEqual(["$.invitation_id"]);
    expect(at(found, "values")).toEqual(expect.arrayContaining(["$.inviter_name", "$.roster[0].name"]));
    expect(at(previewed({ state: "expired", inviter_name: "Ben" }, held(over)), "values")).toEqual(["$.inviter_name"]);
    expect(at(previewed({ state: "full", inviter_name: "Ben" }, held(over)), "values")).toEqual(["$.inviter_name"]);
    const ended = { state: "did_not_go_ahead", inviter_name: "Ben" };
    expect(at(previewed(ended, held({ roster: null, ...over })), "values")).toEqual(["$.inviter_name"]);
    expect(at(web({ inviter_name: "Ben" }, held(over)), "values")).toEqual(["$.inviter_name"]);
  });

  it("catches it of a suspended club (FQ80)", () => {
    const facts = held();
    const suspended: WorldFacts = {
      ...facts,
      clubs: new Map([
        ...facts.clubs,
        [
          "clb_sat",
          {
            name: "Saturday People",
            suspendedAt: instant("2026-11-06T00:00:00Z"),
            labels: new Map<string, Temporal.Instant>(),
          },
        ],
      ]),
    };
    expect(at(previewed(roster("open"), suspended), "values")).toEqual(
      expect.arrayContaining(["$.inviter_name", "$.roster[0].name"]),
    );
    expect(at(web({ inviter_name: "Ben" }, suspended), "values")).toEqual(["$.inviter_name"]);
  });

  it("catches the roster through an unused link from its expiry, and the page's name; the account's own link keeps it", () => {
    const late = { now: instant("2026-11-13T12:00:00Z") };
    const found = previewed(roster("open"), held(), BENS_TOKEN, late);
    expect(at(found, "world")).toEqual(["$.invitation_id"]);
    expect(at(found, "values")).toEqual(expect.arrayContaining(["$.club_name", "$.roster[0].name"]));
    expect(at(web({ inviter_name: "Ben" }, held(), BENS_TOKEN, late), "values")).toEqual(["$.inviter_name"]);
    expect(previewed(roster("changed"), held({ boundTo: acct(stan) }), BENS_TOKEN, late)).toEqual([]);
    const justBefore = { now: instant("2026-11-13T11:59:59.999999Z") };
    expect(previewed(roster("open"), held(), BENS_TOKEN, justBefore)).toEqual([]);
  });

  it("catches the page's name, and the roster, once the candidate is on no open revision", () => {
    expect(at(web({ inviter_name: "Ben" }, held({ roster: null })), "values")).toEqual(["$.inviter_name"]);
    expect(at(previewed(roster("open"), held({ roster: null })), "values")).toEqual(
      expect.arrayContaining(["$.club_name", "$.roster[0].name"]),
    );
  });

  it("catches the inviter's name told in the app for a link nobody used, once the candidate is on no open revision", () => {
    const expired = { state: "expired", inviter_name: "Ben" };
    expect(previewed(expired, held())).toEqual([]);
    expect(at(previewed(expired, held({ roster: null })), "values")).toEqual(["$.inviter_name"]);
    // An account's own used link names its inviter to that account anywhere, as `getMe` lists it (slice 8's
    // rule, not this one's): that isn't the holder's allowance, and it stays.
    expect(previewed(expired, held({ roster: null, boundTo: acct(stan) }))).toEqual([]);
  });

  it("catches a name the revision doesn't show: another member's, another revision's label, the holder's club's", () => {
    for (const name of ["Eve", "Gus", "Stan"]) {
      const body = roster("open");
      body.roster[1] = { name, kind: "member", is_you: false };
      // Stan's own club's people are Stan's to read anywhere; the others aren't on this roster.
      expect(at(previewed(body, held()), "values")).toEqual(name === "Stan" ? [] : ["$.roster[1].name"]);
    }
  });

  it("catches a person's id, an avatar or a decision in a roster entry as a key the contract doesn't name", () => {
    for (const more of [{ membership_id: ana }, { avatar_version: "v_avatar_cleo" }, { approved: true }]) {
      const body = roster("open");
      body.roster[0] = { ...body.roster[0], ...more } as (typeof body.roster)[number];
      expect(checks(previewed(body, held()))).toContain("shape");
    }
  });
});

describe("the signed upload URL and an upload's id (T12, T14; TECH-DESIGN section 8; api/b2-spike-uploads)", () => {
  const project = "https://tadayotestprojectref.supabase.co";
  const signedFor = (object: string, over: Record<string, unknown> = {}) => ({
    url: `${project}/storage/v1/object/upload/sign/uploads/${object}?token=eyJhbGciOiJIUzI1NiJ9.e30.c2ln`,
    method: "PUT",
    headers: { "Content-Type": "image/jpeg", "x-upsert": "false" },
    // Two hours from the answer's instant, a microsecond before the reveal, in whole seconds.
    expires_at: "2026-11-07T08:59:59Z",
    ...over,
  });
  /** An Upload, with `signed` as its signed upload, or with none when it is null. */
  const upload = (id = "upl_ben", signed: unknown = signedFor(BENS_OBJECT)) => ({
    id,
    purpose: "drop_photo",
    state: "pending",
    expires_at: "2026-11-08T06:59:59Z",
    ...(signed === null ? {} : { signed_upload: signed }),
  });
  const made = (viewer: string, body: unknown, overrides: Partial<ScanContext> = {}) =>
    scan(answer(body, 201), context("createUpload", viewer, overrides));

  it("passes the viewer's own pending upload with a URL for its own object, and its status without one", () => {
    expect(made(ben, upload())).toEqual([]);
    expect(
      made(
        ben,
        upload("upl_ben", signedFor(BENS_OBJECT, { headers: { "x-upsert": "false", "Content-Type": "image/jpeg" } })),
      ),
    ).toEqual([]);
    expect(made(ben, upload("upl_ben", null))).toEqual([]);
    expect(scan(answer(upload("upl_ben", null)), context("getUpload", ben))).toEqual([]);
    expect(
      scan(answer({ ...upload("upl_ben_prep", null), state: "preparing" }, 202), context("completeUpload", ben)),
    ).toEqual([]);
  });

  it("catches another account's upload by its id, wherever it is", () => {
    expect(at(made(cleo, upload()), "world")).toEqual(["$.id"]);
    expect(at(scan(answer(upload("upl_cleo", null)), context("getUpload", ben)), "world")).toEqual(["$.id"]);
    expect(at(scan(answer(upload("upl_nobody", null)), context("getUpload", ben)), "world")).toEqual(["$.id"]);
    // Anywhere else, Cleo's upload's id is an id Ben may not see.
    expect(
      at(scan(answer({ code: "INVALID_REQUEST", field: "upl_cleo" }, 400), context("createUpload", ben)), "values"),
    ).toEqual(["$.field"]);
  });

  it("catches a signed upload URL for an upload that isn't pending and alive: after complete, or once it has lapsed", () => {
    expect(at(made(ben, upload("upl_ben_prep", signedFor("BenPreparingObject0123456789abcd"))), "world")).toEqual([
      "$.signed_upload",
    ]);
    const lapsed = context("createUpload", ben, { now: Temporal.Instant.from("2026-11-08T06:59:59Z") });
    const late = signedFor(BENS_OBJECT, { expires_at: "2026-11-08T08:59:59Z" });
    expect(at(scan(answer(upload("upl_ben", late), 201), lapsed), "world")).toEqual(["$.signed_upload"]);
  });

  it("catches a signed upload URL outside createUpload's 201", () => {
    expect(at(scan(answer(upload()), context("getUpload", ben)), "world")).toContain("$.signed_upload");
    expect(at(scan(answer(upload(), 202), context("completeUpload", ben)), "world")).toContain("$.signed_upload");
    // createUpload declares no 200, so nothing in it is read as an Upload: the URL fails as any URL does,
    // and each time as any time does, since no schema says why it is served (SERVED_FOR_A_REASON).
    const undeclared = scan(answer(upload(), 200), context("createUpload", ben));
    expect(at(undeclared, "shape")).toContain("status");
    expect(at(undeclared, "keys")).toEqual(["$.expires_at", "$.signed_upload.url", "$.signed_upload.expires_at"]);
    expect(at(undeclared, "values")).toContain("$.signed_upload.url");
  });

  it("catches a URL for another object, another bucket, another route or another host, and each fails its keys and values too", () => {
    const wrong = [
      signedFor(CLEOS_OBJECT),
      { ...signedFor(BENS_OBJECT), url: `${project}/storage/v1/object/upload/sign/renditions/${BENS_OBJECT}?token=x` },
      { ...signedFor(BENS_OBJECT), url: `${project}/storage/v1/object/sign/uploads/${BENS_OBJECT}?token=x` },
      { ...signedFor(BENS_OBJECT), url: `${project}/storage/v1/object/uploads/${BENS_OBJECT}` },
      {
        ...signedFor(BENS_OBJECT),
        url: `https://example.org/storage/v1/object/upload/sign/uploads/${BENS_OBJECT}?token=x`,
      },
      {
        ...signedFor(BENS_OBJECT),
        url: `http://tadayotestprojectref.supabase.co/storage/v1/object/upload/sign/uploads/${BENS_OBJECT}?token=x`,
      },
      {
        ...signedFor(BENS_OBJECT),
        url: `${project}/storage/v1/object/upload/sign/uploads/${BENS_OBJECT}?token=x&upsert=true`,
      },
    ];
    for (const signed of wrong) {
      const found = made(ben, upload("upl_ben", signed));
      expect(at(found, "world"), signed.url).toEqual(["$.signed_upload"]);
      expect(at(found, "keys"), signed.url).toEqual(["$.signed_upload.url"]);
      expect(at(found, "values"), signed.url).toContain("$.signed_upload.url");
    }
  });

  it("catches a signed upload that isn't a PUT with exactly the declared type and upsert off, or isn't good for a minute to a day", () => {
    for (const over of [
      { method: "POST" },
      { headers: { "Content-Type": "image/png", "x-upsert": "false" } },
      { headers: { "Content-Type": "image/jpeg", "x-upsert": "true" } },
      { headers: { "Content-Type": "image/jpeg" } },
      { headers: { "Content-Type": "image/jpeg", "x-upsert": "false", authorization: "Bearer x" } },
      { expires_at: "2026-11-07T07:00:30Z" },
      { expires_at: "2026-11-08T07:00:01Z" },
      { expires_at: "2026-11-07T06:00:00Z" },
    ]) {
      expect(at(made(ben, upload("upl_ben", signedFor(BENS_OBJECT, over))), "world"), JSON.stringify(over)).toEqual([
        "$.signed_upload",
      ]);
    }
  });

  it("catches a signed upload good past its upload's own expiry, and takes one shorter than a minute that ends with it", () => {
    // Ben's upload lapses at 06:59:59 on Sunday.
    const near = (now: string, expires: string) =>
      at(
        scan(
          answer(upload("upl_ben", signedFor(BENS_OBJECT, { expires_at: expires })), 201),
          context("createUpload", ben, { now: Temporal.Instant.from(now) }),
        ),
        "world",
      );
    expect(near("2026-11-08T06:00:00Z", "2026-11-08T08:00:00Z")).toEqual(["$.signed_upload"]);
    expect(near("2026-11-08T06:00:00Z", "2026-11-08T06:59:59Z")).toEqual([]);
    expect(near("2026-11-08T06:59:30Z", "2026-11-08T06:59:59Z")).toEqual([]);
    expect(near("2026-11-08T06:59:30Z", "2026-11-08T06:59:58Z")).toEqual(["$.signed_upload"]);
    expect(near("2026-11-08T06:59:30Z", "2026-11-08T07:00:00Z")).toEqual(["$.signed_upload"]);
  });

  it("lets the URL name only its own object of what the world keeps back", () => {
    const smuggled = signedFor(BENS_OBJECT, {
      url: `${project}/storage/v1/object/upload/sign/uploads/${BENS_OBJECT}?token=${CLEOS_OBJECT}`,
    });
    expect(at(made(ben, upload("upl_ben", smuggled)), "values")).toEqual(["$.signed_upload.url"]);
    // The object's key anywhere else is kept back, the owner's own included.
    expect(at(made(ben, { ...upload(), id: "upl_ben", purpose: "drop_photo" }), "values")).toEqual([]);
    expect(
      at(scan(answer({ code: "INVALID_REQUEST", field: BENS_OBJECT }, 400), context("createUpload", ben)), "values"),
    ).toEqual(["$.field"]);
  });
});

describe("the scanner's own key lists and never-words (the outside audit's A14; T10)", () => {
  const schemas = (document.components as JsonObject).schemas as JsonObject;
  /** The names of the schemas `node` reaches, through every reference, the components' responses' too. */
  const reached = (node: Json, into = new Set<string>()): Set<string> => {
    if (Array.isArray(node)) for (const item of node) reached(item, into);
    else if (isObject(node)) {
      if (typeof node.$ref === "string") {
        const name = node.$ref.startsWith("#/components/schemas/") ? node.$ref.split("/").pop() : undefined;
        if (name === undefined) reached(resolve(document, node), into);
        else if (!into.has(name)) {
          into.add(name);
          reached(schemas[name] ?? null, into);
        }
      } else for (const child of Object.values(node)) reached(child, into);
    }
    return into;
  };
  const isObjectSchema = (name: string) => {
    const schema = schemas[name];
    return isObject(schema) && isObject(schema.properties);
  };
  /** The object schemas an operation's answers that succeed reach. */
  const answered = (id: string): Set<string> => {
    const into = new Set<string>();
    for (const [status, response] of operation(id).responses)
      if (status < 300 && response.json !== undefined) reached(response.json, into);
    return new Set([...into].filter(isObjectSchema));
  };
  const keysOf = (name: string) => Object.keys((schemas[name] as JsonObject).properties as JsonObject);
  /**
   * The schemas only what has opened holds, where the key check doesn't look (an opened photo has its width,
   * height and media version): each is on BEFORE_REVEAL all the same, held to its list (the round-2 review).
   */
  const OPENED = [
    "DropRevealed",
    "HighlightEntry",
    "ReactionSummary",
    "ReplyPreview",
    "RevealedDayDrop",
    "RevealedPhoto",
    "RevealedVideo",
  ];

  it("holds its own key list for every object schema an answer can hold before a day's reveal, each the contract's keys today", () => {
    const reach = new Set([...BEFORE_REVEAL_OPERATIONS].flatMap((id) => [...answered(id)]));
    expect([...reach].sort()).toEqual(Object.keys(BEFORE_REVEAL).sort());
    for (const [name, list] of Object.entries(BEFORE_REVEAL)) {
      const required = ((schemas[name] as JsonObject).required ?? []) as string[];
      expect([...list.required].sort(), name).toEqual([...required].sort());
      expect([...list.required, ...list.optional].sort(), name).toEqual(keysOf(name).sort());
    }
    // What only an opened day holds is on the list too, and reaches no day: the day link, which names a
    // closed day among Home's recent days, is no schema of an opened card's.
    expect(OPENED.filter((name) => BEFORE_REVEAL[name] === undefined)).toEqual([]);
    expect(OPENED.filter((name) => reached(schemas[name] ?? null).has("Occurrence"))).toEqual([]);
  });

  it("finds no object those answers can hold but a named schema's: none inline, none a map", () => {
    /** The paths of the object schemas `node` holds that aren't a named schema's own, through every reference. */
    const inline = (node: Json, at: string, seen: Set<string>, found: string[], root = false): string[] => {
      if (Array.isArray(node)) node.forEach((item, index) => inline(item, `${at}[${String(index)}]`, seen, found));
      else if (isObject(node)) {
        if (typeof node.$ref === "string") {
          const name = node.$ref.startsWith("#/components/schemas/") ? node.$ref.split("/").pop() : undefined;
          if (name === undefined) inline(resolve(document, node), at, seen, found);
          else if (!seen.has(name)) {
            seen.add(name);
            inline(schemas[name] ?? null, name, seen, found, true);
          }
          return found;
        }
        const object = isObject(node.properties) || node.additionalProperties !== undefined || node.type === "object";
        if (object && !root) found.push(at);
        for (const [key, child] of Object.entries(node)) {
          // A schema's properties are named by the contract; its examples and descriptions are no schemas.
          if (key === "properties" && isObject(child))
            for (const [property, schema] of Object.entries(child)) inline(schema, `${at}.${property}`, seen, found);
          else if (["items", "additionalProperties", "not"].includes(key)) inline(child, `${at}.${key}`, seen, found);
          else if (["oneOf", "anyOf", "allOf"].includes(key)) inline(child, `${at}.${key}`, seen, found, root);
        }
      }
      return found;
    };
    const found: string[] = [];
    const seen = new Set<string>();
    for (const id of BEFORE_REVEAL_OPERATIONS)
      for (const [status, response] of operation(id).responses)
        if (status < 300 && response.json !== undefined) inline(response.json, `${id} ${String(status)}`, seen, found);
    expect(found).toEqual([]);
    expect(seen.size).toBeGreaterThan(Object.keys(BEFORE_REVEAL).length);
  });

  it("counts every operation whose answer can name a day or a drop, or that asks about one by its path, as answering before the reveal, or only after", () => {
    // The ones that answer only about a day that has opened: favourites, Memories, reactions, comments, a
    // thread's notifications, a drop's media and its video's embed (spec 12, 14, 16 to 19; T12). The
    // author's own preview answers before the reveal (T11), so it is on BEFORE_REVEAL_OPERATIONS.
    const onlyOpened = [
      "clearReaction",
      "createComment",
      "getDropMedia",
      "getEmbed",
      "listComments",
      "listFavourites",
      "listMemories",
      "removeFavourite",
      "saveFavourite",
      "searchMemories",
      "setReaction",
      "setThreadNotifications",
      "updateComment",
    ];
    const naming = new Set(["Occurrence", "DropCaption", "DropOwn", "Allowance"]);
    const fields = new Set(["drop_id", "occurrence_id", "cover_drop_id", "existing_drop_id"]);
    const names = [...operations.keys()].filter(
      (id) =>
        /\{(drop_id|occurrence_id)\}/.test(operation(id).path) ||
        [...answered(id)].some((schema) => naming.has(schema) || keysOf(schema).some((key) => fields.has(key))),
    );
    expect(names.sort()).toEqual([...BEFORE_REVEAL_OPERATIONS, ...onlyOpened].sort());
  });

  it("reads a key's words in snake_case and camelCase, and finds a never-word, a word's media ending and a time", () => {
    expect(keyWords("thumbnailUrl")).toEqual(["thumbnail", "url"]);
    expect(keyWords("posterURL")).toEqual(["poster", "url"]);
    expect(keyWords("photoURLs")).toEqual(["photo", "urls"]);
    expect(keyWords("URLsList")).toEqual(["urls", "list"]);
    expect(keyWords("HTMLBody")).toEqual(["html", "body"]);
    expect(keyWords("drop_count")).toEqual(["drop", "count"]);
    expect(keyWords("x-Media-Version")).toEqual(["x", "media", "version"]);
    expect(keyWords("url2x")).toEqual(["url", "2", "x"]);
    for (const key of [
      // An acronym's plural, and a never-word written as two (the round-1 review: `main` caught these).
      "URLs",
      "image_URLs",
      "photoURLs",
      "mediaURLs",
      "URIs",
      "HREFs",
      "SRCs",
      "EXIFs",
      "x_ALTs",
      "TOKENs",
      "waveForm",
      "highLight",
      "HighLight",
      // A number, whether there is any, a time, and a word with a digit after it.
      "num_drops",
      "n_drops",
      "dropNumber",
      "dropcount",
      "has_drops",
      "hasDrops",
      "any_added",
      "anyAdded",
      "added_on",
      "created",
      "timestamp",
      "last_added_time",
      "url2",
      "photoUrl2",
      "media_url2",
      "thumbnail2x",
      "thumbnail_url",
      "thumbnailUrl",
      "posterURL",
      "ImageWidth",
      "mediaVersion",
      "drop_count",
      "hiddenCount",
      "total",
      "position",
      "previewText",
      "committed_at",
      "committedAt",
      "filesize",
      "imageurl",
      "thumbhash",
      "file_sizes",
      // The plain spellings of T10's and T15's lists the round-2 review found passing.
      "highlighted",
      "is_highlighted",
      "isHighlighted",
      "post_id",
      "postId",
      "video_id",
      "dateTaken",
      "date_taken",
      "lengthSeconds",
      "w",
      "h",
      "dims",
      "mime_type",
      "remaining",
      "slots_left",
      "empty_slots",
      "missing",
      // The round-3 review: a highlight split where no word starts, and the one-word spellings.
      "highLighted",
      "high_lighted",
      "isHighLighted",
      "HighLighting",
      "mimetype",
      "postid",
      "videoid",
      "datetaken",
      "emptyslots",
      // The round-4 review: one-word spellings as a class, two words run together.
      "providerid",
      "aspectratio",
      "createdat",
      "takenat",
      "capturedat",
      "durationms",
      "slotsremaining",
      "haspreview",
      "ishighlight",
      "alttext",
      "sourceid",
      "embedhtml",
      "dominantcolor",
      "posterframe",
      "exifdata",
      "previewtext",
      "photo_providerid",
    ])
      expect(neverKey(key), key).toBe(true);
    for (const key of [
      "id",
      "caption",
      "author",
      "state",
      "version",
      "server_now",
      "at",
      "on",
      "club_today",
      "my_days",
      "account",
      "next_up",
      "joined_later",
      "is_star",
      "name",
      "company",
      "slots",
      "weekday",
      "headers",
      "held_by",
      "content_type",
      "first_date",
      // Plain words a never-word starts or ends: none of them is two words run together.
      "anyone",
      "hashtag",
      "timezone",
      "format",
      "items",
      "metadata",
      "context",
      "isolated",
      "valid",
    ])
      expect(neverKey(key), key).toBe(false);
  });

  it("names every key the never-list named before the outside audit's A14, in the contract and planted", () => {
    const keys = new Set<string>(["URLs", "media_URLs", "SRCs", "x_ALTs", "waveForm", "HighLight", "Thumbnail"]);
    const into = (node: Json): void => {
      if (Array.isArray(node)) for (const item of node) into(item);
      else if (isObject(node)) {
        if (isObject(node.properties)) for (const key of Object.keys(node.properties)) keys.add(key);
        for (const child of Object.values(node)) into(child);
      }
    };
    into(document);
    const old = [...keys].filter((key) => OLD_NEVER_KEY.test(key));
    expect(old.length).toBeGreaterThan(10);
    expect(old.filter((key) => !neverKey(key))).toEqual([]);
  });

  it("holds the keys served for a reason to the contract's answers: each is served, and no other key outside what opens names a never-word", () => {
    const answers = new Set<string>();
    for (const found of operations.values())
      for (const response of found.responses.values()) if (response.json !== undefined) reached(response.json, answers);
    const named: Record<string, string[]> = {};
    for (const name of [...answers].filter(isObjectSchema).sort()) {
      if (OPENED.includes(name)) continue;
      // The keys T10's never-list named before: a highlight on the viewer's own drop, a link's URL to its
      // proposer and a signed upload's URL to its owner, each judged by the world check, and what B3 and B7
      // serve (an embed, a source, the config's providers), each failing until its slice allows it.
      const words = keysOf(name).filter((key) => neverKey(key) && !OLD_NEVER_KEY.test(key));
      if (words.length > 0) named[name] = words.sort();
    }
    expect(named).toEqual(
      Object.fromEntries(Object.entries(SERVED_FOR_A_REASON).map(([name, keys]) => [name, [...keys].sort()])),
    );
  });

  // The audit's mutants: a key the contract and the route add together. The test's own copy of the
  // contract names each, so the shape check passes and only this file's own lists and words catch it.
  const widened = (additions: Record<string, Record<string, Json>>): JsonObject => {
    const copy = structuredClone(document);
    const into = (copy.components as JsonObject).schemas as JsonObject;
    for (const [name, properties] of Object.entries(additions)) {
      const schema = into[name] as JsonObject;
      schema.properties = { ...(schema.properties as JsonObject), ...properties };
    }
    return copy;
  };
  const integer: Json = { type: "integer" };
  const instantRef: Json = { $ref: "#/components/schemas/Instant" };

  it("catches the audit's keys around the cards once the contract names them: on the day, under its viewer, an own day, an allowance, a club and a waiting Home", () => {
    const cases: [string, Record<string, Record<string, Json>>, string, unknown, string, string[]][] = [
      [
        "drop_count on the day",
        { UpcomingDay: { drop_count: integer } },
        "getOccurrence",
        { ...upcomingDay([bensCard()]), drop_count: 2 },
        "$",
        ["keys", "whitelist"],
      ],
      [
        "hidden_count on the day",
        { UpcomingDay: { hidden_count: integer } },
        "getOccurrence",
        { ...upcomingDay([bensCard()]), hidden_count: 1 },
        "$",
        ["keys", "whitelist"],
      ],
      [
        "a list of ids under viewer",
        { ViewerDay: { drop_ids: { type: "array", items: { type: "string" } } } },
        "getOccurrence",
        { ...upcomingDay([bensCard()]), viewer: { ...placeIn(cleo), drop_ids: [] } },
        "$.viewer",
        ["whitelist"],
      ],
      [
        "post_id on the day's occurrence",
        { Occurrence: { post_id: { type: "string" } } },
        "getOccurrence",
        { ...upcomingDay([bensCard()]), occurrence: { ...saturday, post_id: "p1" } },
        "$.occurrence",
        // A provider's post is a never-word since the round-2 review.
        ["keys", "whitelist"],
      ],
      [
        "committed_at on an own day",
        { OwnDay: { committed_at: instantRef } },
        "getOwnDay",
        { ...ownDay(allowance(1, 1, 0, 0)), committed_at: "2026-11-06T10:00:00Z" },
        "$",
        ["keys", "whitelist"],
      ],
      [
        "filesize on an allowance",
        { Allowance: { filesize: integer } },
        "getOwnDay",
        { ...ownDay(allowance(1, 1, 0, 0)), allowance: { ...allowance(1, 1, 0, 0), filesize: 10 } },
        "$.allowance",
        ["keys", "whitelist"],
      ],
      [
        "drop_count on a club",
        { ClubSummary: { drop_count: integer } },
        "listClubs",
        { server_now: "2026-11-07T06:59:59Z", clubs: [{ ...clubSummary(cleo), drop_count: 2 }], invitations: [] },
        "$.clubs[0]",
        ["keys", "whitelist"],
      ],
      [
        "drop_count on a waiting Home",
        { HomeWaiting: { drop_count: integer } },
        "getHome",
        { ...waitingHome("2026-11-07T06:59:59Z", []), drop_count: 2 },
        "$",
        ["keys", "whitelist"],
      ],
    ];
    for (const [what, additions, id, body, where, caught] of cases) {
      const found = scan(answer(body), context(id, cleo, { document: widened(additions) }));
      expect(checks(found), what).toEqual(caught);
      expect(at(found, "whitelist"), what).toEqual([where]);
      // With the contract as it is, the shape check finds it too.
      expect(checks(scan(answer(body), context(id, cleo))), what).toContain("shape");
    }
    // And the same day without them passes, so it is each key alone.
    expect(scan(answer(upcomingDay([bensCard()])), context("getOccurrence", cleo))).toEqual([]);
  });

  it("catches a camelCase key the contract names, outside the lists and inside them, and passes each key served for a reason", () => {
    // Outside the lists (an account's Me): the never-words alone.
    const row = world.accounts.get("acct_cleo");
    if (row === undefined) throw new Error("the test world has no account for Cleo");
    const me = {
      id: "acct_cleo",
      ...(row.name === null ? {} : { display_name: row.name }),
      ...(row.avatar === null ? {} : { avatar_version: row.avatar }),
      age_confirmed: row.ageConfirmed,
      version: row.version,
    };
    const meWidened = { document: widened({ Me: { avatarUrl: { type: "string" } } }) };
    expect(scan(answer(me), context("getMe", cleo, meWidened))).toEqual([]);
    const outside = scan(answer({ ...me, avatarUrl: "x" }), context("getMe", cleo, meWidened));
    expect(checks(outside)).toEqual(["keys"]);
    expect(at(outside, "keys")).toEqual(["$.avatarUrl"]);
    // Inside them (a day's ClubRef): the list's finding, and the never-words' beside it.
    const found = scan(
      answer({ ...upcomingDay([bensCard()]), club: { ...club(), posterUrl: "x" } }),
      context("getOccurrence", cleo, { document: widened({ ClubRef: { posterUrl: { type: "string" } } }) }),
    );
    expect(at(found, "keys")).toEqual(["$.club.posterUrl"]);
    expect(at(found, "whitelist")).toEqual(["$.club"]);
    // The day's own times, a club's count of members and a member's place: all served (the passes above
    // hold Occurrence's and ClubSummary's), as is a reservation's lapse.
    const reservation = {
      id: "rsv_cleo_live",
      occurrence_id: "occ_sat",
      media_class: "photo",
      expires_at: "2026-11-07T06:59:59Z",
      allowance: allowance(0, 0, 1, 0),
    };
    expect(at(scan(answer(reservation, 201), context("createReservation", cleo)), "keys")).toEqual([]);
  });

  it("catches an object of a schema it holds no list for, and one of no schema, in an answer before the reveal", () => {
    const stats: Json = { type: "object", properties: { photos: integer } };
    const additions = { UpcomingDay: { stats } };
    const found = scan(
      answer({ ...upcomingDay([bensCard()]), stats: { photos: 1 } }),
      context("getOccurrence", cleo, { document: widened(additions) }),
    );
    expect(at(found, "whitelist")).toEqual(["$", "$.stats"]);
    // A new schema, named: the day's list finds the key, and no list holds the schema.
    const named = structuredClone(widened({ UpcomingDay: { stats: { $ref: "#/components/schemas/DayStats" } } }));
    ((named.components as JsonObject).schemas as JsonObject).DayStats = stats;
    const foundNamed = scan(
      answer({ ...upcomingDay([bensCard()]), stats: { photos: 1 } }),
      context("getOccurrence", cleo, { document: named }),
    );
    expect(foundNamed.filter((finding) => finding.check === "whitelist").map((finding) => finding.what)).toEqual([
      "an UpcomingDay that has stats (T10: this file's own list)",
      "a DayStats, which this file holds no list for before the reveal (T10)",
    ]);
    // An answer of another operation (an account's) isn't held to the lists' closed world.
    expect(
      checks(scan(answer({ ...upcomingDay([]), stats: { photos: 1 } }, 200), context("getMe", cleo))),
    ).not.toContain("whitelist");
  });

  it("holds what has opened to its list: a day link among a waiting Home's recent days, and an opened card, its photo and its reactions", () => {
    // The round-2 review: a key on a day link of a Home whose next day still collects, and none of the
    // never-words, passed every check.
    const link = { occurrence: pastSaturday, cover_drop_id: "drp_ben" };
    const homeAt = { now: AFTER_CLOSE };
    const linkWidened = widened({
      DayLink: { drops: integer, unseen: integer, contributors: { type: "array", items: { type: "string" } } },
    });
    const home = (recent: unknown[]) => waitingHome("2026-11-08T02:00:00Z", recent);
    expect(scan(answer(home([link])), context("getHome", cleo, { ...homeAt, document: linkWidened }))).toEqual([]);
    const counted = scan(
      answer(home([{ ...link, drops: 7, unseen: 3, contributors: [ana, cleo] }])),
      context("getHome", cleo, { ...homeAt, document: linkWidened }),
    );
    expect(checks(counted)).toEqual(["whitelist"]);
    // One finding for each key: drops, unseen and contributors.
    expect(at(counted, "whitelist")).toEqual(Array(3).fill("$.recent_days[0]"));
    // Inside an opened day, where the key check doesn't look: a key on a card, its photo or a reaction.
    const opened = (card: unknown) =>
      revealedDay([card], [{ drop_id: "drp_ben", author: person(ben, "Ben"), star_pick: true }]);
    const cases: [string, Record<string, Record<string, Json>>, unknown, string][] = [
      [
        "upcoming on a card",
        { RevealedDayDrop: { upcoming: integer } },
        { ...bensRevealedCard(), upcoming: 2 },
        "$.drops[0]",
      ],
      [
        "next on its photo",
        { RevealedPhoto: { next: integer } },
        { ...bensRevealedCard(), photo: { ...bensRevealedCard().photo, next: 1 } },
        "$.drops[0].photo",
      ],
      [
        "others on a reaction",
        { ReactionSummary: { others: integer } },
        bensRevealedCard([{ reaction: "heart", others: 4 }]),
        "$.drops[0].reactions[0]",
      ],
    ];
    expect(scan(answer(opened(bensRevealedCard())), context("getOccurrence", cleo, { now: OPEN }))).toEqual([]);
    for (const [what, additions, card, where] of cases) {
      const found = scan(
        answer(opened(card)),
        context("getOccurrence", cleo, { now: OPEN, document: widened(additions) }),
      );
      expect(checks(found), what).toEqual(["whitelist"]);
      expect(at(found, "whitelist"), what).toEqual([where]);
    }
  });
});

describe("the API's log as the scanner reads it (T52, T16; the outside audit's A14)", () => {
  const facts = {
    texts: new Needles(worldTexts(world), { cuts: true }),
    keptBack: new Needles(world.canaries.keys()),
    secrets: new Needles(["presented-token-of-forty-three-characters-xx"]),
    made: new Set(["q2Zt0b9aXk1vR3mW"]),
  };
  const line = (fields: Record<string, unknown>) =>
    JSON.stringify({ level: 30, time: 1_762_499_999_000, reqId: "q2Zt0b9aXk1vR3mW", ...fields });
  // The refusals for a value's kind (LOG_KINDS) that the planted lines below meet besides their own problem: a
  // trouble that isn't one of its five words (an object, an array or another text), and an error of another
  // shape, class or code than the API's.
  const troubleNotWord =
    "a value at $.trouble that isn't one of the sign-in keys' troubles (unreachable, timeout, malformed, empty or paused)";
  const errNotShaped =
    "a value at $.err that isn't one of the error classes the API meets and its code, if it has one, in one of their codes' forms, and nothing else";
  // The refusal for a key a line with its message never has (LOG_LINES), which planted lines below meet too.
  const notWith = (msg: string, key: string) => `a key the API doesn't write with the message "${msg}": ${key}`;
  // The four real codes past six digits, written out (LONG_OPENSSL_CODES): pinned whole and passed in the edges test,
  // and each with a person's digits in each of its places refused in the refused-values test.
  const longCodes = [
    "ERR_OSSL_X509_X509V3_LIB",
    "ERR_OSSL_X509V3_X509_LIB",
    "ERR_OSSL_X509V3_X509V3_LIB",
    "ERR_OSSL_X509V3_X509_V3_ROUTINES",
  ];

  it("passes the request line and the warnings the API writes", () => {
    expect(logProblems(line({ op: "getOccurrence", status: 200, ms: 3, msg: "request" }), facts)).toEqual([]);
    expect(logProblems(line({ op: "getHealth", status: 503, ms: 2001, msg: "request" }), facts)).toEqual([]);
    expect(
      logProblems(
        line({ level: 40, err: { type: "PostgresError", code: "57014" }, msg: "database out of time" }),
        facts,
      ),
    ).toEqual([]);
    expect(logProblems(line({ level: 50, trouble: "unreachable", msg: "sign-in keys unavailable" }), facts)).toEqual(
      [],
    );
    // The browser's preflight: the operation it is for, and no `op` (logging.ts requestLine; app.ts).
    expect(logProblems(line({ preflight: "previewInvitation", status: 204, ms: 1, msg: "request" }), facts)).toEqual(
      [],
    );
    expect(logProblems(line({ level: 50, err: { type: "Error" }, msg: "request failed" }), facts)).toEqual([]);
    // services/api/src/failure-count.ts: outside a request, so with no id (log-lines.test.ts drives the real line).
    const notCounted = { level: 40, time: 1_762_499_999_000, err: { type: "Error", code: "57P01" }, kept: 1 };
    expect(logProblems(JSON.stringify({ ...notCounted, msg: "failure not counted" }), facts)).toEqual([]);
  });

  it("passes each kind at its edges, so a kind drawn tighter than the API writes fails here and not only in a red matrix (the slice's first review, N1)", () => {
    // The classes of the errors the API meets, and no others: a class added to the check fails here (the slice's
    // narrow check of its third commit, S2 and S4, and of its fourth, nit 3).
    const classes = [
      "unknown",
      "Error",
      "AggregateError",
      "EvalError",
      "RangeError",
      "ReferenceError",
      "SyntaxError",
      "TypeError",
      "URIError",
      "SuppressedError",
      "AbortError",
      "TimeoutError",
      "PostgresError",
      "NegotiateProtocolVersion",
      "FunctionCallResponse",
      "FastifyError",
      "Fault",
      "InputFault",
      "RangeFault",
      "Refused",
      "KeysUnavailable",
      "StorageUnavailable",
    ];
    expect(ERROR_CLASSES).toEqual(new Set(classes));
    // The four real codes past six digits, written out (LONG_OPENSSL_CODES), pinned whole, so a code added there fails
    // here; each passes below, so one dropped fails there (the slice's narrow check of its eighth commit, finding 1).
    expect(LONG_OPENSSL_CODES).toEqual(new Set(longCodes));
    const edges: Record<string, unknown>[] = [
      ...[10, 20, 30, 40, 50, 60].map((level) => ({ level, msg: "error" })),
      { time: 0, msg: "error" },
      { op: "getHealth", status: 100, ms: 0, msg: "request" },
      { op: "getHealth", status: 599, ms: 0, msg: "request" },
      // The failure counts' line comes outside a request, with no id (an undefined `reqId`, which JSON leaves out).
      { err: { type: "Error" }, kept: 0, msg: "failure not counted", reqId: undefined },
      // Every class of the errors the API meets (ERROR_CLASSES), written out here.
      ...classes.map((type) => ({ err: { type }, msg: "request failed" })),
      // Each form of their codes at its edges: SQLSTATE's five digits and capitals; a capitals' code of one letter and
      // of safeError's 64, with a digit, two digits in a row and a word from a digit, as Node's, Fastify's, jose's and
      // the contract's are, with three and four digits in a row, as Node's OpenSSL codes are, and with six in all, the
      // most any real code outside X509's and X509V3's holds (a general reason PKCS12 may raise, as Node would name
      // it); Node's OpenSSL codes from X509 and X509V3, whose names hold digits, with six digits in all, and the four
      // past six, which pass written out whole (longCodes); a general reason's and a certificate check's; and a site
      // code at its shortest, at its 32 characters, and with its number at 0 and at three digits (the slice's narrow
      // checks of its fourth commit, finding 1, of its fifth, finding 1, of its sixth, finding 1, of its seventh,
      // findings 1 and 2, and of its eighth, findings 1 and 3).
      ...[
        "00000",
        "ZZZZZ",
        "57P01",
        "E",
        `E${"R".repeat(63)}`,
        "E2BIG",
        "ECONNREFUSED",
        "ERR_INVALID_URL",
        "ERR_HTTP2_STREAM_ERROR",
        "ERR_JWT_EXPIRED",
        "FST_ERR_CTP_INVALID_MEDIA_TYPE",
        "FST_ERR_SCH_RESPONSE_SCHEMA_NOT_NESTED_2XX",
        "FST_LIGHTMYREQUEST_DEP01",
        "ERR_HTTP2_STATUS_101",
        "ERR_OSSL_X509_KEY_VALUES_MISMATCH",
        "ERR_SSL_X509_VERIFICATION_SETUP_PROBLEMS",
        "ERR_OSSL_EVP_EXPECTING_A_POLY1305_KEY",
        "ERR_OSSL_X509V3_BN_DEC2BN_ERROR",
        "ERR_OSSL_PKCS12_X509V3_LIB",
        "ERR_OSSL_X509_BAD_X509_FILETYPE",
        ...longCodes,
        "ERR_OSSL_PKCS12_PKCS12_CIPHERFINAL_ERROR",
        "ERR_OSSL_UNSUPPORTED",
        "CERT_HAS_EXPIRED",
        "UNABLE_TO_GET_ISSUER_CERT_LOCALLY",
        "UNSPECIFIED",
        "CONNECTION_CLOSED",
        "VERSION_CONFLICT",
        "a_0",
        "a_999",
        `${"a".repeat(30)}_1`,
        "propose_roster_6",
      ].map((code) => ({ err: { type: "Error", code }, msg: "request failed" })),
      ...["unreachable", "timeout", "malformed", "empty", "paused"].map((trouble) => ({
        trouble,
        msg: "sign-in keys unavailable",
      })),
      // Every message the API writes (LOG_MESSAGES), written out here.
      ...[
        "request",
        "failure not counted",
        "database slow",
        "database unreachable",
        "sign-in keys unavailable",
        "storage unavailable",
        "database out of time",
        "request failed",
        "error",
        "Reply was already sent",
        "request aborted - refusing to accept new requests as server is closing",
      ].map((msg) => (msg === "failure not counted" ? { msg, reqId: undefined } : { msg })),
      // Every operation of the contract, read from its document here, as the operation and as the preflight's.
      ...[...operations.keys()].flatMap((id) => [
        { op: id, status: 200, ms: 1, msg: "request" },
        { preflight: id, status: 204, ms: 1, msg: "request" },
      ]),
    ];
    expect(edges.length).toBeGreaterThan(100);
    expect(
      edges.flatMap((fields) =>
        logProblems(line(fields), facts).map((problem) => `${JSON.stringify(fields)}: ${problem}`),
      ),
    ).toEqual([]);
  });

  it("passes the site code at every site the server's own code makes an error, read from the sites, so a site code the form refuses fails here, beside its site (the slice's narrow check of its fifth commit)", () => {
    // The sites packages/domain/src/fault.test.ts holds to a code written out: each Fault, InputFault, RangeFault and
    // the worker's PrivilegeFault made in the API, the worker and the domain, outside their tests. Each site's code is
    // read as its first argument written out whole, a string and then , or ), and every site must give one, so a site
    // whose code is put together (`"a_1" + n`) fails here too. A class made from one of these is outside this walk;
    // packages/domain/src/fault.test.ts holds its sites (the slice's narrow check of its sixth commit, finding 5).
    const root = join(import.meta.dirname, "..", "..", "..");
    const made = /new (?:Fault|InputFault|RangeFault|PrivilegeFault)\(/g;
    const written = /new (?:Fault|InputFault|RangeFault|PrivilegeFault)\(\s*"([^"]*)"\s*[,)]/g;
    let sites = 0;
    const codes: string[] = [];
    for (const folder of [
      join("services", "api", "src"),
      join("services", "worker", "src"),
      join("packages", "domain", "src"),
    ]) {
      for (const name of readdirSync(join(root, folder), { recursive: true, encoding: "utf8" })) {
        if (!name.endsWith(".ts") || name.endsWith(".test.ts") || name.endsWith(".d.ts")) continue;
        const text = readFileSync(join(root, folder, name), "utf8");
        sites += [...text.matchAll(made)].length;
        codes.push(...[...text.matchAll(written)].map((found) => `${join(folder, name)}: ${found[1] ?? ""}`));
      }
    }
    expect(codes.length).toBe(sites);
    expect(codes.length).toBeGreaterThan(200);
    expect(
      codes.filter(
        (site) =>
          logProblems(
            line({ err: { type: "Fault", code: site.slice(site.indexOf(": ") + 2) }, msg: "request failed" }),
            facts,
          ).length > 0,
      ),
    ).toEqual([]);
  });

  it("refuses a value of a kind the API doesn't write under its key, so a number, object or array can't pass unread (PR #174's second review)", () => {
    const refused: [string, Record<string, unknown>, string[]][] = [
      // The review's two lines: a photo's location as numbers, at the top level and below it.
      ["a location as a duration", { op: "getHealth", status: 200, ms: 37.7749, msg: "request" }, ["ms"]],
      [
        "a location below trouble",
        { trouble: { lat: 37.7749, lng: -122.4194 }, msg: "sign-in keys unavailable" },
        ["trouble"],
      ],
      ["a level that isn't pino's", { level: 35, msg: "error" }, ["level"]],
      ["a level as its name", { level: "info", msg: "error" }, ["level"]],
      ["a time as a string", { time: "2026-11-07T08:00:00Z", msg: "error" }, ["time"]],
      ["a status as a string", { op: "getHealth", status: "200", ms: 1, msg: "request" }, ["status"]],
      ["a status past HTTP's", { op: "getHealth", status: 600, ms: 1, msg: "request" }, ["status"]],
      ["a status below HTTP's", { op: "getHealth", status: 99, ms: 1, msg: "request" }, ["status"]],
      ["a duration below 0", { op: "getHealth", status: 200, ms: -1, msg: "request" }, ["ms"]],
      ["a duration as a string", { op: "getHealth", status: 200, ms: "3", msg: "request" }, ["ms"]],
      ["a count with a fraction", { err: { type: "Error" }, kept: 1.5, msg: "failure not counted" }, ["kept"]],
      ["a count below 0", { err: { type: "Error" }, kept: -2, msg: "failure not counted" }, ["kept"]],
      ["a message as a number", { msg: 41.4 }, ["msg"]],
      // A message the API doesn't write: a location or a phone number as text, one of its own with a value after it,
      // and one of its own in another case (the slice's narrow check of its first review's fixes).
      ["a location as a message", { msg: "37.7749,-122.4194" }, ["msg"]],
      ["a phone number as a message", { msg: "+1 555 0100" }, ["msg"]],
      [
        "a message of the API's with a value after it",
        { err: { type: "Error" }, msg: "request failed: 37.7749" },
        ["msg"],
      ],
      ["a message of the API's in another case", { msg: "Request" }, ["msg"]],
      ["an operation as an array", { op: ["getHealth"], status: 200, ms: 1, msg: "request" }, ["op"]],
      ["a preflight as true", { preflight: true, status: 204, ms: 1, msg: "request" }, ["preflight"]],
      ["a trouble as a number", { trouble: 3, msg: "sign-in keys unavailable" }, ["trouble"]],
      ["an error as a string", { err: "PostgresError", msg: "error" }, ["err"]],
      ["an error with no type", { err: { code: "57014" }, msg: "error" }, ["err"]],
      ["an error whose type is a number", { err: { type: 7 }, msg: "error" }, ["err"]],
      ["an error whose code is a number", { err: { type: "PostgresError", code: 57014 }, msg: "error" }, ["err"]],
      ["an error with a key besides its type and code", { err: { type: "Error", at: 37.7749 }, msg: "error" }, ["err"]],
      ["an error as an array", { err: [{ type: "Error" }], msg: "error" }, ["err"]],
      ["an error as null", { err: null, msg: "error" }, ["err"]],
      // An error's class that isn't one the API meets (ERROR_CLASSES): a location, a person's words, a class that
      // starts with a digit, one past safeError's 64 characters (the slice's first review, S3), and a name alone, with
      // _ or - for its space, a phone number spelled out, and a class of the list in another case (its narrow check of
      // the third commit, S3 and S4).
      ["an error whose class is a location", { err: { type: "lat37.7749" }, msg: "error" }, ["err"]],
      ["an error whose class is a person's words", { err: { type: "Ana's error" }, msg: "error" }, ["err"]],
      ["an error whose class starts with a digit", { err: { type: "37_7749" }, msg: "error" }, ["err"]],
      ["an error whose class is past 64 characters", { err: { type: `E${"r".repeat(64)}` }, msg: "error" }, ["err"]],
      ["an error whose class is a name", { err: { type: "Priya" }, msg: "error" }, ["err"]],
      ["an error whose class is a name with _", { err: { type: "Debby_Okafor" }, msg: "error" }, ["err"]],
      ["an error whose class is a name with -", { err: { type: "Debby-Okafor" }, msg: "error" }, ["err"]],
      ["an error whose class spells a phone number", { err: { type: "tel15555550100" }, msg: "error" }, ["err"]],
      ["an error whose class is the API's in another case", { err: { type: "postgresError" }, msg: "error" }, ["err"]],
      // An error's code in none of the forms of the API's codes (ERROR_CODE_FORMS): a location, an empty code, one
      // past safeError's 64 characters, and each character safeError's form refuses (+, -, @), alone and inside a code
      // that is otherwise of a capitals' code's form or a site code's, so a form that took one of them fails here
      // (its narrow check of the third commit, S3, and the fourth commit's planted mistakes); digits alone, as a phone number or a date is, and a SQLSTATE a character short
      // or long; a location with _ for its dot and sign; a name with _ for its space; a key from a provider; a site
      // code past its 32 characters or with no number; and a capitals' code in small letters. Then the narrow check of
      // the fourth commit's (findings 1 and 2): the characters of a decimal location and a name (., a space, / and :)
      // inside a code of each form; a name in small letters or mixed case, so a form that took either case fails
      // here; _ twice or at the end; a site code with no _ before its number, with a digit in a word, with a number of
      // four digits, or with no number; and a phone number or a location spelled with a word, in either case. Then the
      // narrow check of the fifth commit's (findings 2 and 3): a phone number or a location in capitals with its digits
      // split in runs of two, and a location to a tenth of a degree written with seven digits; and a name in the other
      // case in part of a code (its first letter, or a word after the first), so a form that took either case in one
      // part fails here too. Then the narrow check of the sixth commit's (findings 1 and 3): a phone number or a
      // location in a site code's later words, so a site form that took digits there fails here; and a phone number or
      // a location after an OpenSSL library's name: past six digits in the reason, without Node's ERR_OSSL_ or its
      // OSSL_, after a name Node's map doesn't hold, or after a library's name the form doesn't take; and a name in
      // small letters or with . there. Then the narrow check of the seventh commit's (findings 1 and 3): a phone number
      // or a location whose digits join those of X509V3's or X509's name, and the three OpenSSL codes with seven or
      // eight digits with words before or after them, or other words in their places. Then the narrow check of the
      // eighth commit's (finding 1): a phone number in place of V3 or of X509's digits, in place of LIB, and as one
      // word after LIB. Then the narrow check of the tenth commit's (an aside to finding 1): a phone number in two runs
      // of five joined by _, as two SQLSTATE codes would be. Then the narrow check of the eleventh commit's (finding 3):
      // a site code ending in two, three or four numbers. Then the narrow check of the twelfth commit's (finding 2): a
      // phone number in runs of three, three and four at a site code's end. Then the narrow check of the thirteenth
      // commit's (finding 2): three codes no code written out held, so a change of seeds can't drop them: the routines
      // code changed in two places (which the twelfth commit's codes made at random met and the thirteenth's didn't),
      // a location south and east after a LIB code, and a phone number after an E after the routines code (each met by
      // a few of the thirteenth's). The narrow checks of the ninth and tenth commits' codes around each of the
      // four codes of LONG_OPENSSL_CODES are made after this list; the next test refuses codes made at random from real
      // codes, and the one after pins scanner.ts and the forms as it writes them.
      ["an error whose code is a location", { err: { type: "Error", code: "-122.4194" }, msg: "error" }, ["err"]],
      ["an error whose code is empty", { err: { type: "Error", code: "" }, msg: "error" }, ["err"]],
      [
        "an error whose code is past 64 characters",
        { err: { type: "Error", code: `E${"R".repeat(64)}` }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a phone number with +",
        { err: { type: "Error", code: "+15555550100" }, msg: "error" },
        ["err"],
      ],
      ["an error whose code is a number with -", { err: { type: "Error", code: "-1224194" }, msg: "error" }, ["err"]],
      ["an error whose code holds @", { err: { type: "Error", code: "debby@example" }, msg: "error" }, ["err"]],
      [
        "an error whose code is a name in capitals with -",
        { err: { type: "Error", code: "DEBBY-OKAFOR" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is an address in capitals",
        { err: { type: "Error", code: "ANA@EXAMPLE" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code holds + after capitals",
        { err: { type: "Error", code: "TEL+15555550100" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a site code with -",
        { err: { type: "Error", code: "debby-okafor_1990" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a site code with @",
        { err: { type: "Error", code: "ana@example_1" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a site code with +",
        { err: { type: "Error", code: "tel+1555_1" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is an idempotency key",
        { err: { type: "Error", code: "5f1c9a1e-3b0a-4a54-9d0e-0a3a7d5f2c11" }, msg: "error" },
        ["err"],
      ],
      ["an error whose code is a phone number", { err: { type: "Error", code: "15555550100" }, msg: "error" }, ["err"]],
      ["an error whose code is a date", { err: { type: "Error", code: "19900101" }, msg: "error" }, ["err"]],
      [
        "an error whose code is 4 of SQLSTATE's characters",
        { err: { type: "Error", code: "2350" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is 6 of SQLSTATE's characters",
        { err: { type: "Error", code: "235050" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a location with _",
        { err: { type: "Error", code: "37_7749__122_4194" }, msg: "error" },
        ["err"],
      ],
      ["an error whose code is a name with _", { err: { type: "Error", code: "Debby_Okafor" }, msg: "error" }, ["err"]],
      [
        "an error whose code is a provider's key",
        // A made-up key, put together here so GitHub's push protection doesn't take it for a real one.
        { err: { type: "Error", code: ["sk", "live", "51Hx2abcDEF0123456789ghijkl"].join("_") }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a site code past 32 characters",
        { err: { type: "Error", code: `${"a".repeat(31)}_1` }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a site code with no number",
        { err: { type: "Error", code: "storage_refused" }, msg: "error" },
        ["err"],
      ],
      [
        "an error whose code is a capitals' code in small letters",
        { err: { type: "Error", code: "econnrefused" }, msg: "error" },
        ["err"],
      ],
      ...(
        [
          ["a location with . in a site code", "lat37.7749_1"],
          ["a location with . in capitals", "LAT37.7749"],
          ["a name with . in a site code", "debby.okafor_1"],
          ["a name with a space in a site code", "debby okafor_1"],
          ["a name with a space in capitals", "DEBBY OKAFOR"],
          ["a name with / in a site code", "debby/okafor_1"],
          ["a name with : in a site code", "debby:okafor_1"],
          ["a name in mixed case", "Priya"],
          ["a name in mixed case with a number", "Debby_Okafor_1990"],
          ["a name in capitals with _ twice", "DEBBY__OKAFOR"],
          ["a name in capitals with _ at its end", "DEBBY_"],
          ["a name in a site code with _ twice", "debby__okafor_1"],
          ["a name in a site code with no number", "debby_okafor"],
          ["a name with a number and no _ before it", "debby19"],
          ["a phone number in a site code with no _ before it", "tel15555550100"],
          ["a phone number in a site code", "tel_15555550100"],
          ["a phone number in capitals", "TEL15555550100"],
          ["a phone number after a letter", "E15555550100"],
          ["a year in a site code", "debby_okafor_1990"],
          ["a location in a site code", "lat_37_7749_lng_122_4194"],
          ["a location with _ after a letter", "x37_7749__122_4194"],
          ["a location in capitals", "N37_7749_W122_4194"],
          ["a site code with a digit in a word", "s3_put_1"],
          ["a site code with four digits", "a_1000"],
          ["a name with . in capitals", "DEBBY.OKAFOR"],
          ["a name with + in capitals", "DEBBY+OKAFOR"],
          ["an address in capitals, from a digit", "12_MAIN_STREET"],
          ["a name with - in a site code", "debby-okafor_1"],
          ["a name with + in a site code", "debby+okafor_1"],
          ["a name in mixed case in a site code", "Debby_Okafor_1"],
          ["a phone number in capitals in runs of two", "TEL_15_55_55_50_10_0"],
          ["a phone number in runs of two after a letter", "P1_55_55_55_01_00"],
          ["a location in capitals in runs of two", "N37_77_49_W1_22_41_94"],
          ["a location with words in runs of two", "LAT_37_77_49_LNG_M1_22_41_94"],
          ["a location to a tenth of a degree, seven digits, in capitals", "N37_7_W122_4"],
          ["a name in capitals from a small letter", "dEBBY_OKAFOR"],
          ["a name in small letters after a word in capitals", "NAME_debby_okafor"],
          ["a name in a site code with a capital in a later word", "debby_Okafor_1"],
          ["a phone number in a site code's later words", "tel_15_55_55_50_10_0"],
          ["a phone number whole in a site code's later word", "tel_15555550100_1"],
          ["a location in a site code's later words", "lat_37_7749_lng_122_419"],
          ["a location after an OpenSSL library's name, seven digits", "ERR_OSSL_X509V3_N37_7_W122_4"],
          ["a phone number after an OpenSSL library's name", "ERR_OSSL_X509_TEL_15_55_55_50_10_0"],
          ["six digits after an OpenSSL library's name, with no ERR_OSSL_", "X509V3_TEL_550100"],
          ["six digits after an OpenSSL library's name, with no OSSL_", "ERR_X509V3_TEL_550100"],
          ["six digits after a name Node's map doesn't hold", "ERR_OSSL_X509V4_TEL_550100"],
          ["six digits after the name of an OpenSSL library holding two", "ERR_OSSL_PKCS12_TEL_550100"],
          ["a name in small letters after an OpenSSL library's name", "ERR_OSSL_X509_NAME_debby_okafor"],
          ["a name with . after an OpenSSL library's name", "ERR_OSSL_X509_DEBBY.OKAFOR"],
          ["a phone number whose digits join X509V3's", "ERR_OSSL_X509V3_550100"],
          ["a phone number in runs of two whose digits join X509V3's", "ERR_OSSL_X509V3_TEL_55_01_00"],
          ["a location whose digits join X509's, seven digits", "ERR_OSSL_X509_4_E6_96"],
          ["a phone number before an OpenSSL code of eight digits", "TEL_15555550100_ERR_OSSL_X509V3_X509V3_LIB"],
          ["a phone number after an OpenSSL code of eight digits", "ERR_OSSL_X509V3_X509V3_LIB_TEL_15555550100"],
          ["a phone number in an OpenSSL code's reason, before LIB", "ERR_OSSL_X509V3_TEL_15555550100_LIB"],
          ["a phone number in an OpenSSL code's library", "ERR_OSSL_15555550100_X509V3_LIB"],
          ["a phone number in place of the V3 of an OpenSSL code's library", "ERR_OSSL_X509V15555550100_X509_LIB"],
          ["a phone number in place of the V3 of an OpenSSL code's reason", "ERR_OSSL_X509_X509V15555550100_LIB"],
          ["a phone number in place of X509's digits in an OpenSSL code", "ERR_OSSL_X15555550100_X509_LIB"],
          ["a phone number in place of an OpenSSL code's LIB", "ERR_OSSL_X509V3_X509V3_15555550100"],
          ["a phone number as one word after an OpenSSL code's LIB", "ERR_OSSL_X509V3_X509V3_LIB_15555550100"],
          ["a phone number in two runs of five, as two SQLSTATE codes joined by _", "15555_50100"],
          ["a phone number's last seven digits as two numbers at a site code's end", "tel_555_0100"],
          ["nine digits of a phone number as three numbers at a site code's end", "tel_155_555_501"],
          ["a phone number as four numbers at a site code's end", "tel_155_555_501_00"],
          ["a location as four numbers at a site code's end", "lat_37_774_122_419"],
          ["a ten-digit phone number as three numbers at a site code's end", "tel_555_555_0100"],
          [
            "the routines code changed in two places, a number for its 3 and a number after it",
            "ERR_OSSL_X509V3_X509_V3638_ROUTINES_286",
          ],
          [
            "a location south and east in two words after an OpenSSL code's LIB",
            "ERR_OSSL_X509V3_X509_LIB_S338688_E1512093",
          ],
          ["a phone number in a word from E after the routines code", "ERR_OSSL_X509V3_X509_V3_ROUTINES_E15555550100"],
        ] as const
      ).map(([what, code]): [string, Record<string, unknown>, string[]] => [
        `an error whose code is ${what}`,
        { err: { type: "Error", code }, msg: "error" },
        ["err"],
      ]),
    ];
    // Each of the four codes of LONG_OPENSSL_CODES with a person's digits in each of its places (the slice's narrow
    // checks of its ninth and tenth commits, finding 1 of each): a phone number or a location, whole or split in runs
    // of other lengths (persons, below), in place of each of its words and of each run of its digits, as words in each
    // gap between its words and at either end, joined to the end of each of its words, and in place of every word
    // between its ERR_OSSL and its last word; and the code in small letters, alone and with each shape after it (the
    // twelfth commit's, finding 2). So a check that took one of these codes, as a form beside the set or as the set
    // read loosely, fails here. They are fixed places and shapes: a loosening drawn just below them (a count over codes
    // of another number of words, one-digit words, digits joined to the start of a word, a few of the code's words
    // replaced) passes them (the slice's narrow check of its eleventh commit, finding 1); the next test, over codes
    // made at random, reaches some such loosenings, and the pin after it holds the forms as written. Words pass, as the
    // capitals' form passes any words. Each is named by its place; a code listed above is left out.
    const persons = [
      ["a phone number", "15555550100"],
      ["a phone number in runs of two", "15_55_55_50_10_0"],
      ["a phone number in runs of six and five", "155555_50100"],
      ["a phone number in runs of five", "15555_50100"],
      ["a phone number's last seven digits", "5550100"],
      ["a phone number's last seven digits after a word", "TEL_5550100"],
      ["a location to a tenth of a degree", "N37_7_W122_4"],
      ["a location to a ten-thousandth of a degree", "N37_7749_W122_4194"],
      ["a phone number's last seven digits in runs of three and four", "555_0100"],
      ["a ten-digit phone number in runs of three, three and four", "555_555_0100"],
      ["a phone number in runs of one, three, three and four", "1_555_555_0100"],
      ["a location to a ten-thousandth of a degree without its points", "N377749_W1224194"],
      ["a location south and east to a ten-thousandth of a degree", "S33_8688_E151_2093"],
    ] as const;
    const listedCodes = new Set(refused.map(([, fields]) => (fields.err as { code?: unknown } | undefined)?.code));
    const nearLong = new Map<string, string>();
    for (const code of longCodes) {
      const words = code.split("_");
      const last = words[words.length - 1] ?? "";
      for (const [person, digits] of persons) {
        const places: [string, string][] = [
          ...words.map((word, at): [string, string] => [
            `in place of its word ${String(at + 1)}, ${word}`,
            words.map((other, i) => (i === at ? digits : other)).join("_"),
          ]),
          ...[...code.matchAll(/[0-9]+/g)].map((run): [string, string] => [
            `in place of its digits ${run[0]} at ${String(run.index)}`,
            code.slice(0, run.index) + digits + code.slice(run.index + run[0].length),
          ]),
          ...[...words.keys(), words.length].map((at): [string, string] => [
            at < words.length ? `as words before its word ${String(at + 1)}` : "as words at its end",
            [...words.slice(0, at), digits, ...words.slice(at)].join("_"),
          ]),
          ...words.map((word, at): [string, string] => [
            `joined to the end of its word ${String(at + 1)}, ${word}`,
            words.map((other, i) => (i === at ? other + digits : other)).join("_"),
          ]),
          [`in place of its words between ERR_OSSL and ${last}`, ["ERR", "OSSL", digits, last].join("_")],
        ];
        for (const [place, value] of places)
          if (!listedCodes.has(value) && !nearLong.has(value)) nearLong.set(value, `${code} with ${person} ${place}`);
      }
      const small = code.toLowerCase();
      if (!listedCodes.has(small) && !nearLong.has(small)) nearLong.set(small, `${code} in small letters`);
      for (const [person, digits] of persons) {
        const after = `${small}_${digits.toLowerCase()}`;
        if (!listedCodes.has(after) && !nearLong.has(after))
          nearLong.set(after, `${code} in small letters with ${person} at its end`);
      }
    }
    for (const [value, what] of nearLong)
      refused.push([`an error whose code is ${what}`, { err: { type: "Error", code: value }, msg: "error" }, ["err"]]);
    // The key each refusal for a kind names; the words of each are pinned below.
    const named = (fields: Record<string, unknown>): string[] =>
      logProblems(line(fields), facts)
        .filter((problem) => problem.startsWith("a value at $."))
        .map((problem) => problem.slice("a value at $.".length).split(" ")[0] ?? "");
    for (const [what, fields, keys] of refused) expect(named(fields), what).toEqual(keys);
    // Each problem's words, so a kind's description is what a reader of the matrix's failure sees.
    expect(logProblems(line({ op: "getHealth", status: 200, ms: 37.7749, msg: "request" }), facts)).toEqual([
      "a value at $.ms that isn't a whole number of 0 or more",
    ]);
    expect(
      logProblems(line({ trouble: { lat: 37.7749, lng: -122.4194 }, msg: "sign-in keys unavailable" }), facts),
    ).toEqual([troubleNotWord]);
    expect(logProblems(line({ op: "getHealth", status: 600, ms: 1, msg: "request" }), facts)).toEqual([
      "a value at $.status that isn't an HTTP status, a whole number from 100 to 599",
    ]);
    expect(logProblems(line({ level: 35, msg: "error" }), facts)).toEqual([
      "a value at $.level that isn't one of pino's levels (10, 20, 30, 40, 50 or 60)",
    ]);
    expect(logProblems(line({ err: { type: "Error", at: 37.7749 }, msg: "error" }), facts)).toEqual([errNotShaped]);
    expect(logProblems(line({ msg: "37.7749,-122.4194" }), facts)).toEqual([
      "a value at $.msg that isn't one of the messages the API writes",
    ]);
    // The one line the API writes that the check refuses: Fastify's for the address it listens on, which holds a URL
    // and comes only from `listen`, which no test whose lines the check reads calls (they inject), so the check never
    // meets it (docs/plans/api-b2-log-value-types.md section 2; the slice's narrow checks).
    const listening = { level: 30, time: 1_762_499_999_000, msg: "Server listening at http://127.0.0.1:8080" };
    expect(logProblems(JSON.stringify(listening), facts).map((problem) => problem.split(": ")[0])).toEqual([
      "a value at $.msg that isn't one of the messages the API writes",
      "a URL, storage path or provider host at $.msg",
    ]);
  });

  it("refuses codes made at random from real codes with a person's digits added, each holding more digits than its form takes (the slice's narrow checks of its eleventh and twelfth commits)", () => {
    // The forms take six digits at most in capitals, five in SQLSTATE's and three in a site code, and none beside the
    // four codes of LONG_OPENSSL_CODES written out, which hold seven and eight. So no code with seven digits or more
    // passes but those four, and no code in small letters with four or more. The codes are made from real codes the
    // API meets (the four half the time), each with runs of digits, some with a letter or a word before them, in place
    // of any run of the code's words or of one of its runs of digits, all at its end or start, as words in any gap, or
    // joined to the start or end of any word: 1 to 12 more digits in a code that keeps the four's, and 7 to 20 in all
    // in any other (4 to 12 in a site code), half the time just past the limit; the generator keeps only codes that
    // break the rule. A form widened past its digits fails here where these codes hold the shape it was drawn for, not
    // wherever it was widened: a count scoped to a family of codes none of the seeds is from, a form taking exactly a
    // phone number's groups after one of the four, or SQLSTATE's form taking six digits (the rule stops at seven)
    // passes them all (the slice's narrow check of its twelfth commit, findings 1 to 3), and the next test pins the
    // forms as written. A seeded generator makes the same 20,000 codes on every run, so a failure names the code it
    // passed and the seed it came from, and can be run again.
    const seeds = {
      long: longCodes,
      capitals: [
        "ERR_OSSL_EC_ELLIPTIC_CURVE_ROUTINES",
        "ERR_OSSL_X509_X509_CERTIFICATE_ROUTINES",
        "ERR_OSSL_X509_KEY_VALUES_MISMATCH",
        "ERR_OSSL_PKCS12_X509V3_LIB",
        "ERR_OSSL_X509_BAD_X509_FILETYPE",
        "ERR_OSSL_X509V3_BAD_IP_ADDRESS",
        "ERR_HTTP2_STATUS_INVALID",
        "ERR_SSL_WRONG_VERSION_NUMBER",
        "ERR_TLS_CERT_ALTNAME_INVALID",
        "UNABLE_TO_VERIFY_LEAF_SIGNATURE",
        "UND_ERR_CONNECT_TIMEOUT",
        "FST_ERR_CTP_BODY_TOO_LARGE",
        "ECONNREFUSED",
        "23505",
        "40P01",
        "ERR_OSSL_EVP_EXPECTING_A_POLY1305_KEY",
        "ERR_OSSL_ASN1_ASN1_LIB",
        "ERR_CRYPTO_ARGON2_NOT_SUPPORTED",
        "ERR_JWE_DECRYPTION_FAILED",
        "CONNECTION_CLOSED",
      ],
      site: [
        "accept_invitation_1",
        "clock_8",
        "decide_roster_1",
        "leave_club_5",
        "propose_roster_1",
        "release_2",
        "update_me_2",
      ],
    };
    let state = 20_261_202;
    const next = (): number => {
      state = (state + 0x6d2b79f5) | 0;
      let mixed = Math.imul(state ^ (state >>> 15), 1 | state);
      mixed = (mixed + Math.imul(mixed ^ (mixed >>> 7), 61 | mixed)) ^ mixed;
      return ((mixed ^ (mixed >>> 14)) >>> 0) / 4_294_967_296;
    };
    const between = (low: number, high: number): number => low + Math.floor(next() * (high - low + 1));
    const pick = <T>(items: readonly T[]): T => items[between(0, items.length - 1)] as T;
    const digitsIn = (value: string): number => value.replace(/[^0-9]/g, "").length;
    const made = new Map<string, string>();
    const letters = {
      capitals: ["N", "S", "E", "W", "TEL", "LAT", "V", "X"],
      small: ["n", "s", "e", "w", "tel", "lat", "v", "x"],
    };
    let tries = 0;
    while (made.size < 20_000 && tries < 200_000) {
      tries += 1;
      const kind = next() < 0.5 ? "long" : next() < 0.6 ? "capitals" : "site";
      const seed = pick(seeds[kind]);
      const small = kind === "site";
      const least = small ? 4 : 7;
      // The runs are placed first, each as a mark (<A> to <H>), some with a letter or a word before it: in place of a
      // run of the seed's words or of one of its runs of digits, all at its end or start, or each in a gap or joined
      // to a word. Then the digits are drawn and cut among the marks.
      const marks = Array.from({ length: next() < 0.5 ? between(1, 3) : between(1, 8) }, (_, i) => {
        const mark = `<${String.fromCharCode(65 + i)}>`;
        const before = next();
        const letter = pick(small ? letters.small : letters.capitals);
        return before < 0.15 ? [letter + mark] : before < 0.25 ? [letter, mark] : [mark];
      }).flat();
      let words = seed.split("_");
      const place = next();
      if (place < 0.25) {
        const from = between(0, words.length - 1);
        words = [...words.slice(0, from), ...marks, ...words.slice(between(from + 1, words.length))];
      } else if (place < 0.35 && /[0-9]/.test(seed)) {
        const run = pick([...seed.matchAll(/[0-9]+/g)]);
        words = (seed.slice(0, run.index) + marks.join("_") + seed.slice(run.index + run[0].length)).split("_");
      } else if (place < 0.5) {
        words = next() < 0.7 ? [...words, ...marks] : [...marks, ...words];
      } else {
        for (const mark of marks) {
          const where = next();
          const word = between(0, words.length - 1);
          if (where < 0.5) words.splice(between(0, words.length), 0, mark);
          else if (where < 0.75) words[word] = `${words[word] ?? ""}${mark}`;
          else words[word] = `${mark}${words[word] ?? ""}`;
        }
      }
      const placed = words.join("_");
      const runs = [...placed.matchAll(/<[A-H]>/g)].length;
      // A code that keeps its seed's digits past the limit (the four) takes 1 to 12 more; any other is brought to
      // 7 to 20 in all (4 to 12 in a site code), half the time just past the limit.
      const kept = digitsIn(placed.replace(/<[A-H]>/g, ""));
      const total = next() < 0.5 ? between(least, least + 1) : between(least, small ? 12 : 20);
      const size = Math.max(runs, kept >= least ? between(1, 12) : total - kept);
      const digits = Array.from({ length: size }, () => String(between(0, 9))).join("");
      const at = new Set<number>();
      while (at.size < runs - 1) at.add(between(1, size - 1));
      const ends = [0, ...[...at].sort((a, b) => a - b), size];
      const cut = ends.slice(1).map((end, i) => digits.slice(ends[i], end));
      const code = placed.replace(/<([A-H])>/g, (_, mark: string) => cut[mark.charCodeAt(0) - 65] ?? "");
      if (code.length > (small ? 32 : 64) || made.has(code) || (small && !/[a-z]/.test(code))) continue;
      if (digitsIn(code) < least || longCodes.includes(code)) continue;
      made.set(code, `${seed} with ${cut.join(" ")}`);
    }
    // The codes reach every seed, and the check refuses each.
    expect(made.size).toBe(20_000);
    const codes = [...made.keys()];
    for (const seed of [...seeds.long, ...seeds.capitals, ...seeds.site])
      expect(
        [...made.values()].some((how) => how.startsWith(`${seed} with`)),
        seed,
      ).toBe(true);
    expect(
      codes
        .filter(
          (code) => !logProblems(line({ err: { type: "Error", code }, msg: "error" }), facts).includes(errNotShaped),
        )
        .map((code) => `${code}: ${made.get(code) ?? ""}`),
    ).toEqual([]);
  });

  it("pins scanner.ts whole by its sha256, and shows the code forms, what isErrorCode takes beside them and the err kind's reading of a code as it writes them, so a change anywhere in the check is a change here, where a review sees it (T58; the slice's narrow checks of its twelfth to fourteenth commits)", () => {
    // Codes made reach a form widened past its digits only where they hold the shape it was drawn for: a count scoped
    // to a family of codes none of the seeds is from (ERR_OSSL_CMS_ with eight digits), or a form taking exactly a
    // phone number's groups after one of the four, passes every code the tests make, and no list of codes reaches
    // every such form (the slice's narrow check of its twelfth commit, findings 1 and 2). A form can also be widened
    // outside the text that writes it: pushed onto ERROR_CODE_FORMS through a cast, a second err entry or a set() on
    // LOG_KINDS, an own `has` on LONG_OPENSSL_CODES or ERROR_CLASSES, a case skipped in logProblems' loop, or the forms
    // left verbatim in a comment beside a live copy (the slice's narrow check of its thirteenth commit, finding 1). So
    // scanner.ts is pinned whole by its sha256: any change to it changes this test, where a review sees it, and a
    // widening is the founder's to approve (T58). Change the hash only with the change to scanner.ts, reviewed as a
    // change to the check. The forms, isErrorCode and the err kind are written out below as well, so the test shows
    // what they are. The pin covers the whole file, the pre-reveal scanner (T10) too: a change to either updates the
    // hash in the same commit (sha256sum tests/src/privacy/scanner.ts). The pin holds the file's bytes as this test
    // reads them, not the module another test runs: a vitest config's plugin, alias or transform could hand another
    // test an edited copy (the slice's narrow check of its fifteenth commit, finding 1). What scanner.ts imports isn't
    // held here either: isObject (operations.ts) can't widen the check, as it only lets an object on to the checks of
    // its keys, but the contract's OPERATIONS is a mutable array, read once as scanner.ts loads. The next test names
    // the files that name what scanner.ts exports to the check, and says what else neither test holds.
    const source = readFileSync(join(import.meta.dirname, "scanner.ts"), "utf8");
    expect(
      createHash("sha256").update(source).digest("hex"),
      "scanner.ts changed: review the change as a change to the log check and the pre-reveal scanner (T58, T10), then put its sha256sum here",
    ).toBe("13c4293a8a964dd441a611f143641b56c2ed826bbca57b9097f034ea293fd19f");
    const written = (start: string, end: string): string => {
      expect(source.split(start).length - 1, start).toBe(1);
      const from = source.indexOf(start);
      return source.slice(from, source.indexOf(end, from) + end.length);
    };
    expect(written("const ERROR_CODE_FORMS", "];")).toBe(
      [
        "const ERROR_CODE_FORMS: readonly RegExp[] = [",
        "  /^[0-9A-Z]{5}$/,",
        "  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,",
        "  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,",
        "];",
      ].join("\n"),
    );
    expect(written("const isErrorCode", ";\n")).toBe(
      [
        "const isErrorCode = (value: unknown): boolean =>",
        '  typeof value === "string" &&',
        "  value.length <= 64 &&",
        "  (LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS.some((form) => form.test(value)));",
        "",
      ].join("\n"),
    );
    expect(written('    "err",\n', "    ],\n  ],\n")).toBe(
      [
        '    "err",',
        "    [",
        '      "one of the error classes the API meets and its code, if it has one, in one of their codes\' forms, and nothing else",',
        "      // services/api/src/logging.ts safeError, held to the classes and codes the API meets.",
        "      (value: unknown) =>",
        "        isObject(value) &&",
        '        ERROR_CLASSES.has(value["type"]) &&',
        '        (!("code" in value) || isErrorCode(value["code"])) &&',
        '        Object.keys(value).every((key) => key === "type" || key === "code"),',
        "    ],",
        "  ],",
        "",
      ].join("\n"),
    );
  });

  it("names every file under tests/ that spells out a name scanner.ts exports to the log check, or takes scanner.ts whole or names its file, the names each holds, whether it imports each from scanner.ts alone and each module it takes whole, and refuses a link, so such a file is seen here (the slice's narrow checks of its thirteenth to thirty-first commits)", () => {
    // A script that imports a set, a map or a class of the log check could change it at run time (an add through a
    // cast, a method on a class), in its own process, outside scanner.ts's pin (the slice's narrow check of its
    // thirteenth commit, finding 1). So this test reads scanner.ts with the TypeScript parser, each statement on its
    // own: the names a variable, function, class, enum, interface or type statement declares (a type and a value may
    // share one), and the names an export modifier or an export list exports, by the name other files import (an alias
    // is a name of its own). Any other export fails here, its names unknown: a default export, a re-export, an export
    // *, an export =, a string name, an exported statement of another kind. scanner.ts takes the modules its static
    // imports name, listed here (node:buffer, node:crypto, node:http, @tadayo/contracts, ./operations.ts), so a new
    // import changes the list, for a review to read; a static import whose path holds the word scanner, in any case,
    // fails here whatever the list says, and so do these other ways of loading a module or reaching its own exports: an
    // import =, a dynamic import, import.meta, the names require, eval, Function, getBuiltinModule and createRequire
    // (the slice's narrow check of its twentieth commit, finding 1); the names vitest's module runner binds in each
    // module (module, exports and any name starting __, as __vite_ssr_dynamic_import__ and __vite_ssr_exports__: its
    // twenty-first, finding 1); and this as a parameter, outside a class's own members or in a decorator (a function
    // called as a template's tag gets the module's exports as this: its twenty-second, finding 1; and a decorator the
    // module's own this, the global object under vitest, once a tsconfig turns experimentalDecorators on: its
    // twenty-third, nit 7; its twenty-fourth, finding 1). Past these, scanner.ts loads itself or reaches its own
    // exports only through a module it imports, a new one, which the list shows a review, or one it imports already,
    // whose code a review reads (a module under tests/ that takes it whole by a path it writes is listed below; one
    // that puts the path together at run time is not), or in a way named below as outside what this test holds (a
    // class's member handed out as a function, a global, code run from a string). The names held: every name exported
    // from LOG_LINES on, the log check; and every value exported before LOG_LINES that the check's code reaches through
    // any chain of the file's own declarations, comments not read (NEVER_VALUE). Every declaration before LOG_LINES
    // that the check reaches is pinned too, values and types, and so is every other exported value that reaches a value
    // the check reaches, the check's own among them (scan, whose code the pin holds): a set added there and read by the
    // check, or a new way of handing one out through the file's own declarations (a holder, a getter), fails here until
    // it is named (the slice's narrow checks of its fifteenth to nineteenth commits).
    // The files: every file under tests/ but the folder tests/node_modules, of any extension, the vitest configs among
    // them, but scanner.ts and scanner.test.ts, which name them all; a link under tests/, whatever its name, fails
    // here, as the walk doesn't follow it. Files left under tests/ on a machine (a merge's .orig, an editor's swap
    // file, a coverage folder) are read too and fail it, named; CI makes none. Each is read as a script whatever its
    // extension, as vite may run a file of any extension as one: parsed as TSX, JSX, JavaScript or TypeScript when its
    // extension says so, and both as TypeScript and as JavaScript otherwise. A file holds a name when the name stands
    // in its text as a whole word (no letter, digit, underscore or $ on either side, or a word boundary on both), or in
    // an identifier, a string or a regular expression as the parser reads them, their escapes spelled out (\x, \u,
    // octal, and the rest both as a string reads them and as a regular expression does, and as a URL reads them, the
    // spaces and control characters at their ends trimmed, their tabs and line breaks dropped and their percent escapes
    // decoded, as a string handed to a load through a constant, String.raw or new URL is read by a URL parser: the
    // slice's narrow check of its twenty-fifth commit, finding 1; its twenty-sixth, finding 1), again for a string of
    // code they hold, and a regular expression's case folded under its i flag or an inline (?i:), and a RegExp call's
    // strings folded always (the slice's narrow check of its twentieth commit); and it holds a value the pin above
    // names as handing out what the check reaches (scan) when it imports or re-exports it by name, from any module, as
    // the word is too common to look for. The word scanner stands in a text when no letter, digit, underscore or $ is
    // on either side of it and .test, escaped or not, doesn't follow it (scanner.test.ts is this file). A file is
    // listed too when it takes scanner.ts whole by a path written relative to it or one in which the word scanner
    // stands ("#scanner", "@privacy/scanner.ts"), as written or as those readings read it (Node's own loader, which
    // runs every module when vite's module runner is off and a module a config's dependency option sends it, reads a
    // specifier as a URL: its twenty-sixth, finding 2; its twenty-seventh, finding 1): a default import, by name too (a
    // type's import aside), a namespace, side-effect (one that binds no value too, import {} or export {} from, or one
    // whose every name is a type's, which verbatimModuleSyntax keeps as one, though vite's module runner drops such a
    // re-export: its twenty-eighth, nit 5; its twenty-ninth, nit 3), dynamic, import = or require import, an export *
    // (export type * too, which is erased: its twenty-ninth, nit 3), a default re-export, a vi.mock, vi.doMock,
    // vi.importActual or vi.importMock. It is listed when an import or re-export statement in it (a type's too) or a
    // load in one of those forms names a module by a specifier with a scheme but node:, read after vite's /@id/ prefix
    // (a file: URL can spell scanner.ts's path in escapes, a data: URL can carry code: its twenty-fourth, finding 2;
    // its twenty-fifth, nit 2), or by a specifier with a query, or a hash past its first character, as written or as
    // those readings read it, whatever it names (vite reads a query as a choice of how to load a module: ?raw reads a
    // file as a string, and a query ending in .tsx or .jsx runs a module as JSX whatever its own extension: its
    // thirty-first, finding 3; none is under tests/ today); when it calls import.meta.glob, whatever its pattern; when
    // it names vite's module runner (viteModuleRunner, or vite-module-runner as a flag) in its text, an identifier or a
    // string, whatever it sets, as with the runner off Node's loader runs every module and reads each specifier as a
    // URL (its twenty-sixth, finding 2; none is under tests/ today); when its text, an identifier or a string holds a
    // name vite's or vitest's module runner binds in a module, or a global vitest sets (the sequence __vi_, __vite_ or
    // __vitest_ anywhere in it, in any case, as written or as one of those readings reads it, so abc__vi_def too,
    // failing safe: its thirtieth, nit 4; an import's binding, __vite_ssr_import_0__, or __vi_import_0__ in a file that
    // calls vi.mock, holds every export of the module it imports, whatever names the import binds: its twenty-ninth,
    // finding 1; none is under tests/ today); when it holds JSX (an element or a fragment) as any of its parses reads
    // it, whose text no reading reads, nor an attribute's HTML entities (its thirtieth, finding 1; its thirty-first,
    // finding 3; none is under tests/ today); when the word inspector stands, in any case, in its text (a comment's
    // too), an identifier or a string as written or as one of those readings reads it, as node:inspector's Runtime
    // domain hands out any live object of a test's process, scanner.ts's unexported sets among them, with no reference
    // to the module (a string of code, a data: URL or a file read as text can name it: its thirtieth, finding 2; its
    // thirty-first, finding 1; none is under tests/ today); and when the word scanner stands in a regular expression,
    // or in a string with no space in it as written or as one of those readings reads it, or as a path in a string with
    // a space (after /, \, #, a quote or a backtick, or before .ts or another script extension: a string of code a
    // config's transform adds), other than the path of an import, a re-export, a load in one of those forms or a type's
    // import (a config's plugin matching /\/scanner\.ts$/ or "./scanner.ts?copy", a path joined to "scanner", an
    // alias's path). A file whose extension isn't a script's is listed when the word scanner stands anywhere in its
    // text; and so is a package.json whose imports or exports, or any file read as a tsconfig's JSON whose
    // compilerOptions' paths (a tsconfig, or a file one extends, whatever its name), hold a target with a *, whatever
    // it names, as the import that uses it fills the * and its fill can hold ../ segments, so it can reach files it
    // doesn't name (the slice's narrow check of its twenty-third commit, finding 2); a target that ends in / (a folder
    // the import's rest is appended to) or has a scheme but node: (a URL, whose escapes spell a path no word rule
    // reads: its twenty-fourth, finding 2); or any other target that names scanner.ts against any base: its path from
    // the machine's root, named with .ts, .js or .jsx (which TypeScript and vite read as .ts) or bare, its backslashes
    // kept or read as slashes, as written and cut at its first ? or #, and a / or ? after it dropped (its
    // twenty-second, finding 2; its twenty-third, findings 1 and 2; its twenty-fourth, finding 2). A target that
    // reaches scanner.ts through a link (/proc/self/cwd) is listed only by the word scanner in the file's text. Each
    // listed file's imports and re-exports are read: a name it doesn't import from scanner.ts, or binds from any other
    // module too, is marked; a named import or re-export whose specifier names scanner.ts only as one of those readings
    // reads it is listed with that specifier, as the marks read a specifier as written (its twenty-seventh, nit 3); so
    // is each module it takes whole or mocks in one of those forms, and each such string or pattern. So a file that
    // takes the check whole or names its file, or holds a name and reaches the check through a wrapper or a script it
    // takes in one of those forms, fails here. The result is compared as text, with toBe, so an equality tester a setup
    // file adds can't make it pass.
    // What this test and the pin hold is that list and scanner.ts's bytes. Neither holds what the tests' code or config
    // does at run time otherwise: a review reads that. Among it, what the slice's narrow checks of its fourteenth to
    // thirty-first commits found: a name or scanner.ts's path put together at run time (a key built from pieces, a path
    // built by code or its case changed by code, or a path written in a script file's comment and read back by code
    // through Function.prototype.toString: its thirty-first, nit 6); scanner.ts's own exports reached through this in a
    // class's member handed out as a function, through a global by any key, written as a string, put together or found
    // by walking the global's own names (globalThis, process, vitest's own state; in a file under tests/, a key that
    // spells a name vitest sets is listed above: its thirtieth, nit 3), through vitest's own exports (vitest/runtime's
    // __INTERNAL.getWorkerState, whose state holds every module's exports: its thirty-first, finding 4), through the
    // binding vite's module runner gives an import of scanner.ts, which holds every export, in any file that imports
    // one of its values by name, a value the check doesn't hold among them (harness.ts and device.ts import
    // transportProblem), by the binding's name put together at run time, as code a direct eval runs (written out, it is
    // listed above: its twenty-ninth, finding 1), or by code in a string that Function or another function constructor
    // runs (AsyncFunction, GeneratorFunction), reached as a function's constructor, and a module it reaches that way; a
    // name or the word scanner spelled only by what a regular expression matches (a class, a quantifier, an
    // alternation: scann[e]r, scan{2}er), or in a case its own text doesn't hold, folded by a flag outside the literal,
    // or the call to RegExp by that name, that holds the text (a pattern held in a constant and given to RegExp, RegExp
    // under another name); a module outside tests/ (a wrapper or a re-export there, a link there to scanner.ts, or a
    // config, taken by a file that holds no name, by a listed file under a name it doesn't hold, or by scanner.ts
    // itself through a new import); Node's own loader running scanner.ts, by vite's module runner turned off from
    // outside tests/ (a flag on the command line) or by a config's dependency option that names neither the runner nor
    // the word scanner, under tests/ or outside it (server.deps.external matching scanner.ts, a string entry joined to
    // deps.moduleDirectories, or vite's ssr.external or an environment's resolve.external, which vitest adds to
    // server.deps.external: its twenty-sixth, finding 2; its twenty-seventh, finding 1; its twenty-eighth, nit 2); code
    // a string holds as a data: URL that no reading decodes (in base64, or in percent escapes nested deeper than the
    // three readings), which Node's own loader runs under vite's module runner too, and what that code does, as the
    // modules it imports and what they do (its twenty-sixth, finding 2; its twenty-seventh, nit 2; its twenty-eighth,
    // finding 1); a built-in module's function replaced, by any module or by a preload Node is handed (a config's
    // execArgv with --import, or NODE_OPTIONS in its env), in a test's process or in vitest's own (a config's code, a
    // globalSetup), as node:vm's runInThisContext, through which vite's module runner runs each module's code, so that
    // a module evaluated before scanner.ts can rewrite scanner.ts's code, choosing it by a piece of its path that
    // doesn't spell the word (its twenty-eighth, finding 1), or node:fs/promises' readFile, through which vite reads
    // each module's source in vitest's own process, while the pin reads scanner.ts's bytes on disk (its twenty-ninth,
    // nit 2); node:inspector's Runtime domain (queryObjects, callFunctionOn), which reaches any live object of a test's
    // process, scanner.ts's unexported sets among them, with no reference to the module and no prototype changed, from
    // a module that names it in a way no reading reads (a name put together at run time; a file under tests/ in which
    // the word inspector stands is listed above), from a debugger attached from outside, or from inside the process
    // over the inspector's own server, opened by the process's own signal (process.kill with SIGUSR1 or its number,
    // process._debugProcess) or by --inspect handed to it (a config's execArgv or NODE_OPTIONS) and reached by fetch
    // and a WebSocket, naming no module (its thirtieth, finding 2; its thirty-first, finding 2); a global or a
    // built-in's prototype changed anywhere (Set.prototype.has, RegExp.prototype.test, reached also through a set a
    // listed file holds); what a listed file, or scanner.test.ts itself, does with the names it holds or with a named
    // import of another module (a function of a wrapper under another name, and in other files' processes too when a
    // config turns isolate off); a setup file, an equality tester, a vi.mock, or a vitest config's plugin, transform or
    // resolve option (an alias, the extensions it tries) that names none of them, neither takes scanner.ts whole nor
    // holds the word scanner as above (an alias whose capture fills the word in, an extension that ends it); and what
    // the modules scanner.ts imports do (./operations.ts, the contract's OPERATIONS, a mutable array a script loaded
    // first could push onto, a loader added to one).
    const source = readFileSync(join(import.meta.dirname, "scanner.ts"), "utf8");
    const start = "/**\n * The messages a line of the API's log has";
    expect(source.split(start).length - 1).toBe(1);
    const at = source.indexOf(start);
    const parsed = ts.createSourceFile("scanner.ts", source, ts.ScriptTarget.Latest, true, ts.ScriptKind.TS);
    const declared = new Map<string, ts.Statement[]>();
    const exported = new Map<string, string>();
    const values = new Set<string>();
    const unknown: string[] = [];
    const namesOf = (name: ts.BindingName): string[] =>
      ts.isIdentifier(name)
        ? [name.text]
        : name.elements.flatMap((element) => (ts.isOmittedExpression(element) ? [] : namesOf(element.name)));
    for (const statement of parsed.statements) {
      const own = ts.isVariableStatement(statement)
        ? statement.declarationList.declarations.flatMap((declaration) => namesOf(declaration.name))
        : (ts.isFunctionDeclaration(statement) ||
              ts.isClassDeclaration(statement) ||
              ts.isEnumDeclaration(statement) ||
              ts.isInterfaceDeclaration(statement) ||
              ts.isTypeAliasDeclaration(statement)) &&
            statement.name !== undefined
          ? [statement.name.text]
          : [];
      for (const name of own) declared.set(name, [...(declared.get(name) ?? []), statement]);
      if (!ts.isInterfaceDeclaration(statement) && !ts.isTypeAliasDeclaration(statement))
        for (const name of own) values.add(name);
      const modifiers = ts.canHaveModifiers(statement) ? (ts.getModifiers(statement) ?? []) : [];
      if (modifiers.some((modifier) => modifier.kind === ts.SyntaxKind.ExportKeyword)) {
        if (own.length === 0 || modifiers.some((modifier) => modifier.kind === ts.SyntaxKind.DefaultKeyword))
          unknown.push(statement.getText());
        else for (const name of own) exported.set(name, name);
      }
      if (ts.isExportDeclaration(statement)) {
        if (
          statement.moduleSpecifier !== undefined ||
          statement.exportClause === undefined ||
          !ts.isNamedExports(statement.exportClause)
        )
          unknown.push(statement.getText());
        else
          for (const element of statement.exportClause.elements)
            if (!ts.isIdentifier(element.name) || element.name.text === "default") unknown.push(element.getText());
            else exported.set(element.name.text, (element.propertyName ?? element.name).text);
      } else if (ts.isExportAssignment(statement)) unknown.push(statement.getText());
    }
    for (const [name, local] of exported) if (!declared.has(local)) unknown.push(`${name} (${local})`);
    const imports: string[] = [];
    // Whether a this is a class's own: in a member of a class (but its computed name or a decorator), arrow functions
    // passed through.
    const classThis = (node: ts.Node): boolean => {
      let from = node;
      for (let at = node.parent; !ts.isSourceFile(at); from = at, at = at.parent)
        if (ts.isDecorator(at)) return false;
        else if (ts.isClassElement(at) && ts.isClassLike(at.parent) && from !== at.name) return true;
        else if (ts.isFunctionLike(at) && !ts.isArrowFunction(at)) return false;
      return false;
    };
    const loading = (node: ts.Node): void => {
      if (ts.isImportDeclaration(node) && ts.isStringLiteral(node.moduleSpecifier)) {
        imports.push(node.moduleSpecifier.text);
        if (/scanner/iu.test(node.moduleSpecifier.text)) unknown.push(node.getText());
      } else if (
        ts.isImportDeclaration(node) ||
        ts.isImportEqualsDeclaration(node) ||
        (ts.isCallExpression(node) && node.expression.kind === ts.SyntaxKind.ImportKeyword) ||
        (ts.isMetaProperty(node) && node.keywordToken === ts.SyntaxKind.ImportKeyword) ||
        (ts.isIdentifier(node) &&
          (["require", "eval", "Function", "getBuiltinModule", "createRequire", "module", "exports", "this"].includes(
            node.text,
          ) ||
            node.text.startsWith("__"))) ||
        (node.kind === ts.SyntaxKind.ThisKeyword && !classThis(node))
      )
        unknown.push(node.getText());
      ts.forEachChild(node, loading);
    };
    loading(parsed);
    expect(unknown.join("\n")).toBe("");
    expect(imports.join(" ")).toBe("node:buffer node:crypto node:http @tadayo/contracts ./operations.ts");
    const isName = (node: ts.Identifier): boolean => {
      const parent = node.parent;
      return !(
        ((ts.isPropertyAccessExpression(parent) || ts.isQualifiedName(parent)) &&
          (ts.isPropertyAccessExpression(parent) ? parent.name : parent.right) === node) ||
        ((ts.isPropertyAssignment(parent) ||
          ts.isMethodDeclaration(parent) ||
          ts.isPropertyDeclaration(parent) ||
          ts.isPropertySignature(parent) ||
          ts.isMethodSignature(parent) ||
          ts.isGetAccessorDeclaration(parent) ||
          ts.isSetAccessorDeclaration(parent) ||
          ts.isEnumMember(parent)) &&
          parent.name === node)
      );
    };
    const reach = (from: readonly ts.Statement[]): Set<ts.Statement> => {
      const reached = new Set(from);
      const queue = [...reached];
      for (let statement = queue.pop(); statement !== undefined; statement = queue.pop()) {
        const visit = (node: ts.Node): void => {
          if (ts.isIdentifier(node) && isName(node))
            for (const found of declared.get(node.text) ?? [])
              if (!reached.has(found)) {
                reached.add(found);
                queue.push(found);
              }
          ts.forEachChild(node, visit);
        };
        visit(statement);
      }
      return reached;
    };
    const reached = reach(parsed.statements.filter((statement) => statement.getStart() >= at));
    const statementsOf = (name: string): ts.Statement[] => declared.get(exported.get(name) ?? name) ?? [];
    const inCheck = [...exported.keys()].filter((name) =>
      statementsOf(name).some((statement) => statement.getStart() >= at),
    );
    expect(inCheck.join(" ")).toBe(
      "LOG_LINES LOG_MESSAGES PINO_KEYS LOG_KEYS TROUBLES ERROR_CLASSES LONG_OPENSSL_CODES LOG_KINDS REQUEST_ID worldTexts Needles LogFacts logProblems",
    );
    const reachedBefore = [...declared]
      .filter(([, statements]) => statements.some((statement) => reached.has(statement) && statement.getStart() < at))
      .map(([name]) => name);
    expect(reachedBefore.join(" ")).toBe(
      "MediaClass WorldDrop WorldDay WorldMember WorldReservation WorldUpload WorldClub WorldAccount WorldInvitation WorldFacts NEVER_VALUE SHORTEST_TEXT strings",
    );
    const reachedValues = new Set(
      [...reached].filter(
        (statement) => !ts.isInterfaceDeclaration(statement) && !ts.isTypeAliasDeclaration(statement),
      ),
    );
    const handing = [...exported.keys()].filter((name) => {
      const own = statementsOf(name);
      return (
        values.has(exported.get(name) ?? name) &&
        !inCheck.includes(name) &&
        [...reach(own)].some((statement) => reachedValues.has(statement) && !own.includes(statement))
      );
    });
    expect(handing.join(" ")).toBe("scan");
    const before = [...exported.keys()].filter(
      (name) => !inCheck.includes(name) && statementsOf(name).some((statement) => reachedValues.has(statement)),
    );
    expect(before.join(" ")).toBe("NEVER_VALUE");
    const names = [...inCheck, ...before];
    const root = join(import.meta.dirname, "..", "..");
    const files: string[] = [];
    const links: string[] = [];
    const walk = (folder: string): void => {
      for (const entry of readdirSync(join(root, folder), { withFileTypes: true })) {
        const path = folder === "" ? entry.name : `${folder}/${entry.name}`;
        if (entry.isSymbolicLink()) links.push(path);
        else if (entry.isDirectory()) {
          if (path !== "node_modules") walk(path);
        } else if (entry.isFile()) files.push(path);
        else links.push(path);
      }
    };
    walk("");
    expect(links.join("\n")).toBe("");
    expect(files).toContain("vitest.privacy.config.ts");
    const scanner = "src/privacy/scanner";
    const tester = (...patterns: RegExp[]): ((text: string, fold?: boolean) => boolean) => {
      const folded = patterns.map((pattern) => new RegExp(pattern.source, `${pattern.flags}i`));
      return (text, fold = false) => (fold ? folded : patterns).some((pattern) => pattern.test(text));
    };
    const scannerWord = tester(/(?<![\p{ID_Continue}$])scanner(?![\p{ID_Continue}$]|\\?\.test)/u);
    // vite's module runner as a config's key or a flag names it (experimental.viteModuleRunner,
    // --experimental.vite-module-runner).
    const runnerWord = /vite[-_]?module[-_]?runner/iu;
    // A name vite's or vitest's module runner binds in each module (each import's binding, __vite_ssr_import_0__, or
    // __vi_import_0__ in a file that calls vi.mock, holds every export of the module it imports, whatever names the
    // import binds), or a global vitest sets (__vitest_worker__, __vitest_mocker__).
    const bindingWord = /__vi(?:te|test)?_/iu;
    // The word inspector, node:inspector's name, whose Runtime domain hands out any live object of a test's process
    // (Runtime.queryObjects, Runtime.callFunctionOn), scanner.ts's unexported sets among them.
    const inspectorWord = /(?<![\p{ID_Continue}$])inspector(?![\p{ID_Continue}$])/iu;
    const scannerPath = tester(
      /[\\/#"'`]scanner(?![\p{ID_Continue}$]|\\?\.test)|(?<![\p{ID_Continue}$])scanner\.[cm]?[jt]sx?(?![\p{ID_Continue}$])/u,
    );
    const words = names.map((each) => {
      const name = each.replaceAll("$", "\\$");
      const word = new RegExp(`(?<![\\p{ID_Continue}$])${name}(?![\\p{ID_Continue}$])`, "u");
      return [each, tester(word, new RegExp(`\\b${name}\\b`, "u"))] as const;
    });
    // An escape spelled out as a regular expression reads it (a class escape a space) or as a string does (an identity
    // escape its letter, a line continuation nothing, \n a line break).
    const controls: Record<string, string> = { b: "\b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\v" };
    const decode = (text: string, regex: boolean): string =>
      text.replace(
        /\\(?:x([0-9a-fA-F]{2})|u\{([0-9a-fA-F]+)\}|u([0-9a-fA-F]{4})|([0-7]{1,3})|(\r\n|[\n\r\u2028\u2029])|(c[A-Za-z]|[pP]\{[^}]*\}|k<[^>]*>|[bBdDsSwWfnrtv])|([^]))/gu,
        (
          match: string,
          two?: string,
          braced?: string,
          four?: string,
          octal?: string,
          continued?: string,
          lettered?: string,
          plain?: string,
        ) => {
          const point = Number.parseInt(two ?? braced ?? four ?? octal ?? "", octal === undefined ? 16 : 8);
          return continued !== undefined
            ? regex
              ? continued
              : ""
            : lettered !== undefined
              ? regex
                ? " "
                : (controls[lettered] ?? lettered)
              : plain !== undefined
                ? plain
                : point <= 0x10ffff
                  ? String.fromCodePoint(point)
                  : match;
        },
      );
    // A text as a URL reads it: the spaces and control characters at its ends trimmed, its tabs and line breaks
    // dropped, and its percent escapes decoded.
    const asUrl = (text: string): string =>
      text
        .replace(/^[\p{Cc} ]+|[\p{Cc} ]+$/gu, "")
        .replace(/[\t\n\r]/gu, "")
        .replace(/%([\da-f]{2})/giu, (_match: string, hex: string) => String.fromCharCode(Number.parseInt(hex, 16)));
    // A text and its escapes spelled out both ways and as a URL reads them, three times over (a string of code in a
    // string of code).
    const layers = (text: string): string[] => {
      const all = new Set([text]);
      let edge = [text];
      for (let depth = 0; depth < 3 && edge.length > 0; depth++) {
        edge = [...new Set(edge.flatMap((one) => [decode(one, false), decode(one, true), asUrl(one)]))].filter(
          (one) => !all.has(one),
        );
        for (const one of edge) all.add(one);
      }
      return [...all];
    };
    // A regular expression's case is folded under its i flag or an inline (?i:), and a RegExp call's strings always.
    const folds = /\(\?[a-z]*i[a-z]*(?:-[a-z]*)?:/u;
    const regExpCall = (node: ts.Node): boolean => {
      const value = ts.isTemplateHead(node)
        ? node.parent
        : ts.isTemplateMiddle(node) || ts.isTemplateTail(node)
          ? node.parent.parent
          : node;
      const call = value.parent;
      return (
        (ts.isCallExpression(call) || ts.isNewExpression(call)) &&
        call.arguments?.includes(value as ts.Expression) === true &&
        ((ts.isIdentifier(call.expression) && call.expression.text === "RegExp") ||
          (ts.isPropertyAccessExpression(call.expression) && call.expression.name.text === "RegExp"))
      );
    };
    // Whether a module's specifier or a target has a scheme but node: (a file: URL, a data: URL), read as vite and a
    // URL read it: vite's /@id/ prefix dropped and its __x00__ placeholder read as a null, tabs and line breaks dropped
    // anywhere, and spaces and control characters before it (and more: a space of any kind).
    const scheme = (spec: string): boolean => {
      const text = spec
        .replace(/^(?:\/@id\/)+/u, "")
        .replaceAll("__x00__", "\0")
        .replace(/[\t\n\r]/gu, "");
      const name = /^[\s\p{Cc}]*([a-z][a-z\d+.-]*):/iu.exec(text)?.[1];
      return name !== undefined && name.toLowerCase() !== "node";
    };
    // Whether a module's specifier holds a query, or a hash past its first character, as written or as the readings
    // read it: vite reads a query as a choice of how to load the module (?raw reads a file as a string, and a query
    // ending in .tsx or .jsx runs a module as JSX whatever its own extension).
    const queried = (spec: string): boolean =>
      layers(spec).some((one) => one.includes("?") || one.indexOf("#", 1) !== -1);
    const strings = (value: unknown): string[] =>
      typeof value === "string"
        ? [value]
        : typeof value === "object" && value !== null
          ? Object.values(value as Record<string, unknown>).flatMap(strings)
          : [];
    const naming: string[] = [];
    for (const path of files.sort()) {
      if (path === `${scanner}.ts` || path === `${scanner}.test.ts`) continue;
      const text = readFileSync(join(root, path), "utf8");
      const code = /\.[cm]?[jt]sx?$/.test(path);
      const raw = words.filter(([, test]) => test(text)).map(([each]) => each);
      const namesFile = !code && scannerWord(text);
      let namesRunner = runnerWord.test(text);
      let namesBinding = bindingWord.test(text);
      let namesInspector = inspectorWord.test(text);
      const kinds = path.endsWith(".tsx")
        ? [ts.ScriptKind.TSX]
        : path.endsWith(".jsx")
          ? [ts.ScriptKind.JSX]
          : /\.[cm]?js$/.test(path)
            ? [ts.ScriptKind.JS]
            : code
              ? [ts.ScriptKind.TS]
              : [ts.ScriptKind.TS, ts.ScriptKind.JS];
      const target = (spec: string): string =>
        spec.startsWith(".") ? posix.join(posix.dirname(path), spec).replace(/\.[cm]?[jt]sx?$/, "") : spec;
      const fromScanner = new Set<string>();
      const elsewhere = new Map<string, string[]>();
      const whole: string[] = namesFile ? ["text naming scanner.ts's file"] : [];
      const spelled = new Set(raw);
      const scannerTaken: string[] = [...whole];
      const loads = (call: ts.CallExpression): string | undefined =>
        call.expression.kind === ts.SyntaxKind.ImportKeyword
          ? "dynamic import"
          : ts.isIdentifier(call.expression) && call.expression.text === "require"
            ? "require"
            : ts.isPropertyAccessExpression(call.expression) &&
                call.expression.expression.getText() === "vi" &&
                ["mock", "doMock", "importActual", "importMock"].includes(call.expression.name.text)
              ? `vi.${call.expression.name.text}`
              : ts.isPropertyAccessExpression(call.expression) &&
                  ts.isMetaProperty(call.expression.expression) &&
                  call.expression.name.text === "glob"
                ? "import.meta.glob"
                : undefined;
      const url = (spec: string): void => {
        if (queried(spec) && !whole.includes(`a query: ${spec}`)) {
          whole.push(`a query: ${spec}`);
          scannerTaken.push("a query");
        }
        if (!scheme(spec) || whole.includes(`a URL: ${spec}`)) return;
        whole.push(`a URL: ${spec}`);
        scannerTaken.push("a URL");
      };
      const takes = (how: string, spec: string): void => {
        url(spec);
        whole.push(`${how} of ${spec}`);
        if (how === "import.meta.glob" || layers(spec).some((one) => target(one) === scanner || scannerWord(one)))
          scannerTaken.push(how);
      };
      const targets: string[] = [];
      if (posix.basename(path) === "package.json") {
        let json: unknown;
        try {
          json = JSON.parse(text);
        } catch {
          scannerTaken.push("package.json not read");
        }
        if (isObject(json)) targets.push(...strings(json["imports"]), ...strings(json["exports"]));
      }
      // Any file read as a tsconfig's JSON: a tsconfig, or a file one extends, whatever its name.
      const config: unknown = ts.parseConfigFileTextToJson(path, text).config;
      const options = isObject(config) ? config["compilerOptions"] : undefined;
      if (isObject(options)) targets.push(...strings(options["paths"]));
      // A target with a * can reach files it doesn't name, scanner.ts among them: the import that uses it fills the *,
      // its fill can hold ./ and ../ segments, and the resolver follows them after filling (the slice's narrow check of
      // its twenty-third commit, finding 2). A target that ends in / maps a folder, the import's rest appended to it; a
      // target with a scheme but node: is a URL, whose escapes, and the tabs and line breaks a URL drops, spell a path
      // the word rules don't read (its twenty-fourth, finding 2). So each of these is listed whatever it names; none is
      // under tests/ today. Any other target is read against any base, as a tsconfig's baseUrl may be set in a file
      // that extends it and ${configDir} is filled in by whatever reads it (its twenty-first, finding 2): it is listed
      // when, as written or cut at its first ? or #, ${configDir} and its leading ./, ../ and / dropped, normalised
      // with its backslashes kept or read as slashes (its twenty-third, finding 1), and a / or ? after it dropped, it
      // is the end of scanner.ts's path from the machine's root, named with .ts, .js, .jsx or bare. A target that
      // reaches scanner.ts otherwise (through a link, as /proc/self/cwd) is listed only by the word scanner in its
      // file's text. The any-base reading is a second guard: a target that names scanner.ts holds the word, and the
      // string rule reads it too, as every file is read as a script (its twenty-fifth, nit 4), and it alone reads a
      // target's percent escapes and its escapes as a regular expression reads them (both read JSON's own escapes: its
      // twenty-seventh; its twenty-eighth, nit 3). Each listed target is named with why (its twenty-fifth, nit 3).
      const ends = (target: string): boolean =>
        [target, target.replace(/[?#].*$/su, "")].some((each) => {
          const tail = posix
            .normalize(each.replaceAll("${configDir}", "."))
            .replace(/[/?]+$/u, "")
            .replace(/^(?:\.\.\/|\/)+/u, "");
          return (
            tail !== "" &&
            ["ts", "js", "jsx", ""].some((extension) =>
              join(root, `${scanner}${extension && "."}${extension}`).endsWith(`/${tail}`),
            )
          );
        });
      for (const each of targets) {
        const why = each.includes("*")
          ? "with a *"
          : each.endsWith("/")
            ? "a folder"
            : scheme(each)
              ? "a URL"
              : ends(each) || ends(each.replaceAll("\\", "/"))
                ? "naming scanner.ts"
                : undefined;
        if (why === undefined) continue;
        whole.push(`a target, ${why}: ${each}`);
        scannerTaken.push("a pattern");
      }
      const readStatements = (file: ts.SourceFile): void => {
        for (const statement of file.statements) {
          if (ts.isImportEqualsDeclaration(statement)) {
            const reference = statement.moduleReference;
            if (ts.isExternalModuleReference(reference) && ts.isStringLiteralLike(reference.expression))
              takes("import = require", reference.expression.text);
            else whole.push(`import = ${reference.getText()}`);
          }
          if (!ts.isImportDeclaration(statement) && !ts.isExportDeclaration(statement)) continue;
          const from = statement.moduleSpecifier;
          if (from === undefined || !ts.isStringLiteral(from)) continue;
          url(from.text);
          const bound: [string, string, boolean][] = [];
          const read =
            target(from.text) !== scanner &&
            !scannerWord(from.text) &&
            layers(from.text).some((one) => target(one) === scanner || scannerWord(one));
          if (ts.isImportDeclaration(statement)) {
            const clause = statement.importClause;
            if (clause === undefined) takes("side-effect import", from.text);
            else if (clause.phaseModifier !== ts.SyntaxKind.TypeKeyword) {
              if (clause.name !== undefined) takes("default import", from.text);
              if (clause.namedBindings !== undefined && ts.isNamespaceImport(clause.namedBindings))
                takes("namespace import", from.text);
              // An import that binds no value (import {} from, or import { type X } from, which verbatimModuleSyntax
              // keeps as import {} from) loads the module as a side-effect import does.
              if (
                clause.name === undefined &&
                clause.namedBindings !== undefined &&
                ts.isNamedImports(clause.namedBindings) &&
                clause.namedBindings.elements.every((element) => element.isTypeOnly)
              )
                takes("side-effect import", from.text);
            }
            if (clause?.namedBindings !== undefined && ts.isNamedImports(clause.namedBindings))
              for (const element of clause.namedBindings.elements)
                bound.push([
                  (element.propertyName ?? element.name).text,
                  element.name.text,
                  clause.phaseModifier === ts.SyntaxKind.TypeKeyword || element.isTypeOnly,
                ]);
          } else if (statement.exportClause !== undefined && ts.isNamedExports(statement.exportClause)) {
            // A re-export that binds no value, export {} from, loads the module as a side-effect import does; one
            // whose every name is a type's, export { type X } from, does under tsc, which keeps it as export {} from,
            // though vite's module runner drops it: listed all the same, failing safe.
            if (!statement.isTypeOnly && statement.exportClause.elements.every((element) => element.isTypeOnly))
              takes("side-effect re-export", from.text);
            for (const element of statement.exportClause.elements)
              bound.push([
                (element.propertyName ?? element.name).text,
                element.name.text,
                statement.isTypeOnly || element.isTypeOnly,
              ]);
          } else takes("export *", from.text);
          if (read && bound.length > 0) {
            whole.push(`names bound from ${from.text}, read as scanner.ts`);
            scannerTaken.push("a specifier");
          }
          for (const [imported, local, typeOnly] of bound) {
            if (imported === "default" && !typeOnly)
              takes(ts.isImportDeclaration(statement) ? "default import" : "default re-export", from.text);
            for (const each of [imported, local]) if (handing.includes(each)) spelled.add(each);
            if (target(from.text) === scanner) fromScanner.add(imported);
            else
              for (const each of new Set([imported, local]))
                if (names.includes(each) || handing.includes(each))
                  elsewhere.set(each, [...(elsewhere.get(each) ?? []), from.text]);
          }
        }
      };
      const visit = (node: ts.Node): void => {
        if (ts.isIdentifier(node) || ts.isPrivateIdentifier(node)) {
          for (const [each, test] of words) if (test(node.text)) spelled.add(each);
          if (runnerWord.test(node.text)) namesRunner = true;
          if (bindingWord.test(node.text)) namesBinding = true;
          if (inspectorWord.test(node.text)) namesInspector = true;
        }
        // JSX's text and an attribute's HTML entities are read by no reading, so a file holding JSX, as any of its
        // parses reads it, is listed.
        if (ts.isJsxElement(node) || ts.isJsxSelfClosingElement(node) || ts.isJsxFragment(node)) {
          whole.push("JSX");
          scannerTaken.push("JSX");
        }
        if (ts.isCallExpression(node)) {
          const how = loads(node);
          const [first] = node.arguments;
          if (how !== undefined)
            takes(how, first !== undefined && ts.isStringLiteralLike(first) ? first.text : "a module put together");
        }
        const regex = ts.isRegularExpressionLiteral(node);
        if (
          regex ||
          ts.isStringLiteralLike(node) ||
          ts.isTemplateHead(node) ||
          ts.isTemplateMiddle(node) ||
          ts.isTemplateTail(node)
        ) {
          const slash = node.text.lastIndexOf("/");
          const texts = layers(regex ? node.text.slice(1, slash) : node.text);
          const fold =
            (regex && node.text.slice(slash + 1).includes("i")) ||
            regExpCall(node) ||
            texts.some((one) => folds.test(one));
          for (const [each, test] of words) if (texts.some((one) => test(one, fold))) spelled.add(each);
          if (texts.some((one) => runnerWord.test(one))) namesRunner = true;
          if (texts.some((one) => bindingWord.test(one))) namesBinding = true;
          if (texts.some((one) => inspectorWord.test(one))) namesInspector = true;
          if (
            !ts.isImportDeclaration(node.parent) &&
            !ts.isExportDeclaration(node.parent) &&
            !ts.isExternalModuleReference(node.parent) &&
            !(ts.isLiteralTypeNode(node.parent) && ts.isImportTypeNode(node.parent.parent)) &&
            !(
              ts.isCallExpression(node.parent) &&
              node.parent.arguments[0] === node &&
              loads(node.parent) !== undefined
            ) &&
            texts.some((one) =>
              (regex || !/\s/.test(node.text) || !/\s/.test(one) ? scannerWord : scannerPath)(one, fold),
            )
          ) {
            whole.push(
              `a string naming ${JSON.stringify(node.text.length > 60 ? `${node.text.slice(0, 60)}…` : node.text)}`,
            );
            scannerTaken.push("a string");
          }
        }
        ts.forEachChild(node, visit);
      };
      for (const kind of kinds) {
        const file = ts.createSourceFile(path, text, ts.ScriptTarget.Latest, true, kind);
        readStatements(file);
        visit(file);
      }
      if (namesRunner) {
        whole.push("vite's module runner named");
        scannerTaken.push("the module runner");
      }
      if (namesBinding) {
        whole.push("a name vite or vitest binds");
        scannerTaken.push("a runner's binding");
      }
      if (namesInspector) {
        whole.push("the word inspector");
        scannerTaken.push("the inspector");
      }
      const held = [...names, ...handing].filter((each) => spelled.has(each)).sort();
      if (held.length === 0 && scannerTaken.length === 0) continue;
      const marked = held.map((each) => {
        const marks = [
          ...(fromScanner.has(each) ? [] : ["not imported from scanner.ts"]),
          ...(elsewhere.has(each) ? [`bound from ${[...new Set(elsewhere.get(each))].join(", ")}`] : []),
        ];
        return marks.length === 0 ? each : `${each} (${marks.join("; ")})`;
      });
      naming.push(`${path}: ${[...marked, ...[...new Set(whole)].map((each) => `[${each}]`)].join(" ")}`);
    }
    expect(naming.join("\n")).toBe(
      [
        "src/privacy/log-lines.test.ts: LogFacts Needles TROUBLES logProblems",
        "src/privacy/matrix.test.ts: Needles logProblems scan worldTexts",
      ].join("\n"),
    );
  });

  it("names a kind for every key the log may write but reqId, whose form is checked instead (REQUEST_ID)", () => {
    expect([...LOG_KINDS.keys()].sort()).toEqual([...LOG_KEYS].filter((key) => key !== "reqId").sort());
  });

  it("names every message the API writes and the keys each line with it has, written out here, so a message or key added to the check fails here (the slice's narrow check of its third commit, S2)", () => {
    expect(new Map([...LOG_LINES].map(([msg, keys]) => [msg, [...keys].sort()]))).toEqual(
      new Map([
        ["request", ["ms", "op", "preflight", "reqId", "status"]],
        ["failure not counted", ["err", "kept"]],
        ["database slow", ["reqId"]],
        ["database unreachable", ["err", "reqId"]],
        ["sign-in keys unavailable", ["reqId", "trouble"]],
        ["storage unavailable", ["err", "reqId"]],
        ["database out of time", ["err", "reqId"]],
        ["request failed", ["err", "reqId"]],
        ["error", ["err", "reqId"]],
        ["Reply was already sent", ["reqId"]],
        ["request aborted - refusing to accept new requests as server is closing", ["reqId"]],
      ]),
    );
    expect([...LOG_KEYS].sort()).toEqual(
      ["err", "kept", "level", "ms", "msg", "op", "preflight", "reqId", "status", "time", "trouble"].sort(),
    );
    // pino's keys, which every line has whatever its message, and no others: a key added here would go on every line
    // (the slice's narrow check of its fourth commit, nit 4).
    expect([...PINO_KEYS].sort()).toEqual(["level", "msg", "time"]);
  });

  it("refuses a line with no message, and a key on a line whose message the API never writes it with, so a count can't ride on another line (the slice's narrow check of its third commit, S1)", () => {
    // The review's lines: a count holding a location or a phone number on the request line; a duration, a status
    // or a count on a failure's line that has none; and the failure counts' line with a request's id.
    const refused: [string, Record<string, unknown>, string[]][] = [
      [
        "a location as a count on the request line",
        { op: "getHealth", status: 200, ms: 1, kept: 37774900, msg: "request" },
        [notWith("request", "kept")],
      ],
      [
        "a phone number as a count on the request line",
        { op: "getHealth", status: 200, ms: 1, kept: 15555550100, msg: "request" },
        [notWith("request", "kept")],
      ],
      [
        "a status on the sign-in keys' line",
        { trouble: "unreachable", status: 555, msg: "sign-in keys unavailable" },
        [notWith("sign-in keys unavailable", "status")],
      ],
      ["a count on the slow database's line", { kept: 1, msg: "database slow" }, [notWith("database slow", "kept")]],
      [
        "a duration on a failure's line",
        { err: { type: "Error" }, ms: 15555550100, msg: "request failed" },
        [notWith("request failed", "ms")],
      ],
      [
        "an error on the request line",
        { op: "getHealth", status: 500, ms: 1, err: { type: "Error" }, msg: "request" },
        [notWith("request", "err")],
      ],
      [
        "a trouble on the closing server's line",
        { trouble: "timeout", msg: "request aborted - refusing to accept new requests as server is closing" },
        [notWith("request aborted - refusing to accept new requests as server is closing", "trouble")],
      ],
      [
        "a request's id on the failure counts' line",
        { err: { type: "Error" }, kept: 1, msg: "failure not counted" },
        [notWith("failure not counted", "reqId")],
      ],
      // An operation on a line that isn't the request's: `op` and `preflight` aren't pino's (the narrow check of the
      // fourth commit, nit 4).
      [
        "an operation on the slow database's line",
        { op: "getHealth", msg: "database slow" },
        [notWith("database slow", "op")],
      ],
      [
        "the preflight's operation on the failure counts' line",
        {
          err: { type: "Error" },
          kept: 1,
          preflight: "previewInvitation",
          msg: "failure not counted",
          reqId: undefined,
        },
        [notWith("failure not counted", "preflight")],
      ],
    ];
    for (const [what, fields, expected] of refused) expect(logProblems(line(fields), facts), what).toEqual(expected);
    // A line with no message, which no line of the API's is: ownMessage gives a line with an error and none its own.
    expect(logProblems(JSON.stringify({ level: 30, time: 1_762_499_999_000 }), facts)).toEqual([
      "a line with no message",
    ]);
    expect(logProblems(line({ op: "getHealth", status: 200, ms: 1 }), facts)).toEqual(["a line with no message"]);
    // A message off the list is refused for its kind, and its keys only against every key the log writes.
    expect(logProblems(line({ op: "getHealth", kept: 1, msg: "served" }), facts)).toEqual([
      "a value at $.msg that isn't one of the messages the API writes",
    ]);
  });

  it("holds every key to its kind against a value of every kind, and names each key's kind in its own words (the slice's first review, S1, N3)", () => {
    // Each key's kind as its refusal names it, written out here rather than taken from LOG_KINDS.
    const kinds: Record<string, string> = {
      level: "one of pino's levels (10, 20, 30, 40, 50 or 60)",
      time: "a whole number of 0 or more",
      msg: "one of the messages the API writes",
      op: "one of the contract's operation ids",
      preflight: "one of the contract's operation ids",
      status: "an HTTP status, a whole number from 100 to 599",
      ms: "a whole number of 0 or more",
      err: "one of the error classes the API meets and its code, if it has one, in one of their codes' forms, and nothing else",
      trouble: "one of the sign-in keys' troubles (unreachable, timeout, malformed, empty or paused)",
      kept: "a whole number of 0 or more",
    };
    expect(Object.keys(kinds).sort()).toEqual([...LOG_KINDS.keys()].sort());
    const anError = { type: "Error" };
    // A value of every kind JSON has, and numbers at and past the kinds' edges: a fraction (a coordinate among
    // them), below 0, past the safe whole numbers, a level, a status, past HTTP's; text a location can be, a message,
    // and a path of the contract, which no operation id is.
    const samples: unknown[] = [
      0,
      1.5,
      -1,
      30,
      37,
      200,
      600,
      122.4194,
      -122.4194,
      2 ** 53,
      "x",
      "request",
      "getHealth",
      "timeout",
      "37.7749,-122.4194",
      "/v1/me",
      true,
      false,
      null,
      {},
      [],
      anError,
      [anError],
      { type: "Error", lat: 37.7749 },
    ];
    // What each key takes of the samples; it refuses every other for its kind.
    const takes: Record<string, unknown[]> = {
      level: [30],
      time: [0, 30, 37, 200, 600],
      ms: [0, 30, 37, 200, 600],
      kept: [0, 30, 37, 200, 600],
      status: [200],
      msg: ["request"],
      op: ["getHealth"],
      preflight: ["getHealth"],
      trouble: ["timeout"],
      err: [anError],
    };
    const got: string[] = [];
    const expected: string[] = [];
    for (const [key, kind] of Object.entries(kinds))
      for (const sample of samples) {
        const where = `${key}: ${JSON.stringify(sample)}`;
        const fields = key === "msg" ? { msg: sample } : { [key]: sample, msg: "request" };
        for (const problem of logProblems(line(fields), facts))
          if (problem.startsWith("a value at $.")) got.push(`${where}: ${problem}`);
        if (!(takes[key] ?? []).includes(sample)) expected.push(`${where}: a value at $.${key} that isn't ${kind}`);
      }
    expect(got).toEqual(expected);
    // 10 keys, 24 samples, and 22 taken.
    expect(expected).toHaveLength(10 * 24 - 22);
  });

  it("holds every text people wrote in the world: captions, comments, names, a club's name and labels, an invitation's names", () => {
    // The test world with a comment on a drop and a roster on an invitation, which it has neither of.
    const written = {
      ...world,
      drops: new Map(
        [...world.drops].map(([id, drop], index) => [id, index === 0 ? { ...drop, comments: ["Lovely light"] } : drop]),
      ),
      invitations: new Map(
        [...world.invitations].map(([id, invitation], index) => [
          id,
          index === 0 ? { ...invitation, roster: ["Pip Quill"] } : invitation,
        ]),
      ),
    };
    const texts = worldTexts(written);
    expect(texts).toContain("Lovely light");
    expect(texts).toContain("Pip Quill");
    for (const drop of world.drops.values()) if (drop.caption !== null) expect(texts).toContain(drop.caption);
    for (const club of world.clubs.values()) {
      expect(texts).toContain(club.name);
      for (const label of club.labels.keys()) expect(texts).toContain(label);
    }
    for (const member of world.members.values()) if (member.name !== null) expect(texts).toContain(member.name);
    for (const account of world.accounts.values()) if (account.name !== null) expect(texts).toContain(account.name);
    for (const invitation of world.invitations.values()) {
      expect(texts).toContain(invitation.clubName);
      if (invitation.inviterName !== null) expect(texts).toContain(invitation.inviterName);
    }
    expect(world.invitations.size).toBeGreaterThan(0);
    expect([...world.clubs.values()].some((club) => club.labels.size > 0)).toBe(true);
  });

  it("finds a needle whole, inside a value when it is 6 characters or more, and a short one inside only when asked", () => {
    const needles = new Needles(["Ben", "Saturday People", "tok_" + "x".repeat(40)]);
    expect(needles.size).toBe(3);
    expect(needles.add("Ben").size).toBe(3);
    expect(needles.within("Ben", false)).toEqual(["Ben"]);
    expect(needles.within("Bento", false)).toEqual([]);
    expect(needles.within("Bento", true)).toEqual(["Ben"]);
    expect(needles.within("served Saturday People twice", false)).toEqual(["Saturday People"]);
    expect(needles.within(`a tok_${"x".repeat(40)} here`, false)).toEqual([`tok_${"x".repeat(40)}`]);
    expect(needles.within("Saturday Peopl", false)).toEqual([]);
  });

  it("finds a needle in any case and as JSON escapes it, and, with cuts, a value of 8 characters or more inside one and a run of 12 of one inside a longer value", () => {
    const caption = 'Ben said "go" at the pier';
    const plain = new Needles(["Saturday People", caption]);
    expect(plain.within("served saturday people", false)).toEqual(["Saturday People"]);
    expect(plain.within("SATURDAY PEOPLE", false)).toEqual(["Saturday People"]);
    // A body logged whole holds the caption's quotes escaped.
    expect(plain.within(JSON.stringify({ caption }), false)).toEqual([caption]);
    expect(plain.within("Saturday", false)).toEqual([]);
    const cut = new Needles(["Saturday People", caption], { cuts: true });
    expect(cut.size).toBe(2);
    expect(cut.within("Saturday", false)).toEqual(["Saturday People"]);
    expect(cut.within("saturday peopl", false)).toEqual(["Saturday People"]);
    expect(cut.within("at the pier", false)).toEqual([caption]);
    // Shorter than 8, a value could be any word of the log's own inside a sentence.
    expect(cut.within("Saturda", false)).toEqual([]);
    expect(cut.within("request", false)).toEqual([]);
    // A text cut short at both ends with other words around it, a run of 12 characters of it or more (the
    // round-3 review), but not a run of 11, which a word of the log's own could share with a text.
    const photo = new Needles(["Saturday People", "From Ben's photo"], { cuts: true });
    expect(photo.within("trouble: aturday Peopl", false)).toEqual(["Saturday People"]);
    expect(photo.within("caption=rom Ben's pho", false)).toEqual(["From Ben's photo"]);
    expect(photo.within("CAPTION=ROM BEN'S PHO", false)).toEqual(["From Ben's photo"]);
    expect(photo.within("trouble: aturday Peo", false)).toEqual([]);
    expect(photo.within("caption=m Ben's pho", false)).toEqual([]);
    // Without cuts, a text is found only whole.
    expect(new Needles(["From Ben's photo"]).within("caption=rom Ben's pho", false)).toEqual([]);
  });

  it("says whether a value holds a needle as `within` finds them, and stops at the first, so a body logged whole costs little against thousands of texts worded alike (the round-4 review)", () => {
    const short = new Needles(["Ben", "Saturday People"]);
    const photo = new Needles(["Saturday People", "From Ben's photo", 'Ben said "go" at the pier'], { cuts: true });
    const values = [
      "Ben",
      "Bento",
      "served saturday people",
      "Saturday",
      "trouble: aturday Peopl",
      "caption=m Ben's pho",
    ];
    values.push(JSON.stringify({ caption: 'Ben said "go" at the pier' }), "request", "");
    for (const value of values)
      for (const shortInside of [false, true])
        for (const needles of [short, photo])
          expect(needles.holds(value, shortInside), `${value} ${String(shortInside)}`).toBe(
            needles.within(value, shortInside).length > 0,
          );
    // The matrix's worlds word their texts alike ("The ferry at dawn" and a world's own mark), so a place
    // inside a body that holds one starts thousands of texts at once.
    const states = ["before the reveal", "on the day", "after the day", "in Memories"];
    const texts: string[] = [];
    for (let world = 0; world < 1000; world += 1) {
      const mark = ` ${world.toString(16).padStart(12, "0")}`;
      for (const text of ["Saturday People", "From Ben", "Ben's pick", "Cleo's pick"]) texts.push(text + mark);
      for (const state of states) texts.push(`The ferry at dawn${mark} ${state}`);
    }
    const alike = new Needles(texts, { cuts: true });
    const body = `${"x ".repeat(100)}${"from ben's pick the ferry at dawn ".repeat(30)}`;
    expect(alike.holds(body, false)).toBe(true);
    expect(alike.holds(`${"x ".repeat(100)}${"r".repeat(1000)}`, false)).toBe(false);
    const leaking = line({ msg: "sign-in keys unavailable", trouble: body });
    const alikeFacts = { ...facts, texts: alike, keptBack: new Needles(), secrets: new Needles() };
    expect(logProblems(leaking, alikeFacts)).toEqual([troubleNotWord, "text people wrote at $.trouble (T52)"]);
    // Every place's run looked up exactly, and a stop at the first: well under a millisecond each, where
    // collecting every text it holds takes tens of milliseconds and more.
    const started = performance.now();
    for (let time = 0; time < 20; time += 1) {
      alike.holds(body, false);
      logProblems(leaking, alikeFacts);
    }
    expect(performance.now() - started).toBeLessThan(100);
  });

  it("reads the request's id as the random value the API makes: a text shorter than 12 characters inside one its generator made is chance, a longer one or a run of 12 of one isn't, and any other id is refused (main's ci run 46581979738)", () => {
    const texts = new Needles(["Ana", "Brunch", "Elevenchars", "Pancakeparty", "Sunsetatthepier", "Saturday People"], {
      cuts: true,
    });
    // The ids the app's generator made while these lines were written, as the matrix records them.
    const made = new Set([
      "q2Zt0b9aXk1vR3mW",
      "q2ZbrUnchXk1vR3m",
      "BRUNCHq2Zt0b9aXk",
      "xxPancakepartyxx",
      "Sunsetatthepier1",
      "xxxxSUNSETATTHEP",
      "unsetatthepierxx",
      "xxnsetatthepiexx",
      "xxElevencharsxxx",
      "1234567890123456",
      "q2Zt0b9a-k1v_3mW",
      "q2ZanaXk1vR3mWq2",
    ]);
    const idFacts = { texts, keptBack: new Needles(), secrets: new Needles(), made };
    const withId = (reqId: unknown) =>
      JSON.stringify({ level: 30, time: 1_762_499_999_000, reqId, op: "getHome", status: 200, ms: 3, msg: "request" });
    // 16 random base64url characters can hold a text of 6 to 11 of that alphabet by chance: a text of 6 letters
    // inside one id in about 100 million, so inside one of a matrix run's million ids about once in 90 runs for
    // each such text (the schedule table's refused weekday, `sunday`, is one).
    expect(logProblems(withId("q2ZbrUnchXk1vR3m"), idFacts)).toEqual([]);
    expect(logProblems(withId("BRUNCHq2Zt0b9aXk"), idFacts)).toEqual([]);
    expect(logProblems(withId("xxElevencharsxxx"), idFacts)).toEqual([]);
    // The id's whole alphabet, `-` and `_` too; and a text shorter than 6, looked for only whole anywhere.
    expect(logProblems(withId("q2Zt0b9a-k1v_3mW"), idFacts)).toEqual([]);
    expect(logProblems(withId("q2ZanaXk1vR3mWq2"), idFacts)).toEqual([]);
    // Anywhere else in a line, the same text is looked for inside a value: under another key, or under an
    // id nested anywhere but the line's own `reqId`.
    expect(logProblems(line({ msg: "sign-in keys unavailable", trouble: "q2ZbrUnchXk1vR3m" }), idFacts)).toEqual([
      troubleNotWord,
      "text people wrote at $.trouble (T52)",
    ]);
    expect(
      logProblems(line({ msg: "request failed", err: { type: "X", reqId: "q2ZbrUnchXk1vR3m" } }), idFacts),
    ).toEqual([errNotShaped, "text people wrote at $.err.reqId (T52)"]);
    // A text of 12 characters or more inside the id, or a run of 12 of a longer one, which chance doesn't make
    // in an id, is still found there.
    const wrote = ["text people wrote at $.reqId (T52)"];
    expect(logProblems(withId("xxPancakepartyxx"), idFacts)).toEqual(wrote);
    expect(logProblems(withId("Sunsetatthepier1"), idFacts)).toEqual(wrote);
    expect(logProblems(withId("xxxxSUNSETATTHEP"), idFacts)).toEqual(wrote);
    expect(logProblems(withId("unsetatthepierxx"), idFacts)).toEqual(wrote);
    expect(logProblems(withId("xxnsetatthepiexx"), idFacts)).toEqual(wrote);
    // A text the id is, or one the id is part of.
    const whole = new Needles(["Q2Zt0b9aXk1vR3mW", "From q2Zt0b9aXk1vR3mWxyz"], { cuts: true });
    const wholeFacts = { texts: whole, keptBack: new Needles(), secrets: new Needles(), made };
    expect(logProblems(withId("q2Zt0b9aXk1vR3mW"), wholeFacts)).toEqual(wrote);
    expect(new Needles(["Q2Zt0b9aXk1vR3mW"]).holdsInRandom("q2Zt0b9aXk1vR3mW")).toBe(true);
    expect(new Needles(["From q2Zt0b9aXk1vR3mWxyz"], { cuts: true }).holdsInRandom("q2Zt0b9aXk1vR3mW")).toBe(true);
    expect(new Needles(["From q2Zt0b9aXk1vR3mWxyz"]).holdsInRandom("q2Zt0b9aXk1vR3mW")).toBe(false);
    // The values kept back and the tokens are looked for inside the id as inside any value, and whole: a
    // world's 16-digit post id has the id's form.
    expect(
      logProblems(withId("1234567890123456"), { ...idFacts, keptBack: new Needles(["1234567890123456"]) }),
    ).toEqual(["a value the world keeps back at $.reqId"]);
    expect(logProblems(withId("q2Zt0b9aXk1vR3mW"), { ...idFacts, secrets: new Needles(["q2Zt0b9aXk1vR3mW"]) })).toEqual(
      ["a request's or answer's token at $.reqId (T52)"],
    );
    expect(logProblems(withId("q2ZbrUnchXk1vR3m"), { ...idFacts, secrets: new Needles(["brUnch"]) })).toEqual([
      "a request's or answer's token at $.reqId (T52)",
    ]);
    expect(logProblems(withId("q2ZbrUnchXk1vR3m"), { ...idFacts, keptBack: new Needles(["brUnch"]) })).toEqual([
      "a value the world keeps back at $.reqId",
    ]);
    // An id of any other form is none the API makes (services/api/src/logging.ts requestId, which its own test
    // pins to this form), and is read as any other value.
    const unmade = "a request id the API doesn't make at $.reqId";
    for (const reqId of [
      "q2Zt0b9aXk1vR3m",
      "q2Zt0b9aXk1vR3mWx",
      "q2Zt0b9aXk1vR3m.",
      "",
      7,
      null,
      { id: "q" },
      ["q2Zt0b9aXk1vR3mW"],
      "q2Zt0b9a k1vR3mW",
    ])
      expect(logProblems(withId(reqId), idFacts), JSON.stringify(reqId)).toEqual([unmade]);
    expect(logProblems(withId("Brunch at 10 am!"), idFacts)).toEqual([unmade, "text people wrote at $.reqId (T52)"]);
    expect(logProblems(withId("Brunch"), idFacts)).toEqual([unmade, "text people wrote at $.reqId (T52)"]);
    // An id of the right form that the generator didn't make is one a binding or a line's own fields wrote
    // (`request.log.child({ reqId })`, `log.info({ reqId })`): refused, and read as any other value.
    const unmadeHere = "a request id the app's generator didn't make at $.reqId";
    expect(logProblems(withId("q2ZbrUnchXk1vR3m"), { ...idFacts, made: new Set() })).toEqual([unmadeHere, ...wrote]);
    expect(logProblems(withId("Q2Zt0b9aXk1vR3mw"), idFacts)).toEqual([unmadeHere]);
    // A line with no id, as the API's own lines outside a request are, has nothing to refuse.
    expect(logProblems(JSON.stringify({ level: 30, time: 1_762_499_999_000, msg: "listening" }), idFacts)).toEqual([
      "a value at $.msg that isn't one of the messages the API writes",
    ]);
  });

  it("refuses a line that writes a key twice in one object, at any depth and in any spelling, since JSON.parse keeps only the last value and the check would never read the earlier one (PR #173's review of e5ea2fe, P9)", async () => {
    // pino writes a logger's bindings before a line's own fields (lib/tools.js _asJson), so a binding is the
    // value JSON.parse drops when a line's field has its name: a child bound to a caption under `op` hides it.
    const written: string[] = [];
    const app = Fastify({
      logger: { level: "info", base: null, stream: { write: (out: string) => written.push(out) } },
    });
    await app.ready();
    app.log.child({ op: "Saturday People" }).info({ op: "getHealth" }, "request");
    await app.close();
    const [bound] = written;
    expect(bound).toContain('"op":"Saturday People"');
    expect(JSON.parse(String(bound))).toMatchObject({ op: "getHealth" });
    expect(logProblems(String(bound), facts)).toEqual(["a key written twice at $.op"]);

    const id = "q2Zt0b9aXk1vR3mW";
    const head = `{"level":30,"time":1762499999000,"reqId":"${id}"`;
    const refused: [string, string, string[]][] = [
      // services/api/src/logging.ts redactLine blanks a field named msg, and pino writes the message after it.
      [
        "a message after a field of its name",
        `${head},"msg":"[redacted]","msg":"request"}`,
        ["a key written twice at $.msg"],
      ],
      [
        "a key twice inside an error",
        `${head},"err":{"type":"Saturday People","type":"PostgresError"},"msg":"error"}`,
        ["a key written twice at $.err.type"],
      ],
      [
        "a key twice inside an array's object",
        `${head},"trouble":[{"code":"Saturday People","code":"unreachable"}],"msg":"sign-in keys unavailable"}`,
        ["a key written twice at $.trouble[0].code", troubleNotWord],
      ],
      [
        "a key twice, once as JSON escapes it",
        `${head},"op":"Saturday People","\\u006fp":"getHealth","msg":"request"}`,
        ["a key written twice at $.op"],
      ],
      [
        "a request's id written before the generator's",
        `{"level":30,"time":1762499999000,"reqId":"BRUNCHq2Zt0b9aXk","reqId":"${id}","msg":"request"}`,
        ["a key written twice at $.reqId"],
      ],
      [
        "a key twice around an object inside",
        `${head},"op":"Saturday People","err":{"type":"PostgresError"},"op":"getHealth","msg":"request"}`,
        ["a key written twice at $.op", notWith("request", "err")],
      ],
      [
        "a key twice in an array's second object",
        `${head},"trouble":[{"code":"a"},{"code":"Saturday People","code":"unreachable"}],"msg":"sign-in keys unavailable"}`,
        ["a key written twice at $.trouble[1].code", troubleNotWord],
      ],
      // PR #174's review of 9b5cddb, F1: a backslash escapes whatever follows it, and `]` ends a container as `}` does.
      [
        "a key twice after a string that ends in a backslash",
        `${head},"trouble":"x\\\\","op":"Saturday People","op":"getHealth","msg":"request"}`,
        ["a key written twice at $.op", notWith("request", "trouble"), troubleNotWord],
      ],
      [
        "a key twice after an array",
        `${head},"trouble":["unreachable"],"op":"Saturday People","op":"getHealth","msg":"request"}`,
        ["a key written twice at $.op", notWith("request", "trouble"), troubleNotWord],
      ],
      // PR #174's review of 91fc2a5, N1: an object inside an array inside an array.
      [
        "a key twice in an object inside an array inside an array",
        `${head},"trouble":[[{"a":1,"a":2}]],"msg":"sign-in keys unavailable"}`,
        ["a key written twice at $.trouble[0][0].a", troubleNotWord],
      ],
      // The fresh check of aede47f: the places of an array and of an array inside it, each counted.
      [
        "a key twice in an object at an inner array's second place, the inner array at the second place",
        `${head},"trouble":[[1],[2,{"a":1,"a":2}]],"msg":"sign-in keys unavailable"}`,
        ["a key written twice at $.trouble[1][1].a", troubleNotWord],
      ],
    ];
    for (const [what, planted, expected] of refused) expect(logProblems(planted, facts), what).toEqual(expected);

    // One key in sibling objects, an array's objects, or text that only looks like keys is no key written twice.
    // A line here that holds an object or array where the API writes a string, or an error of another shape, is
    // refused for that value's kind (LOG_KINDS), and one with a key its message's line never has, for that key
    // (LOG_LINES), and for nothing else.
    const once: [string, string, string[]][] = [
      [
        "one key in an array's objects",
        `${head},"trouble":[{"code":"a"},{"code":"b"}],"msg":"sign-in keys unavailable"}`,
        [troubleNotWord],
      ],
      [
        "one key at two depths",
        `${head},"err":{"type":"PostgresError","code":"57014"},"trouble":{"code":"x"},"msg":"error"}`,
        [notWith("error", "trouble"), troubleNotWord],
      ],
      [
        "keys inside a string, and one that ends in a backslash",
        `${head},"op":"getHealth","trouble":"\\"op\\":\\"x\\",\\"op\\":\\\\","msg":"request"}`,
        [notWith("request", "trouble"), troubleNotWord],
      ],
      // An escaped quote before a comma and a key's name: read as the string's end, `"op"` would look like a key.
      [
        "an escaped quote before a comma inside a string",
        `${head},"op":"getHealth","trouble":"\\",\\"op","msg":"request"}`,
        [notWith("request", "trouble"), troubleNotWord],
      ],
      [
        "an empty object and an empty array",
        `${head},"err":{},"trouble":[],"msg":"error"}`,
        [errNotShaped, notWith("error", "trouble"), troubleNotWord],
      ],
      [
        "a key in an object and in the object inside it",
        `${head},"op":"getHealth","err":{"op":"x"},"msg":"request"}`,
        [notWith("request", "err"), errNotShaped],
      ],
      [
        "a value spelled as a key of its object",
        `${head},"trouble":"op","op":"getHealth","msg":"request"}`,
        [notWith("request", "trouble"), troubleNotWord],
      ],
      [
        "one value twice in an array",
        `${head},"trouble":["unreachable","unreachable"],"msg":"sign-in keys unavailable"}`,
        [troubleNotWord],
      ],
    ];
    for (const [what, line, expected] of once) expect(logProblems(line, facts), what).toEqual(expected);
  });

  it("reads a key below a line's top level as it reads a value, and names the object that holds it (PR #174's review of 9b5cddb, F2)", () => {
    const [canary] = world.canaries.keys();
    const head = `{"level":30,"time":1762499999000,"reqId":"q2Zt0b9aXk1vR3mW"`;
    // A key holding a club's name, in an object and deeper inside an array's object.
    expect(logProblems(`${head},"trouble":{"Saturday People":1},"msg":"sign-in keys unavailable"}`, facts)).toEqual([
      troubleNotWord,
      "text people wrote in a key of $.trouble (T52)",
    ]);
    expect(
      logProblems(`${head},"err":{"type":"E","list":[{"x":{"Saturday People":true}}]},"msg":"error"}`, facts),
    ).toEqual([errNotShaped, "text people wrote in a key of $.err.list[0].x (T52)"]);
    // PR #174's review of 91fc2a5, S1: a key whose value is an object, a short text inside a longer key (which
    // a random id's reading, Needles.holdsInRandom, wouldn't find), and an object inside an array inside an array.
    const keyed: [string, string, string[]][] = [
      [
        "a key holding an object",
        `${head},"trouble":{"Saturday People":{"n":1}},"msg":"sign-in keys unavailable"}`,
        [troubleNotWord, "text people wrote in a key of $.trouble (T52)"],
      ],
      [
        "a caption of 8 characters inside a longer key",
        `${head},"trouble":{"seen From Ben today":1},"msg":"sign-in keys unavailable"}`,
        [troubleNotWord, "text people wrote in a key of $.trouble (T52)"],
      ],
      [
        "a key in an object inside an array inside an array",
        `${head},"trouble":[[{"Saturday People":1}]],"msg":"sign-in keys unavailable"}`,
        [troubleNotWord, "text people wrote in a key of $.trouble[0][0] (T52)"],
      ],
      // The fresh check of aede47f: a key whose value is an array, and an object in an array's second place.
      [
        "a key holding an array",
        `${head},"trouble":{"Saturday People":[1]},"msg":"sign-in keys unavailable"}`,
        [troubleNotWord, "text people wrote in a key of $.trouble (T52)"],
      ],
      [
        "a key in an array's second object",
        `${head},"trouble":[1,{"Saturday People":1}],"msg":"sign-in keys unavailable"}`,
        [troubleNotWord, "text people wrote in a key of $.trouble[1] (T52)"],
      ],
    ];
    for (const [what, planted, expected] of keyed) expect(logProblems(planted, facts), what).toEqual(expected);
    const cases: [string, string, RegExp][] = [
      [
        "a kept-back value",
        `${head},"trouble":{${JSON.stringify(`version ${String(canary)}`)}:1},"msg":"sign-in keys unavailable"}`,
        /^a value the world keeps back in a key of \$\.trouble$/,
      ],
      [
        "a request's token",
        `${head},"trouble":{"presented-token-of-forty-three-characters-xx":1},"msg":"sign-in keys unavailable"}`,
        /^a request's or answer's token in a key of \$\.trouble \(T52\)$/,
      ],
      [
        "a bearer token",
        `${head},"trouble":{"Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ4In0.c2ln":1},"msg":"sign-in keys unavailable"}`,
        /^a token in a key of \$\.trouble \(T52\)$/,
      ],
      [
        "a URL",
        `${head},"trouble":{"https://store.example/o":1},"msg":"sign-in keys unavailable"}`,
        /^a URL, storage path or provider host in a key of \$\.trouble: /,
      ],
    ];
    for (const [what, planted, expected] of cases) {
      const found = logProblems(planted, facts);
      expect(
        found.some((problem) => expected.test(problem)),
        `${what}: ${found.join("; ")}`,
      ).toBe(true);
    }
    // The error's own shape, as safeError writes it, holds no such key.
    expect(logProblems(`${head},"err":{"type":"PostgresError","code":"57014"},"msg":"error"}`, facts)).toEqual([]);
  });

  it("catches a caption, a name, a club's name, a kept-back value, a token, a URL, a key it doesn't write and a line that isn't JSON", () => {
    const [caption] = [...world.drops.values()].map((drop) => drop.caption).filter((text) => text !== null);
    const [canary] = world.canaries.keys();
    const cases: [string, string, RegExp][] = [
      ["a caption in a field", line({ msg: "request", op: String(caption) }), /text people wrote at \$\.op/],
      ["a caption inside a message", line({ msg: `served ${String(caption)} to Ben` }), /text people wrote at \$\.msg/],
      ["a name, whole", line({ msg: "Ben" }), /text people wrote/],
      ["a club's name", line({ msg: "Saturday People" }), /text people wrote/],
      // The round-2 review: a text cut short, or lower-cased.
      ["a club's name cut short", line({ msg: "request", trouble: "Saturday" }), /text people wrote at \$\.trouble/],
      ["a caption lower-cased", line({ msg: String(caption).toLowerCase() }), /text people wrote at \$\.msg/],
      // The round-3 review: a text cut short at both ends inside a longer value.
      [
        "a club's name cut short at both ends inside a message",
        line({ msg: "request", trouble: "refused at aturday Peop and more" }),
        /text people wrote at \$\.trouble/,
      ],
      ["a kept-back value", line({ msg: `version ${String(canary)}` }), /keeps back/],
      [
        "a request's token",
        line({ msg: "presented-token-of-forty-three-characters-xx" }),
        /a request's or answer's token/,
      ],
      [
        "a request's token inside a value",
        line({ msg: "refused presented-token-of-forty-three-characters-xx" }),
        /a request's or answer's token/,
      ],
      ["a bearer token", line({ msg: "Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ4In0.c2ln" }), /a token at/],
      ["a URL", line({ msg: "https://store.example/o" }), /a URL, storage path or provider host/],
      ["a storage path", line({ msg: "uploads/BenObjectKey" }), /a URL, storage path or provider host/],
      [
        "a key it doesn't write",
        line({ msg: "served", served: { home: "[redacted]" } }),
        /a key the API's log doesn't write: served/,
      ],
      ["a line that isn't JSON", "served the day", /isn't JSON/],
    ];
    for (const [what, planted, expected] of cases) {
      const found = logProblems(planted, facts);
      expect(
        found.some((problem) => expected.test(problem)),
        `${what}: ${found.join("; ")}`,
      ).toBe(true);
    }
  });
});
