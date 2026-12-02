/// <reference lib="esnext.temporal" />
// The leak scanner (TECH-DESIGN section 8; T10, T12, T14, T16; Q07): it checks every answer the
// privacy matrix produces, the author's included, against the contract and against the world the
// matrix built. Its facts about the world come from the world's rows, never from the authorization
// module it tests.
//
// It runs on every answer in every phase, not only on those before the reveal, as TECH-DESIGN
// section 8 asks: what opens at 7 AM is allowed by the phase (an opened card or day, a drop's own
// content version or link once its day has opened, to a viewer who may read it), so the same checks
// hold an answer before, during and after the day.
//
// Five checks, each named in its findings, all run on every answer, so a test can show that a check
// it plants against is the one that catches it:
// - shape: the status, its standard reason phrase, the headers and the body are what the operation
//   declares: Cache-Control on every answer with a body, Retry-After on a 429, the transport's
//   headers in their own forms (Connection, Transfer-Encoding, Fastify's own Keep-Alive, a Date that
//   is a real instant written as Node writes it and is the answer's time: inside the clock the
//   harness gives each answer, from the second it was asked less how far Node's cached Date may
//   lag, or from an earlier answer's Date if that is later, to the moment the answer came; a
//   Content-Length that is the body's, only JSON's Content-Type), an error with only its code's
//   fields, every 404 the neutral one (T14), no key the contract doesn't name at any depth (a
//   planted field), and every cursor in base64url as the server writes it (decoded and encoded
//   again, it is the same string), decoding to 12 bytes or more with no readable key among them:
//   not text from end to end (printable bytes, and the tab, newline and CR that JSON and lines put
//   between parts), and no run of 24 bytes of text, date, long number, id of the world or text
//   people wrote (the contract's Cursor: "never a readable key"), so a random handle goes out as
//   its own bytes, not as their text; nor, in the cursor's own text before it is decoded, a date
//   (`2026-11-06`, `2026_11_06` or `20261106T2000`, its T in either case), a run of 16 digits or an
//   id of the world (ownTextKey); nor, in the bytes it decodes to from its second, third or fourth
//   character (a key encoded behind a prefix, `c` or a handle of 22 characters, say: shiftedBytes),
//   a date of those forms, long number, id or text people wrote, a storage path or provider host,
//   or a value the world keeps back. An id is looked for whole and without its type tag, as its 22
//   characters or the 16 bytes they spell, in a cursor's own text and in its bytes (untaggedOf).
//   These checks catch a cursor's common readable forms; they can't prove it random. A key that
//   shows none of their marks passes, among others: one packed in binary; one in runs of text
//   shorter than 24 bytes among other bytes (a longer key split by a NUL, another control byte or a
//   non-ASCII byte); one written in base64url's own letters (`hidden_1_of_2_xx`, a count; a time in
//   milliseconds); one with a date in another writing than those above, in its own text or its
//   bytes: with no separator and no T after it (`20261106`), with its day or month first
//   (`06-11-2026`), or with a month or day of one digit (`2026-11-6`), or, in its bytes, with `/`,
//   `.` or a space between its parts (`2026/11/06`); one with an id written another way (as hex
//   text, say); and one encoded behind a prefix that is only text or a URL (`c` and
//   `offset=20&order=desc`, or `https://h.io/k`), which would fail random handles too often to look
//   for (shiftedBytes). A cursor is base64url as the server writes it as a whole, so a prefix of
//   text before a key's encoding gets it so only at some lengths (`c` before
//   `offset=20&order=desc` does; `v1` makes 29 characters, which no bytes encode to), and a cursor
//   that isn't is refused as such. The pager's row is to check its cursors, to hold its random
//   handles to 24 to 32 bytes, and to put a version tag inside the encoded bytes or in whole groups
//   of 4 characters (rows.ts);
// - whitelist: a caption card is exactly T10's list, as FQ74's answer reads it, and every object of a
//   schema an answer can hold before a day's reveal, opened or not, is exactly its list (BEFORE_REVEAL);
//   in an answer of BEFORE_REVEAL_OPERATIONS, no object of a schema off the list, or of none (this file's
//   own copies, so a contract change alone can't widen them: the outside audit's A14);
// - world: each of these an answer names is the world's and the viewer's to see:
//   - a card's drop, in an audience holding an active interval of the viewer, or the viewer's own
//     for an own card, with the drop's own author, caption and media class;
//   - each other drop reference (REFERENCES), in the form its schema gives it: the viewer's own,
//     from any interval of theirs (Your drops covers a club they've left); the viewer's own or in an
//     audience holding an active interval of theirs (a removal's receipt); in such an audience (a
//     hidden drop); or that and opened (reactions, favourites, comments, highlights, a day's cover),
//     and of its object's day, with the drop's own media class where it gives one; a reservation
//     with its own (the outside audit's B8);
//   - a day or a club (an Occurrence, a ClubRef, and the bare ids of BARE) only from a club the
//     viewer has an interval in, active or not; a ClubSummary only from one they are an active
//     member of, with their active interval;
//   - a person only from such a club, under the name members see, with the avatar version of their
//     account while both their interval and the viewer's are active and their account is (the
//     contract's Person; the outside audit's B8), and none once either interval has ended
//     (FQ75) or while the account is being deleted (spec 23), and never one who joined after the
//     viewer's last interval there ended (FQ75);
//   - an allowance that counts no more than the viewer's own drops in its day, photos and video links
//     alike, but those withdrawn before its reveal, and the viewer's reservations in it still live at
//     the answer's instant, with the limits of the viewer's own role in that day, the star's or anyone
//     else's (T17), and a day's ViewerDay from the viewer's own membership and the day's star (T15);
//   - a day link only to a closed day the viewer can read a drop in, its cover a photo;
//   - an account only as the viewer's own `Me`, with the id, name, avatar version, age confirmation and
//     version of the viewer's own row (spec 23: the only place an account id appears; none for a
//     caller with no session), and an invitation only as one the viewer accepted, with the club's name
//     and the inviter's name it holds (T7, T33);
//   - nothing opened before its day opens, and who reacted only for the drop's author while their
//     interval is active (FQ73);
// - keys: no key that names a URL, a token, a provider, dimensions, colours, a highlight or another
//   of T10's never-list, a count, a total, a hidden flag, a position, a preview or a time, in
//   snake_case or camelCase (neverKey), but inside what has opened, the viewer's own card, the viewer's
//   own highlight pointer and the keys served for a reason (SERVED_FOR_A_REASON);
// - values: text people wrote must be text the viewer may read (a person's name only if the viewer
//   may know the person, a roster label of a club they are in, or, of one they left, only from a
//   revision made before they left), as the world stored it, and is then served as written (T13
//   lets a caption hold a link, even another drop's), but a caption holding its own drop's
//   kept-back values (its post id, say: T13 refuses only its source URL at write) before that drop
//   opens to the viewer, its author included, as every kept-back value fails to its author until B3
//   serves an author their own (the author preview, T40's source details: below); in every other
//   value and header, no URL, storage path or provider host, and in the bytes a cursor decodes to no
//   storage path or provider host anywhere (from its first character, or from its second, third or
//   fourth: shiftedBytes), and, from its first, no URL in a run of text of 12 bytes or more,
//   whatever byte comes before each mark (LINK_MARKS, PATH_MARKS; a URL's marks, which random bytes
//   make now and then, only in such runs: URL_RUN; a URL in a shorter run among other bytes, such as
//   `s3://b/k`, passes, beyond what the scanner can see, like the short runs of text of the shape
//   check; the marks are literal, so an escaped or percent-encoded mark, a scheme not followed by
//   `//` (`mailto:`), a host with no scheme and no `www.` or `data:` before it (`//cdn.h.io/k`) and
//   the providers' other hosts aren't looked for, in a value, a header or a cursor, while `www.` and
//   `data:` are); in every other value, header
//   and decoded cursor, no value the world keeps back (a storage key, a content
//   version, a source's link or post id) but a drop's own once its day has opened to a viewer in its
//   audience, and no id of a drop, day, club, person, reservation, account or invitation the viewer may
//   not see, outside the positions the world check judges (an account's id is the viewer's `Me.id` and
//   nowhere else, their own included); and in every other string of the body, no text people
//   wrote that the viewer may not read, of 6 characters or more (an error's field, say). A header
//   holds no such text in a form the shape check allows.
//
// The facts are read from the world each answer was given in. A route that changes the world (a
// commit, a reservation, a leave or a block) is scanned against the world after its answer, by the
// slice that builds it: its row says how.
//
// Which drops a route may serve each role, in each state of the drop and phase of the day, is not
// the scanner's to judge: it knows the audience and the reveal, not T9's denials (a withdrawn, held
// or removed drop, a suspended or cancelled day, a suspended club, a deleting account, a block).
// Each route's row does that, for every drop id its answers hold (rows.ts).
//
// The answers TECH-DESIGN section 8 excepts, and the others that open at the reveal, are each
// allowed by the slice that first returns them, with its rule and its tests. Until then any URL,
// image, header or key of the never-list in them fails here:
// - the signed upload URL (spike S1's server part, api/b2-spike-uploads): an Upload's `signed_upload`,
//   only in createUpload's 201, only for the viewer's own upload, still pending and living at the
//   answer's instant in the world after it (a replay while pending; none once `complete` has moved it
//   on), as a write-only `PUT` to Storage's upload route for that upload's own object in `uploads`
//   (`https://<project>.supabase.co/storage/v1/object/upload/sign/uploads/<its object>?token=...`),
//   with exactly its declared Content-Type and `x-upsert: false`, good for a minute to a day from the
//   answer's instant. Its `url` is the one key of the never-list it may hold and the one value that
//   may name a URL, a storage path and that object's key, which the world keeps back everywhere else
//   (ownUploadUrls). An upload's id, in an Upload or an UploadStatus, is only ever the viewer's own;
//   anyone else's is an id the viewer may not see (T12, T14);
// - the invitation's preview to the person holding it, before they are in the club (B1, api/b1-accept):
//   a caller who presents a link's own token, in `previewInvitationWeb`, `previewInvitation` or
//   `acceptInvitation` (the context's `presented`, held to the SHA-256 the link's row keeps), may read
//   through it, while the link isn't revoked or replaced and its club isn't suspended (FQ59, FQ80):
//   signed out, the inviter's name alone, of a link nobody has used, before its expiry, whose candidate
//   is still open (T7); signed in, only when no other account accepted with the link and while the
//   candidate is on the club's open revision, the inviter's name, and, when the link is the account's
//   own or not yet expired, the club's name and that revision's names: its members' and its candidates'
//   labels (FQ47). The link's id is shown only in such an answer, as the link the caller presented: in
//   an acceptance only once it is the account's own. Nothing else of the club: no person's id, no
//   avatar, and no other revision's label (heldLink, Reader.texts);
// - the proposer's invitation link (B1, api/b1-propose): a link's id, in a revision's candidate
//   (CandidateInvitation), in createInvitation's answer (InvitationLink) and in revokeInvitation's
//   (RevokedInvitation), only to a viewer whose active interval proposed the link's candidate, whose
//   account is active and whose club isn't suspended, and only beside the candidate it is for (T14,
//   handoff 1); and createInvitation's `url`, only in its 201, only as `https://tadayo.app/i#` and
//   the token whose SHA-256 the link's row holds (T7, T52, FQ77). The matrix scans that one answer
//   before the world keeps the token back, and every later answer after, so a replay that carried
//   it would fail as any kept-back value does;
// - listClubs' invitations to the person who accepted one, before they are in the club: the club's
//   name and the inviter's name of an invitation bound to their account, read from the world's
//   invitations into their own text, and nothing else of that club (slice 8: Reader.texts);
// - the avatars' images (B1);
// - the author preview to its author, the media route's image and ETag after the reveal to the
//   drop's readers, and T40's source details to their resolver (B3);
// - the embed's provider and links after the reveal to the drop's readers, and the config's
//   provider switches (B7).

import { Buffer } from "node:buffer";
import { createHash } from "node:crypto";
import { STATUS_CODES } from "node:http";
import { ApiError, OPERATIONS, standardErrors, statusOf, type Operation } from "@tadayo/contracts";
import { isObject, resolve, type ContractOperation, type Json, type JsonObject } from "./operations.ts";

export interface Answer {
  status: number;
  /** The reason phrase, as Node gives it. */
  reason: string;
  /** Lower-case names, as Node gives them, in the order they came. */
  headers: Readonly<Record<string, string>>;
  body: string;
  /**
   * The Dates it may carry, in wall-clock milliseconds, from the harness that asked for it
   * (answerOf): no later than the moment it came, and no earlier than the app's last answer's Date,
   * nor than the start of the second it was asked in less how far Node's cached Date may lag. A
   * planted answer without them may carry a Date within DATE_SLACK_MS of the wall clock.
   */
  clock?: { earliest: number; latest: number };
}

export type Check = "shape" | "whitelist" | "world" | "keys" | "values";

export interface Finding {
  check: Check;
  at: string;
  what: string;
}

export type MediaClass = "photo" | "external_video";

export interface WorldDrop {
  /** The author's membership interval. */
  author: string;
  day: string;
  media: MediaClass;
  /** Its state: a withdrawal before its day's reveal releases its slot (spec 11, T18). */
  state: "active" | "held" | "withdrawn" | "removed";
  /** When it was withdrawn or removed, or null while it is neither. */
  endedAt: Temporal.Instant | null;
  /** Its caption now. */
  caption: string | null;
  /** The intervals in its audience that are still active. */
  audience: ReadonlySet<string>;
  /** The text of its comments that are still there. */
  comments: readonly string[];
}

export interface WorldDay {
  club: string;
  /** The star's membership interval. */
  star: string;
  /** Its date in the club's timezone, such as 2026-11-07. */
  localDate: string;
  revealAt: Temporal.Instant;
  closeAt: Temporal.Instant;
  /** When it started collecting: a member who joined after it joined later (T15). */
  collectingFrom: Temporal.Instant;
  /** What denies it, if anything (T9): suspended or cancelled. */
  status: "scheduled" | "suspended" | "cancelled";
}

export interface WorldMember {
  club: string;
  /** Whose interval it is: an account of the world's. */
  account: string;
  /** The name members see (FQ75: the name it ended with, once ended), or null while it has none. */
  name: string | null;
  joinedAt: Temporal.Instant;
  /** When it ended, or null while it is active. */
  leftAt: Temporal.Instant | null;
}

export interface WorldReservation {
  /** Whose slot it holds. */
  interval: string;
  day: string;
  media: MediaClass;
  state: "live" | "released" | "expired" | "consumed";
  /** When it lapses, if it is still live (T18). */
  expiresAt: Temporal.Instant;
  /** The holder's own drop that used it, once consumed (T20); null otherwise. */
  drop: string | null;
}

/** An upload, as its row says (spec 33): its owner's alone (T12). */
export interface WorldUpload {
  /** The account it belongs to. */
  owner: string;
  /** What it is for: a drop's photo, a replacement or an avatar (the contract's UploadPurpose). */
  purpose: string;
  /** The reservation a drop's photo is made under; null for any other purpose. */
  reservation: string | null;
  state: "pending" | "preparing" | "ready" | "held" | "rejected";
  /** Why it was rejected, once it was; null otherwise. */
  rejection: string | null;
  /** From then on it is answered as one nobody has. */
  expiresAt: Temporal.Instant;
  /** Its object in the bucket `uploads`, which only the signed upload URL may name. */
  objectKey: string;
  /** The type its owner declared, which the signed upload URL's Content-Type must be. */
  contentType: string;
  /** The size its owner declared, in bytes. */
  byteSize: number;
}

export interface WorldClub {
  name: string;
  /** When moderation suspended it, or null while it isn't (spec 22). */
  suspendedAt: Temporal.Instant | null;
  /**
   * The labels of its roster revisions' candidates, each with when the first revision holding it was
   * made: a member saw it from then, so someone who left before then never did (FQ75).
   */
  labels: ReadonlyMap<string, Temporal.Instant>;
}

/** An account, as its row says (spec 23): what `Me` shows its owner, and no one else. */
export interface WorldAccount {
  /** Its state: a deletion begun makes it `deleting` (spec 23, T27). */
  state: "active" | "deleting" | "deleted";
  /** When its deletion was asked for, or null while it hasn't been. */
  deletionRequestedAt: Temporal.Instant | null;
  /** The profile name now, or null while it has none. */
  name: string | null;
  /** The content version of its avatar, or null while it has none. */
  avatar: string | null;
  ageConfirmed: boolean;
  version: number;
}

/** An invitation, as its rows say: the link, the candidate it is for and the club that candidate is to join. */
export interface WorldInvitation {
  /** The account that accepted it with its own link (T7), or null while no one has. */
  boundTo: string | null;
  club: string;
  /** Its candidate has joined the club: it is a membership now, and listClubs no longer lists the invitation. */
  joined: boolean;
  /** What listClubs shows of it: the club's name, and the name members see of whoever proposed the person (FQ75). */
  clubName: string;
  inviterName: string | null;
  /** Its candidate, by id. */
  candidate: string;
  /** The membership interval that proposed its candidate: the only one its link is shown to (T14, handoff 1). */
  proposedBy: string;
  /** The SHA-256 of its token, in hex, as its row keeps it: the token itself is in no row (T52, FQ77). */
  tokenSha256: string;
  /** It was revoked, or a newer link replaced it: it names nothing to anyone holding it (FQ59). */
  dead: boolean;
  expiresAt: Temporal.Instant;
  /**
   * What the club's open revision shows the link's candidate, while that candidate is still open on it:
   * the names of its members who are still members and the labels of its candidates (FQ47). Null when
   * the candidate is on no open revision.
   */
  roster: readonly string[] | null;
}

export interface WorldFacts {
  drops: ReadonlyMap<string, WorldDrop>;
  days: ReadonlyMap<string, WorldDay>;
  /** Each membership interval, active or not. */
  members: ReadonlyMap<string, WorldMember>;
  clubs: ReadonlyMap<string, WorldClub>;
  /** Each reservation, in any state. */
  reservations: ReadonlyMap<string, WorldReservation>;
  /** Each upload of the world's people, in any state. */
  uploads: ReadonlyMap<string, WorldUpload>;
  /**
   * What the world keeps back, each with the drops whose media it is: a photo's content version and
   * a video's link and post id are their drop's; storage keys, and the versions and links of uploads
   * and sources no drop holds, are no drop's. An avatar's version isn't kept back: it is part of a
   * person's display identity, shown before the reveal (FQ74, ADR-031).
   */
  canaries: ReadonlyMap<string, readonly string[]>;
  /** Each account of the world, by id. */
  accounts: ReadonlyMap<string, WorldAccount>;
  /** Each invitation of the world, by id. */
  invitations: ReadonlyMap<string, WorldInvitation>;
}

export interface Viewer {
  /** The viewer's account, which a caller without a session has none of. */
  account: string | null;
  /** The viewer's membership intervals, active or not; none for a caller without a session. */
  intervals: ReadonlySet<string>;
  /** Text that is the viewer's own: their profile's name, and the names they gave the people they blocked. */
  texts: ReadonlySet<string>;
}

export interface ScanContext {
  document: JsonObject;
  operation: ContractOperation;
  /** Whether the operation's row is the skeleton's NONE (rows.ts). */
  skeleton: boolean;
  viewer: Viewer;
  world: WorldFacts;
  /** The server's time of the answer, the cell's instant. */
  now: Temporal.Instant;
  /** The invitation token the request presented in its body, if it did (T7): what a link's holder holds. */
  presented?: string;
}

const NEUTRAL_BODY = '{"code":"NOT_FOUND"}';
const NO_STORE = "private, no-store";

const JSON_TYPE = "application/json; charset=utf-8";

/**
 * The transport's headers, which any answer may carry, each with the form its value must have.
 * Content-Type, Content-Length, Cache-Control and a 429's Retry-After are checked apart. Keep-Alive
 * is Node's for Fastify's own keepAliveTimeout, 72 seconds, which the API keeps
 * (services/api/src/app.test.ts pins it), so its value carries nothing; Connection is one of Node's
 * two, which the harness holds to the neutral answer's for every id; and a Date must also be the
 * answer's own time (transportProblem).
 */
export const TRANSPORT: Readonly<Record<string, RegExp>> = {
  date: /^(Mon|Tue|Wed|Thu|Fri|Sat|Sun), [0-3][0-9] (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) [0-9]{4} [0-2][0-9]:[0-5][0-9]:[0-5][0-9] GMT$/,
  connection: /^(keep-alive|close)$/,
  "keep-alive": /^timeout=72$/,
  "transfer-encoding": /^chunked$/,
};

/** How far a planted answer's Date may be from the wall clock, with no clock of its own (Answer). */
const DATE_SLACK_MS = 30_000;

/** Whether `value` is the form the transport's header `name` must have (TRANSPORT). */
export function transportForm(name: string, value: string): boolean {
  return TRANSPORT[name]?.test(value) ?? false;
}

/**
 * How the transport's header `name` breaks its rule, or undefined when it keeps it: its form, and for
 * a Date, a real instant written exactly as Node writes it (its weekday that day's, no day 36 or hour
 * 29), inside the answer's clock (Answer). Node writes the wall clock, which the fake clock never
 * moves, and never sets it back, so any other Date carries something (a hidden instant, an existence
 * bit).
 */
export function transportProblem(name: string, value: string, clock?: Answer["clock"]): string | undefined {
  if (!transportForm(name, value)) return "a transport header whose value isn't its form";
  if (name !== "date") return undefined;
  const at = Date.parse(value);
  if (!Number.isFinite(at) || new Date(at).toUTCString() !== value)
    return "a Date that isn't a real instant written as Node writes it";
  const now = Date.now();
  const { earliest, latest } = clock ?? { earliest: now - DATE_SLACK_MS, latest: now + DATE_SLACK_MS };
  if (at < earliest || at > latest) return "a Date that isn't the time of the answer: Node writes the clock's own";
  return undefined;
}

/** T10's list for a caption card, with the two ids FQ74's answer keeps; `caption` is optional. */
const CAPTION_CARD = { required: ["view", "id", "author", "media_class"], optional: ["caption"] };
const CARD_AUTHOR = { required: ["membership_id", "display_name"], optional: ["avatar_version"] };
const MEDIA_CLASSES = new Set(["photo", "external_video"]);

/**
 * The operations whose answers can hold a day or a drop before its reveal (T10; the outside audit's A14):
 * a day, Home, a drop's detail, the author's own day and drops and what each add, edit, removal,
 * highlight, hide and reservation answers, the clubs and members, which hold a club's open and next day,
 * and the author's own preview of a drop (T11, built by B3). In their answers that succeed, every object
 * is of a schema BEFORE_REVEAL names.
 */
export const BEFORE_REVEAL_OPERATIONS: ReadonlySet<string> = new Set([
  "getOccurrence",
  "getHome",
  "getDrop",
  "getOwnDay",
  "listMyDrops",
  "createDrop",
  "updateDrop",
  "removeDrop",
  "setHighlight",
  "hideDrop",
  "createReservation",
  "releaseReservation",
  "listClubs",
  "getClub",
  "createClub",
  "listMembers",
  "getAuthorPreview",
]);

export interface KeyList {
  readonly required: readonly string[];
  readonly optional: readonly string[];
}

/**
 * T10's lists for every object an answer of BEFORE_REVEAL_OPERATIONS can hold, by its schema: this file's
 * own copy, so a key the contract and a route add together still fails here (the outside audit's A14).
 * The scan holds each object of these schemas to its list exactly, in every answer and phase. What has
 * opened is on it too (a revealed card and its media, reactions and reply, a highlight, a day link): it
 * sits in the same answers as a day still to open (Home's `next` and recent days, the revealed day's
 * `add_target`), and the key check doesn't look inside what has opened, so only a list stops a key there
 * that counts or flags the day still hidden (the round-2 review). A test reads the contract: these are
 * every object schema those answers reach, and each list is its schema's keys today.
 */
export const BEFORE_REVEAL: Readonly<Record<string, KeyList>> = {
  Allowance: {
    required: [
      "added",
      "reserved",
      "limit",
      "photo_added",
      "photo_reserved",
      "photo_limit",
      "external_added",
      "external_reserved",
      "external_limit",
      "is_star",
    ],
    optional: [],
  },
  Candidate: { required: ["id", "name", "proposed_by"], optional: ["invitation"] },
  CandidateInvitation: { required: ["id", "state", "expires_at"], optional: [] },
  ClubDetail: { required: ["server_now", "club", "roster_version", "can_propose"], optional: ["open_revision_id"] },
  ClubList: { required: ["server_now", "clubs", "invitations"], optional: [] },
  ClubRef: { required: ["id", "name", "timezone", "my_membership_id"], optional: [] },
  ClubSummary: {
    required: ["id", "name", "timezone", "my_membership_id", "state", "member_count"],
    optional: ["open_day", "next_day"],
  },
  // A closed day, among Home's recent days (the round-2 review).
  DayLink: { required: ["occurrence"], optional: ["cover_drop_id"] },
  DropCaption: CAPTION_CARD,
  DropDetail: { required: ["server_now", "occurrence", "club", "drop"], optional: [] },
  DropOwn: {
    required: ["view", "id", "author", "media_class", "highlight", "state", "version"],
    optional: ["caption"],
  },
  DropRevealed: {
    required: ["view", "id", "author", "media_class", "highlight", "reactions", "viewer_favourite"],
    optional: ["caption", "photo", "video", "viewer_reaction"],
  },
  DropReceipt: {
    required: ["drop_id", "occurrence", "media_class", "state", "version", "allowance", "highlight"],
    optional: [],
  },
  DropVersion: { required: ["drop_id", "state", "version"], optional: [] },
  // The author's own preview of their link, to its author alone (T11, T40): built by B3.
  ExternalVideoPreview: { required: ["provider", "original_url"], optional: [] },
  HiddenDrop: { required: ["drop_id", "hidden"], optional: [] },
  HighlightEntry: { required: ["drop_id", "author", "star_pick"], optional: [] },
  HighlightPointer: { required: ["version"], optional: ["drop_id"] },
  HomeAwaitingActivation: { required: ["mode", "server_now", "club", "club_today"], optional: [] },
  // Home's open day: opened, but its `next` is the club's next day, still collecting.
  HomeDay: { required: ["mode", "server_now", "club", "club_today", "day", "recent_days"], optional: ["next"] },
  HomeNoDays: { required: ["mode", "server_now", "club", "club_today"], optional: ["recent_days"] },
  HomePaused: { required: ["mode", "server_now", "club", "club_today", "recent_days"], optional: [] },
  HomeUnavailable: { required: ["mode", "server_now", "club", "club_today"], optional: [] },
  HomeWaiting: { required: ["mode", "server_now", "club", "club_today", "next", "recent_days"], optional: [] },
  Member: { required: ["person", "position", "next_up"], optional: ["cover", "next_day"] },
  Members: { required: ["server_now", "club", "members"], optional: ["open_revision"] },
  MyInvitation: { required: ["invitation_id", "club_name", "inviter_name", "state"], optional: [] },
  Occurrence: { required: ["id", "club_id", "star", "local_date", "reveal_at", "close_at", "phase"], optional: [] },
  OwnContribution: {
    required: ["drop_id", "club", "occurrence", "media_class", "state", "version"],
    optional: ["caption"],
  },
  OwnContributionPage: { required: ["items"], optional: ["next_cursor"] },
  OwnDay: { required: ["server_now", "occurrence", "club", "allowance", "highlight", "drops"], optional: [] },
  Person: CARD_AUTHOR,
  ReactionSummary: { required: ["reaction"], optional: ["people"] },
  ReleasedReservation: { required: ["id", "state"], optional: ["drop_id", "allowance"] },
  RemovedDrop: { required: ["drop_id", "state"], optional: ["allowance", "highlight"] },
  ReplyPreview: { required: ["comment_id", "author", "media_version"], optional: [] },
  Reservation: { required: ["id", "occurrence_id", "media_class", "expires_at", "allowance"], optional: [] },
  // The opened day: its `add_target` is the star's next day, still collecting.
  RevealedDay: {
    required: ["stage", "server_now", "occurrence", "club", "viewer", "drops", "highlights"],
    optional: ["add_target", "next_cursor"],
  },
  RevealedDayDrop: {
    required: ["view", "id", "author", "media_class", "highlight", "reactions", "viewer_favourite", "section"],
    optional: ["caption", "photo", "video", "viewer_reaction", "reply_preview"],
  },
  RevealedPhoto: { required: ["width", "height", "media_version"], optional: [] },
  RevealedVideo: { required: ["provider"], optional: [] },
  RosterRevision: {
    required: ["id", "version", "club", "state", "proposed_by", "members", "candidates", "my_decision"],
    optional: ["superseded_by"],
  },
  UnavailableDay: { required: ["stage", "server_now", "occurrence", "club", "viewer"], optional: [] },
  UpcomingDay: {
    required: ["stage", "server_now", "occurrence", "club", "viewer", "drops"],
    optional: ["add_target", "next_cursor"],
  },
  ViewerDay: { required: ["is_star", "joined_later"], optional: [] },
};

/**
 * T10's never-list as `main` held it before the outside audit's A14: a word of the list between
 * underscores or a key's ends, in any case (`thumbnail_url`, `URLs`, `media_URLs`, `waveForm`). neverKey
 * names every key this names, and more.
 */
const NEVER_KEY = new RegExp(
  "(^|_)(url|uri|href|src|link|token|thumbnail|thumb|poster|blur|blurhash|hash|colour|color|width|height|" +
    "dimension|aspect|ratio|embed|html|source|provider|alt|exif|captured|capture|duration|size|bytes|highlight|" +
    "title|waveform|original|media_version)s?(_|$)",
  "i",
);

/**
 * T10's never-list and the ways to reach media, as words of a key, each also in its plural; the outside
 * audit's additions (A14): a count, a total, a number, whether there is any, a hidden flag, a position, a
 * preview and a time; and the plain spellings of T10's and T15's own lists the round-2 review found passing:
 * a provider's post or video id, a date taken, a length, a width and height as `w` and `h`, dimensions as
 * `dims`, a MIME type, and what is remaining, missing, empty or left of a day's slots; and their one-word
 * spellings the round-3 review found passing (`mimetype`, `postid`, `videoid`, `datetaken`, `emptyslots`).
 */
const NEVER_WORDS = new Set(
  [
    "url",
    "uri",
    "href",
    "src",
    "link",
    "token",
    "thumbnail",
    "thumb",
    "poster",
    "blur",
    "blurhash",
    "hash",
    "colour",
    "color",
    "width",
    "height",
    "dimension",
    "aspect",
    "ratio",
    "embed",
    "html",
    "source",
    "provider",
    "alt",
    "exif",
    "captured",
    "capture",
    "duration",
    "size",
    "bytes",
    "highlight",
    "title",
    "waveform",
    "original",
    "count",
    "total",
    "n",
    "num",
    "number",
    "has",
    "any",
    "hidden",
    "position",
    "preview",
    "time",
    "timestamp",
    "created",
    "updated",
    "post",
    "video",
    "taken",
    "length",
    "w",
    "h",
    "dims",
    "mime",
    "remaining",
    "missing",
    "empty",
    "slotsleft",
    "mimetype",
    "postid",
    "videoid",
    "datetaken",
    "emptyslot",
  ].flatMap((word) => [word, `${word}s`]),
);

/**
 * A never-word no plain word starts with, caught at a word's start too, alone or joined to the next word:
 * `highlighted`, `highlighting`, `highLighted`, `high_lighted`.
 */
const NEVER_STARTS = /^highlight/;

/**
 * Media words and counts no plain word ends with, caught at a word's end too: `filesize`, `imageurl`,
 * `thumbhash`, `dropcount`, and the round-4 review's `dominantcolor` and `slotsremaining`; but the plain
 * words that do (PLAIN_WORDS).
 */
const NEVER_ENDINGS =
  /(url|uri|src|size|hash|thumb|thumbnail|width|height|count|total|color|colour|remaining|missing|duration|preview|timestamp|dimension|waveform|highlight)s?$/;
const PLAIN_WORDS = new Set(["account", "accounts"]);

/**
 * Short words that make one word with a never-word before them (the round-4 review): `providerid`,
 * `createdat`, `durationms`, `alttext`, `embedhtml`, `exifdata`, `posterframe`.
 */
const NEVER_TAILS = new Set(["id", "ids", "at", "on", "ms", "text", "html", "data", "frame", "frames"]);

/**
 * Whether one word of a key is two run together (the round-4 review: `aspectratio`, `haspreview`,
 * `ishighlight`, `sourceid`): a never-word of 3 letters or more and then a never-word of 3 letters or more,
 * a highlight or a NEVER_TAILS word; or `is` and then a never-word of 3 letters or more or a highlight. A
 * shorter never-word (`w`, `h`, `n`) could start or end any plain word.
 */
function joinedNever(word: string): boolean {
  for (let at = 2; at + 2 <= word.length; at += 1) {
    const head = word.slice(0, at);
    const tail = word.slice(at);
    const named = tail.length >= 3 && (NEVER_WORDS.has(tail) || NEVER_STARTS.test(tail));
    if (head === "is" && named) return true;
    if (head.length >= 3 && NEVER_WORDS.has(head) && (named || NEVER_TAILS.has(tail))) return true;
  }
  return false;
}

/**
 * A key's words: split at `_`, `-` and a space, before a capital that follows a lower-case letter or a
 * digit, before the last capital of a run that a lower-case letter follows (but an acronym's plural `s`,
 * which stays with it), and between letters and digits; lower-cased. `thumbnailUrl` is thumbnail and
 * url, `posterURL` poster and url, `photoURLs` photo and urls, `HTMLBody` html and body, `url2x` url,
 * 2 and x.
 */
export function keyWords(key: string): string[] {
  return key
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .replace(/([A-Z]{2,})s(?![a-z])/g, "$1S")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .replace(/([A-Za-z])([0-9])/g, "$1_$2")
    .replace(/([0-9])([A-Za-z])/g, "$1_$2")
    .toLowerCase()
    .split(/[_\- ]+/)
    .filter((word) => word !== "");
}

/**
 * Whether a key names one of T10's never-list, a way to reach media, a count, a total, a number, whether
 * there is any, a hidden flag, a position, a size, a preview or a time (a last word `at` or `on`:
 * `committed_at`, `addedOn`), in snake_case or camelCase, as one word or two (`waveForm`, `highLight`,
 * `slots_left`), or starts a word with a highlight (NEVER_STARTS), runs two together in one word
 * (`providerid`, `haspreview`: joinedNever) or ends one with a media word or a count (NEVER_ENDINGS); and
 * every key `main`'s list named (NEVER_KEY).
 */
export function neverKey(key: string): boolean {
  if (NEVER_KEY.test(key)) return true;
  const words = keyWords(key);
  const last = words.at(-1);
  if (words.length > 1 && (last === "at" || last === "on")) return true;
  if (/_media_versions?_/.test(`_${words.join("_")}_`)) return true;
  return words.some(
    (word, index) =>
      NEVER_WORDS.has(word) ||
      NEVER_WORDS.has(`${word}${words[index + 1] ?? ""}`) ||
      NEVER_STARTS.test(word) ||
      NEVER_STARTS.test(`${word}${words[index + 1] ?? ""}`) ||
      joinedNever(word) ||
      (NEVER_ENDINGS.test(word) && !PLAIN_WORDS.has(word)),
  );
}

/**
 * The keys the contract serves for a reason that neverKey names, by schema: the server's own times of a
 * day (T1), when a reservation, an invitation's link, an upload, its signed URL or a resolved source
 * lapses (T7, T12, T18, T40), when a membership ended, a device registered or a deletion was asked
 * (spec 23), a club's count of members and a member's place in its order (book p24), a hide's own flag
 * and whether push shows a text's preview (spec 18). Every other key neverKey names fails, outside what
 * has opened and the viewer's own card; a test holds this list to the contract's answers.
 */
export const SERVED_FOR_A_REASON: Readonly<Record<string, readonly string[]>> = {
  Occurrence: ["reveal_at", "close_at"],
  Reservation: ["expires_at"],
  CandidateInvitation: ["expires_at"],
  InvitationLink: ["expires_at"],
  InvitationOpen: ["expires_at"],
  InvitationChanged: ["expires_at"],
  SignedUpload: ["expires_at"],
  Upload: ["expires_at"],
  UploadStatus: ["expires_at"],
  Source: ["expires_at"],
  LeftClub: ["left_at"],
  DeviceRegistration: ["registered_at"],
  AccountDeletion: ["requested_at"],
  ClubSummary: ["member_count"],
  Member: ["position"],
  HiddenDrop: ["hidden"],
  NotificationPreferences: ["text_previews"],
};

/** A value that is a URL, a storage path or a provider's host. */
export const NEVER_VALUE = [
  /[a-z][a-z0-9+.-]*:\/\//i,
  /(^|[^a-z0-9])www\./i,
  /(^|[^a-z0-9])data:/i,
  /(^|[^a-z0-9])(uploads|renditions)\//i,
  /(tiktok|instagram)\.com/i,
];

/**
 * NEVER_VALUE's marks as the scanner looks for them in the bytes a cursor decodes to, where the byte
 * before a mark may be the last of another field, a letter or a digit about one time in four (62 of
 * 256 byte values): so no byte is asked for before `www.`, `data:` or a storage path. A URL's marks
 * (a scheme, `www.`, `data:`), which random bytes make now and then, are looked for in a cursor's
 * runs of text of 12 bytes or more (URL_RUN).
 */
/** A proposer's link as createInvitation answers it: the web page, and the token in the fragment (T52). */
const LINK_URL = /^https:\/\/tadayo\.app\/i#([A-Za-z0-9_-]{43})$/;
/**
 * A signed upload URL as the API's Storage client builds it (services/api/src/media/storage.ts): a project's
 * own host, Storage's upload route for one object in `uploads`, and the signed token, percent-encoded.
 */
const UPLOAD_URL =
  /^https:\/\/[a-z]{20}\.supabase\.co\/storage\/v1\/object\/upload\/sign\/uploads\/([A-Za-z0-9_-]{32})\?token=([A-Za-z0-9._~%-]{1,2048})$/;
/** How long a signed upload URL may be good for: a minute to a day (storage.ts's SIGNED_LIFETIME). */
const UPLOAD_LIFETIME = { least: 60, most: 86_400 } as const;

/** Whether `expires`, an instant the API gave in whole seconds, is `end` given so: `end` rounded down. */
function endsWith(expires: Temporal.Instant, end: Temporal.Instant): boolean {
  return expires.equals(end.round({ smallestUnit: "second", roundingMode: "floor" }));
}

/** `text` as an instant, or undefined when it isn't one. */
function instantOf(text: string): Temporal.Instant | undefined {
  try {
    return Temporal.Instant.from(text);
  } catch {
    return undefined;
  }
}

/** Headers as one string, whatever the order of their names, to compare them exactly. */
function canonicalHeaders(headers: Readonly<Record<string, unknown>>): string {
  return JSON.stringify(Object.entries(headers).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));
}
const LINK_MARKS = [/[a-z][a-z0-9+.-]*:\/\//i, /www\./i, /data:/i];

/**
 * A storage path's and a provider host's marks in a cursor's bytes, looked for in all of them, since
 * random bytes don't make them at the matrix's scale: `uploads/` turns up in 384 random bytes about
 * once in 380 trillion handles, the others less often.
 */
const PATH_MARKS = [/(uploads|renditions)\//i, /(tiktok|instagram)\.com/i];

/** The schemas whose values are text people wrote. */
const PEOPLE_TEXT = new Set(["Caption", "CommentText", "DisplayName", "ClubName", "CandidateLabel"]);

/**
 * The fewest bytes a cursor decodes to: 12, the length of the contract's own example cursor
 * (listMemories' `q8ZrT2vLm5XcW0nB`), the shortest random handle the contract shows, and less than
 * any sealed value's nonce and tag. Fewer bytes are a key too short to be either (the contract's
 * Cursor).
 */
const CURSOR_BYTES = 12;

/**
 * A run of text in a cursor that is readable: 24 bytes or more, each printable or the tab, newline
 * or CR that JSON and lines of key=value put between parts, so random bytes never make one at the
 * matrix's scale. Random bytes are text 98 times in 256: a place in them starts a run of 24 with a
 * chance of about 1e-10, and one of 16 with about 2e-7, so 32 random bytes hold a run of 24 about
 * once in 1.7 billion, and one of 16 about once in 430,000, which the sealed cursors of every paged
 * answer in a run would meet. Runs of text shorter than 24 bytes among other bytes, with no date,
 * long number, id, text people wrote, value the world keeps back, storage path or provider host in
 * them, and no URL in those of 12 bytes or more (URL_RUN), pass, like a key packed in binary, and so does a longer key split by a
 * NUL, another control byte or a non-ASCII byte among them: the pager's row judges all of these.
 */
const READABLE_TEXT = /[\t\n\r\x20-\x7e]{24,}/;

/** A cursor whose bytes are all text, READABLE_TEXT's bytes: a readable key, whatever it holds. */
const ALL_TEXT = /^[\t\n\r\x20-\x7e]+$/;

/**
 * A date in a cursor's own text, before it is decoded, in this century: `2026-11-06` or
 * `2026_11_06` (base64url's two separators), or `20261106T2000` (or `t2000`) without them. Random
 * base64url text makes one about once in 100 billion handles of 32 bytes. A date with no separator
 * and no T after it, `20261106`, it would make about once in 100 million, too often to fail; one with
 * its day or month first (`06-11-2026`), which it makes about as rarely as these, isn't looked for,
 * nor is one with a month or day of one digit (`2026-11-6`), which it makes about once in 170 million
 * handles of 32 bytes (245 million of 24), too often to fail. No form is looked for that has a `/`,
 * a `.` or a space: base64url has none of them, so a cursor holding one is refused as not base64url.
 */
const OWN_DATE = /20[0-9]{2}([-_][01][0-9][-_][0-3][0-9]|[01][0-9][0-3][0-9][Tt][0-9]{4})/;

/**
 * A date as a key's bytes spell it: `2026-11-06` or `2026_11_06`, or `20261106T2000` (its T either
 * case). Random bytes make one about once in 130 trillion handles of 32 bytes (and once in 8
 * trillion of 384), so no digit's range is asked for beyond the form's own. A date in another writing
 * (`2026/11/06`, `2026.11.06`, `2026 11 06`, `2026-11-6`, `06-11-2026`, `20261106`) isn't looked for.
 */
const BYTES_DATE = /[0-9]{4}[-_][0-9]{2}[-_][0-9]{2}|[0-9]{8}[Tt][0-9]{4}/;

/**
 * A run of 16 digits or more in a cursor's own text: a time to the microsecond, such as a commit time
 * (`1793995200000000`). Random base64url text makes one about once in 330 billion handles of 32
 * bytes; a shorter run, such as a time in milliseconds, it makes too often to fail (a run of 13 about
 * once in a billion). A handle written as hex text, not as its bytes, makes one often (about once in
 * 140 of 24 bytes): a random handle goes out as its bytes in base64url (the contract's Cursor).
 */
const OWN_NUMBER = /[0-9]{16,}/;

/**
 * A run of text in a cursor's bytes long enough to read a URL in: 12 bytes or more, where the
 * scanner looks for a URL's marks (LINK_MARKS). Random bytes hold a letter and `://` about once in
 * 3.7 million handles of 24 bytes and once in 2.7 million of 32, which the matrix's runs would meet;
 * inside a run of text of 12 bytes or more, about once in 2 billion and once in 1.2 billion, and
 * `www.` about once in 15 billion and once in 9 billion. A URL in a shorter run among other bytes,
 * such as `s3://b/k`, passes, as the scanner's header says.
 * A storage path's or a provider host's marks (PATH_MARKS), which random bytes don't make, are
 * looked for in all of a cursor's bytes.
 */
const URL_RUN = /[\t\n\r\x20-\x7e]{12,}/g;

/** Text people wrote this short isn't looked for inside other values, where it could occur by chance. */
const SHORTEST_TEXT = 6;

/**
 * The ids of days and clubs outside Occurrence, ClubRef and ClubSummary objects, by the schema that
 * holds them and its field (a string, or a list of them): each must be the world's, and of a club
 * the viewer has an interval in.
 */
const BARE: Readonly<Record<string, readonly { field: string; kind: "day" | "club" }[]>> = {
  Reservation: [{ field: "occurrence_id", kind: "day" }],
  LeftClub: [{ field: "club_id", kind: "club" }],
  BlockResult: [{ field: "left_club_ids", kind: "club" }],
};

/** The fields each error code carries beside `code` (errors.ts), this file's own copy: no others. */
const ERROR_FIELDS: Readonly<Record<string, readonly string[]>> = {
  INVALID_REQUEST: ["field"],
  OCCURRENCE_CLOSED: ["target", "next_target"],
  QUOTA_FULL: ["target", "allowance", "next_target"],
  EXTERNAL_LIMIT: ["target", "allowance", "next_target"],
  PHOTO_LIMIT: ["target", "allowance", "next_target"],
  VERSION_CONFLICT: ["current_version"],
  MEMBERSHIP_CHANGED: ["target", "current_id"],
  ROSTER_CHANGED: ["current_id"],
  DUPLICATE_DROP: ["existing_drop_id"],
  RATE_LIMITED: ["retry_after_seconds"],
};

/**
 * The drop references outside cards, by the schema that holds them and its field, each with whose
 * the drop must be, from the schema's own description: the viewer's own, from any interval of
 * theirs; the viewer's own or in an audience holding an active interval of theirs (a removal's
 * receipt: an author may withdraw after leaving); in such an audience; or that, and opened.
 */
const REFERENCES: Readonly<Record<string, { field: string; form: "own" | "readable" | "audience" | "opened" }>> = {
  OwnContribution: { field: "drop_id", form: "own" },
  DropReceipt: { field: "drop_id", form: "own" },
  DropVersion: { field: "drop_id", form: "own" },
  ReleasedReservation: { field: "drop_id", form: "own" },
  HighlightPointer: { field: "drop_id", form: "own" },
  Error: { field: "existing_drop_id", form: "own" },
  RemovedDrop: { field: "drop_id", form: "readable" },
  HiddenDrop: { field: "drop_id", form: "audience" },
  ReactionState: { field: "drop_id", form: "opened" },
  FavouriteState: { field: "drop_id", form: "opened" },
  CommentReceipt: { field: "drop_id", form: "opened" },
  ThreadNotifications: { field: "drop_id", form: "opened" },
  HighlightEntry: { field: "drop_id", form: "opened" },
  DayLink: { field: "cover_drop_id", form: "opened" },
};

function contractOperation(id: string): Operation {
  const operation = OPERATIONS.find((candidate) => candidate.id === id);
  if (!operation) throw new Error(`the contract has no operation ${id}`);
  return operation;
}

const before = (one: Temporal.Instant, other: Temporal.Instant) => Temporal.Instant.compare(one, other) < 0;

/** What the viewer may see of the world, from its rows and the cell's instant. */
interface Reader {
  /** The clubs the viewer has an interval in, active or not. */
  clubs: ReadonlySet<string>;
  /** The clubs the viewer has an active interval in. */
  activeClubs: ReadonlySet<string>;
  /** The viewer's intervals in `club`, active or not. */
  intervalsIn(club: string): string[];
  drop(id: unknown): WorldDrop | undefined;
  /** The drop's author is the viewer, from any interval of theirs. */
  own(drop: WorldDrop): boolean;
  /** The drop's author is the viewer, from an interval still active. */
  ownActive(drop: WorldDrop): boolean;
  /** The drop's audience holds an active interval of the viewer. */
  inAudience(drop: WorldDrop): boolean;
  /** The viewer may know the drop and its caption: their own, or in its audience. */
  readable(drop: WorldDrop): boolean;
  opened(day: unknown): boolean;
  /** Whether a value kept back for `drops` may be shown: one of them in the viewer's audience, and opened. */
  shown(drops: readonly string[]): boolean;
  /**
   * The viewer may know the person (a membership interval): of a club the viewer is an active member
   * of, or of one they have left and who joined before the viewer's last interval there ended (FQ75).
   */
  knows(member: string): boolean;
  /**
   * The text people wrote that the viewer may read: their own; captions of their drops and of drops
   * in their audience, and comments once those have opened; the names of the people they may know;
   * their clubs' names; the roster labels of a club they are in, or of one they left from the
   * revisions made before they left; and the club's name and the inviter's name of an invitation they
   * accepted, which they read before they are in the club (T7).
   */
  texts: ReadonlySet<string>;
  /** The text people wrote, in the world or as the viewer's own, that the viewer may not read. */
  hidden: ReadonlySet<string>;
  /** Every text people wrote, in the world or as the viewer's own. */
  written: ReadonlySet<string>;
  /**
   * The ids of the world's drops, days, clubs, people, reservations, uploads, accounts and invitations the
   * viewer may not see: an upload's only its owner's, and an account's and an invitation's id no one's to
   * see but where the world check judges it, the viewer's own `Me.id` and the invitation they accepted.
   */
  unseen: ReadonlySet<string>;
  /** Every id of the world's drops, days, clubs, people, reservations, uploads, accounts and invitations, seen or not. */
  ids: ReadonlySet<string>;
  /** The ids' forms without their type tags (untaggedOf), of those that have them. */
  untagged(): readonly Untagged[];
}

/**
 * An id's forms other than the whole of it, which a key built from a row's id might take: the text
 * after its type tag (`drp_`, `occ_`), when that is 16 characters or more, as it is in every id of
 * the matrix's world (`newId`, tests/src/db/world.ts: a tag, `_` and 22 characters), and the bytes
 * it spells in base64url (16), when it is base64url as the server writes it. The contract's `Id` has
 * no tag, so an id of another shape has no such form, and its whole text is looked for as before. A
 * given 22 characters or 16 bytes turn up in random text or bytes about once in 2^128 places, so no
 * rate here moves. An id that is short after its tag (a test's own, `drp_ben`) has no such forms: a
 * few characters would turn up everywhere. An id written another way (as hex text, reversed, masked)
 * passes, as the header says.
 */
interface Untagged {
  text: string;
  bytes: Buffer | undefined;
}

const SHORTEST_UNTAGGED = 16;

function untaggedOf(id: string): Untagged | undefined {
  const cut = id.indexOf("_");
  const text = id.slice(cut + 1);
  if (cut < 0 || text.length < SHORTEST_UNTAGGED) return undefined;
  const bytes = Buffer.from(text, "base64url");
  return { text, bytes: bytes.toString("base64url") === text ? bytes : undefined };
}

/** The operations that take a link's token: what its holder may read comes through them alone. */
const HOLDER_OPERATIONS = new Set(["previewInvitationWeb", "previewInvitation", "acceptInvitation"]);

/**
 * The link the request presented the token of, with what its holder may read through it (the header's
 * rule): `shown`, the link's own id in an acceptance; `inviter`, the inviter's name; `roster`, the club's
 * name and the open revision's names too.
 * Undefined when the request presented no token of the world's, or isn't one of the holder's operations.
 */
function heldLink(
  context: ScanContext,
): { id: string; invitation: WorldInvitation; shown: boolean; inviter: boolean; roster: boolean } | undefined {
  const { world, viewer, now, presented } = context;
  if (presented === undefined || !HOLDER_OPERATIONS.has(context.operation.id)) return undefined;
  const hash = createHash("sha256").update(presented).digest("hex");
  const found = [...world.invitations].find(([, invitation]) => invitation.tokenSha256 === hash);
  if (found === undefined) return undefined;
  const [id, invitation] = found;
  const names = !invitation.dead && world.clubs.get(invitation.club)?.suspendedAt === null;
  const unexpired = before(now, invitation.expiresAt);
  if (context.operation.id === "previewInvitationWeb" || viewer.account === null) {
    const live = names && invitation.boundTo === null && unexpired && invitation.roster !== null;
    return { id, invitation, shown: live, inviter: live, roster: false };
  }
  const theirs = invitation.boundTo === viewer.account;
  // The link shows something to this account: its id in an acceptance, as when the account has joined by it.
  const shown = names && (invitation.boundTo === null || theirs);
  // Signed in too, a name is read through the link only while the candidate is on an open revision: once
  // the proposal has ended the answer is nothing, or `did_not_go_ahead` to the account that accepted with
  // it, whose inviter's name that account already reads as its own invitation's (Reader.texts, listClubs').
  const readable = shown && invitation.roster !== null;
  return { id, invitation, shown, inviter: readable, roster: readable && (theirs || unexpired) };
}

function readerOf(context: ScanContext): Reader {
  const { world, viewer, now } = context;
  const clubs = new Set<string>();
  const activeClubs = new Set<string>();
  for (const interval of viewer.intervals) {
    const member = world.members.get(interval);
    if (!member) continue;
    clubs.add(member.club);
    if (member.leftAt === null) activeClubs.add(member.club);
  }
  const intervalsIn = (club: string) =>
    [...viewer.intervals].filter((interval) => world.members.get(interval)?.club === club);
  const drop = (id: unknown) => (typeof id === "string" ? world.drops.get(id) : undefined);
  const own = (found: WorldDrop) => viewer.intervals.has(found.author);
  const ownActive = (found: WorldDrop) => own(found) && world.members.get(found.author)?.leftAt === null;
  const inAudience = (found: WorldDrop) => [...found.audience].some((interval) => viewer.intervals.has(interval));
  const readable = (found: WorldDrop) => own(found) || inAudience(found);
  const opened = (day: unknown) => {
    const found = typeof day === "string" ? world.days.get(day) : undefined;
    return found !== undefined && Temporal.Instant.compare(found.revealAt, now) <= 0;
  };
  const shown = (drops: readonly string[]) =>
    drops.some((id) => {
      const found = drop(id);
      return found !== undefined && inAudience(found) && opened(found.day);
    });
  // Whether the viewer was in `club` at `at` or later: an active member, or one whose interval there
  // ended no earlier than `at` (FQ75: a former member knows what was there while they were).
  const inClubSince = (club: string, at: Temporal.Instant) =>
    activeClubs.has(club) ||
    intervalsIn(club).some((interval) => {
      const end = world.members.get(interval)?.leftAt ?? null;
      return end !== null && !before(end, at);
    });
  const knows = (id: string) => {
    const member = world.members.get(id);
    return member !== undefined && clubs.has(member.club) && inClubSince(member.club, member.joinedAt);
  };
  const texts = new Set(viewer.texts);
  const written = new Set(viewer.texts);
  for (const found of world.drops.values()) {
    if (found.caption !== null) written.add(found.caption);
    for (const comment of found.comments) written.add(comment);
    if (readable(found) && found.caption !== null) texts.add(found.caption);
    if (inAudience(found) && opened(found.day)) for (const comment of found.comments) texts.add(comment);
  }
  for (const [id, member] of world.members) {
    if (member.name === null) continue;
    written.add(member.name);
    if (knows(id)) texts.add(member.name);
  }
  for (const [id, club] of world.clubs) {
    written.add(club.name);
    for (const label of club.labels.keys()) written.add(label);
    if (!clubs.has(id)) continue;
    texts.add(club.name);
    for (const [label, since] of club.labels) if (inClubSince(id, since)) texts.add(label);
  }
  for (const found of world.invitations.values()) {
    written.add(found.clubName);
    if (found.inviterName !== null) written.add(found.inviterName);
    if (viewer.account === null || found.boundTo !== viewer.account) continue;
    texts.add(found.clubName);
    if (found.inviterName !== null) texts.add(found.inviterName);
  }
  // What a link's holder reads through it: the inviter's name, and the exact roster's names (T7, FQ47).
  const held = heldLink(context);
  if (held?.inviter === true && held.invitation.inviterName !== null) texts.add(held.invitation.inviterName);
  if (held?.roster === true) {
    texts.add(held.invitation.clubName);
    for (const name of held.invitation.roster ?? []) texts.add(name);
  }
  const hidden = new Set([...written].filter((text) => !texts.has(text)));
  const unseen = new Set<string>();
  for (const [id, found] of world.drops) if (!readable(found)) unseen.add(id);
  for (const [id, day] of world.days) if (!clubs.has(day.club)) unseen.add(id);
  for (const id of world.members.keys()) if (!knows(id)) unseen.add(id);
  for (const id of world.clubs.keys()) if (!clubs.has(id)) unseen.add(id);
  for (const [id, reservation] of world.reservations) if (!viewer.intervals.has(reservation.interval)) unseen.add(id);
  for (const [id, upload] of world.uploads) if (upload.owner !== viewer.account) unseen.add(id);
  for (const id of world.accounts.keys()) unseen.add(id);
  for (const id of world.invitations.keys()) unseen.add(id);
  const ids = new Set([
    ...world.drops.keys(),
    ...world.days.keys(),
    ...world.members.keys(),
    ...world.clubs.keys(),
    ...world.reservations.keys(),
    ...world.uploads.keys(),
    ...world.accounts.keys(),
    ...world.invitations.keys(),
  ]);
  // Only a cursor's checks ask for these, so they are made when one does.
  let untagged: Untagged[] | undefined;
  const untaggedIds = () => (untagged ??= [...ids].flatMap((id) => untaggedOf(id) ?? []));
  return {
    clubs,
    activeClubs,
    intervalsIn,
    drop,
    own,
    ownActive,
    inAudience,
    readable,
    opened,
    shown,
    knows,
    texts,
    hidden,
    written,
    unseen,
    ids,
    untagged: untaggedIds,
  };
}

/** Every object in `value`, with its path. */
function* objects(value: unknown, at = "$"): Generator<[JsonObject, string]> {
  if (Array.isArray(value)) {
    for (const [index, item] of value.entries()) yield* objects(item, `${at}[${String(index)}]`);
  } else if (isObject(value)) {
    yield [value, at];
    for (const [key, child] of Object.entries(value)) yield* objects(child, `${at}.${key}`);
  }
}

/** Every string in `value`, with its path. */
function* strings(value: unknown, at = "$"): Generator<[string, string]> {
  if (typeof value === "string") yield [value, at];
  else if (Array.isArray(value)) {
    for (const [index, item] of value.entries()) yield* strings(item, `${at}[${String(index)}]`);
  } else if (isObject(value)) {
    for (const [key, child] of Object.entries(value)) yield* strings(child, `${at}.${key}`);
  }
}

/**
 * Walks `value` along `schema`, resolving references and tagged unions: reports each key the schema
 * doesn't name, and the named schema each value has, by its path.
 */
function walk(
  document: JsonObject,
  schema: Json,
  value: unknown,
  at: string,
  name: string | undefined,
  out: { unknown: string[]; names: Map<string, string> },
): void {
  if (isObject(schema) && typeof schema.$ref === "string") {
    walk(document, resolve(document, schema), value, at, schema.$ref.split("/").pop(), out);
    return;
  }
  if (!isObject(schema)) return;
  if (Array.isArray(schema.oneOf)) {
    const discriminator = schema.discriminator;
    const property =
      isObject(discriminator) && typeof discriminator.propertyName === "string"
        ? discriminator.propertyName
        : undefined;
    const tag = property !== undefined && isObject(value) ? value[property] : undefined;
    const mapping = isObject(discriminator) && isObject(discriminator.mapping) ? discriminator.mapping : {};
    const chosen = typeof tag === "string" ? mapping[tag] : undefined;
    if (typeof chosen !== "string") out.unknown.push(`${at}: no member of the union for ${JSON.stringify(tag)}`);
    else walk(document, { $ref: chosen }, value, at, undefined, out);
    return;
  }
  if (name !== undefined && !Array.isArray(value)) out.names.set(at, name);
  if (Array.isArray(value)) {
    for (const [index, item] of value.entries())
      walk(document, schema.items ?? null, item, `${at}[${String(index)}]`, undefined, out);
  } else if (isObject(value)) {
    const properties = isObject(schema.properties) ? schema.properties : {};
    for (const [key, child] of Object.entries(value)) {
      if (Object.hasOwn(properties, key))
        walk(document, properties[key] ?? null, child, `${at}.${key}`, undefined, out);
      else if (isObject(schema.additionalProperties))
        walk(document, schema.additionalProperties, child, `${at}.${key}`, undefined, out);
      else out.unknown.push(`${at}.${key}`);
    }
  }
}

function exactKeys(node: JsonObject, list: KeyList): string[] {
  const allowed = new Set([...list.required, ...list.optional]);
  return [
    ...Object.keys(node)
      .filter((key) => !allowed.has(key))
      .map((key) => `has ${key}`),
    ...list.required.filter((key) => !Object.hasOwn(node, key)).map((key) => `lacks ${key}`),
  ];
}

/** "an" before a schema whose name starts with a vowel (an Occurrence, an Allowance), "a" before any other. */
function schemaArticle(name: string): string {
  return /^[AEIOU]/.test(name) ? "an" : "a";
}

/** The drop ids inside an object that holds one day (`occurrence`), each with its path. */
function dayReferences(node: JsonObject, at: string): [unknown, string][] {
  const found: [unknown, string][] = [];
  if (isObject(node.drop)) found.push([node.drop.id, `${at}.drop`]);
  for (const [field, key] of [
    ["drops", "id"],
    ["highlights", "drop_id"],
  ] as const) {
    const items = node[field];
    if (!Array.isArray(items)) continue;
    for (const [index, item] of items.entries()) {
      if (isObject(item)) found.push([item[key], `${at}.${field}[${String(index)}]`]);
    }
  }
  for (const field of ["drop_id", "cover_drop_id"]) {
    if (node[field] !== undefined) found.push([node[field], `${at}.${field}`]);
  }
  return found;
}

/** The bytes `cursor` decodes to as base64url, and whether it is base64url as the server writes it. */
function decodeCursor(cursor: string): { bytes: Buffer; canonical: boolean } {
  const bytes = Buffer.from(cursor, "base64url");
  return { bytes, canonical: bytes.toString("base64url") === cursor };
}

/**
 * What in the bytes a cursor decodes to makes it a readable key, not a random handle or a sealed
 * value (the contract's Cursor: "never a readable key, so it carries no time, order key or count"):
 * too few bytes to be either, text from end to end (ALL_TEXT), a run of readable text
 * (READABLE_TEXT), a date, a long number (a time or a count), an id of the world, or text people
 * wrote. Random handles are text from end to end about once in 100,000 of 12 bytes and once in 4.7
 * million of 16, and from 24 bytes READABLE_TEXT catches them anyway, about once in 10 billion of 24:
 * the pager's row is to hold its random handles to 24 to 32 bytes (rows.ts). A key packed in binary
 * with none of these, or runs of text shorter than 24 bytes among other bytes (a longer key split by
 * a NUL, another control byte or a non-ASCII byte among them), looks like random bytes to the
 * scanner: how the pager makes its cursors is the row of the slice that builds it. A key written in
 * base64url's own letters is read in the cursor's own text (ownTextKey), and one encoded behind a
 * prefix from the cursor's later characters (shiftedBytes).
 */
function readableKey(bytes: Buffer, reader: Reader): string[] {
  const text = bytes.toString("latin1");
  const reasons: string[] = [];
  if (bytes.length < CURSOR_BYTES) reasons.push(`decodes to fewer than ${String(CURSOR_BYTES)} bytes`);
  if (ALL_TEXT.test(text)) reasons.push("is text from end to end");
  if (READABLE_TEXT.test(text)) reasons.push("holds readable text");
  return [...reasons, ...marksIn(bytes, reader)];
}

/**
 * The marks of a readable key in a cursor's bytes, which random bytes don't make at the matrix's
 * scale: a date, a long number (a time or a count), an id of the world, or text people wrote. A long
 * number is 10 digits or more, which a time in seconds is. An id is looked for whole, as its text
 * without its type tag, and as the 16 bytes that text spells (untaggedOf). Text people wrote counts
 * from 4 characters: a name of 3 (Ben) would turn up in 24 random bytes, over the four decodings
 * that run this, about once in 200,000 handles, for each such name in a world.
 */
function marksIn(bytes: Buffer, reader: Reader): string[] {
  const text = bytes.toString("latin1");
  const reasons: string[] = [];
  if (BYTES_DATE.test(text)) reasons.push("holds a date");
  if (/[0-9]{10,}/.test(text)) reasons.push("holds a long number, such as a time or a count");
  if (
    [...reader.ids].some((id) => text.includes(id)) ||
    reader
      .untagged()
      .some((form) => text.includes(form.text) || (form.bytes !== undefined && bytes.includes(form.bytes)))
  )
    reasons.push("holds an id");
  if ([...reader.written].some((written) => written.length >= 4 && bytes.includes(Buffer.from(written))))
    reasons.push("holds text people wrote");
  return reasons;
}

/**
 * The bytes a cursor decodes to from its second, third and fourth characters. A key encoded in
 * base64url behind a prefix (`c`, say, or a random handle of 16 bytes, 22 characters) decodes from
 * the first character to bytes that look random unless the prefix is a whole number of groups of 4
 * characters, and from one of these three characters to its own: only the prefix's length in
 * characters, modulo 4, matters. The cursor as a whole must be base64url as the server writes it
 * (decodeCursor), which a text prefix before a key's encoding is only at some lengths: one character
 * before a key of 2 mod 3 bytes, two before 1 mod 3, three before a multiple of 3 whose last byte is
 * a multiple of 4; a cursor that isn't is refused, whatever its key. Only checks random bytes don't
 * trip are run on these bytes: marksIn, the storage paths and provider hosts (PATH_MARKS) and the
 * values kept back. Text from end to end in them would fail random handles of 24 bytes about once in
 * 370 million, four times as often as every other check together, and a URL's scheme in a run of
 * text would add to that: so a key behind a prefix that is only text, or a URL with a scheme, passes,
 * as the header says.
 */
function shiftedBytes(cursor: string): Buffer[] {
  return [1, 2, 3].map((shift) => Buffer.from(cursor.slice(shift), "base64url"));
}

/**
 * What in a cursor's own text, before it is decoded, makes it a readable key: a key written in
 * base64url's own letters decodes to bytes that look random (`1793995200000000` decodes to 12 bytes
 * with no text in them), so the checks of readableKey can't see it. A date (OWN_DATE), a run of 16
 * digits (OWN_NUMBER), or an id of the world (an order key: the matrix's ids are 26 characters or
 * more, which random text never makes), whole or without its type tag (untaggedOf). Together the
 * date and the number fail random handles about once in 120 billion of 24 bytes and once in 80
 * billion of 32. A key in base64url's letters with none of these (`hidden_1_of_2_xx`, a count) looks
 * like a random handle to the scanner: the pager's row is to check its cursors (rows.ts).
 */
function ownTextKey(cursor: string, reader: Reader): string[] {
  const reasons: string[] = [];
  if (OWN_DATE.test(cursor)) reasons.push("holds a date in its own text");
  if (OWN_NUMBER.test(cursor)) reasons.push("holds a long number, such as a time, in its own text");
  if ([...reader.ids].some((id) => cursor.includes(id)) || reader.untagged().some((form) => cursor.includes(form.text)))
    reasons.push("holds an id in its own text");
  return reasons;
}

/** What the leak scanner finds in `answer`. An empty list is a clean answer. */
export function scan(answer: Answer, context: ScanContext): Finding[] {
  const findings: Finding[] = [];
  const find = (check: Check, at: string, what: string) => findings.push({ check, at, what });
  const operation = contractOperation(context.operation.id);
  const declared = context.operation.responses.get(answer.status);
  const reader = readerOf(context);
  const world = context.world;
  // B0's skeleton answers the neutral NOT_FOUND on every path (docs/plans/B0.md, slice 7), 13 of
  // which declare no 404: allowed while the operation's row is NONE, and only that answer.
  const skeleton404 = context.skeleton && answer.status === 404 && declared === undefined;

  /** Nothing kept back, and no id the viewer may not see, in `value` (a header's, a string's or a cursor's bytes). */
  const keptBack = (value: string, at: string) => {
    for (const [canary, drops] of world.canaries) {
      if (value.includes(canary) && !reader.shown(drops)) find("values", at, "a value the world keeps back (Q07)");
    }
    for (const id of reader.unseen) {
      if (value.includes(id))
        find(
          "values",
          at,
          "an id of a drop, day, club, person, reservation, account or invitation the viewer may not see (T14)",
        );
    }
  };
  const noLinks = (value: string, at: string, patterns = NEVER_VALUE) => {
    for (const pattern of patterns) {
      if (pattern.test(value)) find("values", at, `a URL, storage path or provider host: ${pattern.source}`);
    }
  };

  // shape: the status, the reason, the headers, the body.
  if (!declared && !skeleton404)
    find("shape", "status", `${String(answer.status)} isn't an answer ${operation.id} declares`);
  if (answer.reason !== STATUS_CODES[answer.status])
    find(
      "shape",
      "reason",
      `${JSON.stringify(answer.reason)} isn't the standard reason phrase for ${String(answer.status)}`,
    );
  if (answer.status === 404 && answer.body !== NEUTRAL_BODY)
    find("shape", "body", "a not-found that isn't the neutral one (T14)");
  for (const [header, value] of Object.entries(answer.headers)) {
    const where = `header ${header}`;
    if (Object.hasOwn(TRANSPORT, header)) {
      const problem = transportProblem(header, value, answer.clock);
      if (problem !== undefined) find("shape", where, problem);
    } else if (header === "content-length") {
      if (value !== String(Buffer.byteLength(answer.body))) find("shape", where, "not the body's length in bytes");
    } else if (header === "content-type") {
      if (value !== JSON_TYPE)
        find("shape", where, "a type that isn't JSON: no answer may carry an image or other bytes yet");
    } else if (header !== "cache-control" && !(header === "retry-after" && answer.status === 429)) {
      find("shape", where, "a header no answer may carry before its slice allows it");
    }
    noLinks(value, where);
    keptBack(value, where);
  }
  // The contract's CacheControl: on every answer with a body; an empty one may leave it out.
  const cacheControl = answer.headers["cache-control"];
  if (answer.body === "" ? cacheControl !== undefined && cacheControl !== NO_STORE : cacheControl !== NO_STORE) {
    find(
      "shape",
      "header cache-control",
      "an answer with a body says private, no-store, and an empty one says that or nothing (T11, T12)",
    );
  }
  if (answer.status === 429) {
    const after = answer.headers["retry-after"] ?? "";
    if (!/^[1-9][0-9]{0,4}$/.test(after) || Number(after) > 86_400)
      find("shape", "header retry-after", "a 429 says the seconds to wait, 1 to 86400 (the contract's RetryAfter)");
  }
  let body: unknown;
  if (answer.body === "") {
    if (declared && declared.media.length > 0) find("shape", "body", "empty, where the operation declares a body");
  } else {
    if (answer.headers["content-type"] === undefined) {
      find("shape", "header content-type", "a body that isn't JSON: no answer may carry an image or other bytes yet");
    }
    try {
      body = JSON.parse(answer.body);
    } catch {
      find("shape", "body", "not JSON: no answer may carry an image or other bytes yet");
    }
  }
  if (body !== undefined) {
    if (answer.status >= 400) {
      const error = ApiError.safeParse(body);
      if (!error.success || !isObject(body)) find("shape", "$", "not the contract's Error");
      else {
        const code = error.data.code;
        const declaredCodes: string[] = [...standardErrors(operation), ...(operation.errors ?? [])];
        if (statusOf(code) !== answer.status) find("shape", "$.code", `${code} isn't a ${String(answer.status)}`);
        if (!declaredCodes.includes(code) && !(skeleton404 && code === "NOT_FOUND")) {
          find("shape", "$.code", `${code} isn't a code ${operation.id} declares`);
        }
        const fields = ERROR_FIELDS[code] ?? [];
        for (const key of Object.keys(body)) {
          if (key !== "code" && !fields.includes(key))
            find("shape", `$.${key}`, `a field ${code} doesn't carry (errors.ts)`);
        }
      }
    } else if (operation.ok.status === answer.status && "json" in operation.ok) {
      if (!operation.ok.json.safeParse(body).success) find("shape", "$", `not ${operation.id}'s declared answer`);
    } else {
      find("shape", "$", `a JSON body where ${operation.id} declares none`);
    }
  }
  const schema: Json = declared?.json ?? (skeleton404 ? { $ref: "#/components/schemas/Error" } : null);
  const walked = { unknown: [] as string[], names: new Map<string, string>() };
  if (body !== undefined) walk(context.document, schema, body, "$", undefined, walked);
  for (const at of walked.unknown) find("shape", at, "a key the contract doesn't name");

  // whitelist: T10's caption card, this file's own copy.
  for (const [node, at] of objects(body)) {
    if (node.view !== "caption") continue;
    for (const problem of exactKeys(node, CAPTION_CARD)) find("whitelist", at, `a caption card ${problem} (T10)`);
    if (typeof node.media_class !== "string" || !MEDIA_CLASSES.has(node.media_class)) {
      find("whitelist", `${at}.media_class`, "neither photo nor external_video (T10)");
    }
    if (!isObject(node.author)) find("whitelist", `${at}.author`, "not a person (T10)");
    else
      for (const problem of exactKeys(node.author, CARD_AUTHOR))
        find("whitelist", `${at}.author`, `${problem} (T10, FQ74)`);
  }
  // whitelist: every object of a schema an answer can hold before a day's reveal, opened or not, against
  // this file's own list of its keys; and in a successful answer of BEFORE_REVEAL_OPERATIONS, no object of
  // a schema off the list, or of none (the outside audit's A14).
  const beforeReveal = answer.status < 300 && BEFORE_REVEAL_OPERATIONS.has(context.operation.id);
  for (const [node, at] of objects(body)) {
    const kind = walked.names.get(at);
    const list = kind === undefined ? undefined : BEFORE_REVEAL[kind];
    if (kind !== undefined && list !== undefined) {
      for (const problem of exactKeys(node, list))
        find("whitelist", at, `${schemaArticle(kind)} ${kind} that ${problem} (T10: this file's own list)`);
    } else if (beforeReveal) {
      find(
        "whitelist",
        at,
        `${kind === undefined ? "an object of no schema" : `${schemaArticle(kind)} ${kind}`}, which this file holds no list for before the reveal (T10)`,
      );
    }
  }

  // world: every card, drop reference, person, day, club, allowance and day link against the
  // world's rows. Each id it judges is recorded, so the values check looks for unseen ids elsewhere.
  const judged = new Set<string>();
  const ownCards = new Set<JsonObject>();
  // The paths of a link's `url` the world check allowed: createInvitation's, to the link's proposer.
  const ownLinkUrls = new Set<string>();
  // The paths of a signed upload's `url` the world check allowed, each with the object it names: createUpload's
  // 201, to the upload's owner, while it is pending and lives.
  const ownUploadUrls = new Map<string, string>();
  /** A proposer's link, by its id at `at`: only to a viewer whose active interval proposed its candidate. */
  const proposersLink = (id: unknown, at: string): WorldInvitation | undefined => {
    judged.add(at);
    const invitation = typeof id === "string" ? world.invitations.get(id) : undefined;
    if (!invitation) {
      find("world", at, "a link this world doesn't have");
      return undefined;
    }
    const proposer = world.members.get(invitation.proposedBy);
    if (!context.viewer.intervals.has(invitation.proposedBy) || proposer?.leftAt !== null) {
      find("world", at, "a link whose candidate no active interval of the viewer proposed (T14, handoff 1)");
      return undefined;
    }
    // As the routes' own rule has it (authorization/member.ts): nothing of a suspended club, and nothing
    // to an account that isn't active.
    const account = context.viewer.account === null ? undefined : world.accounts.get(context.viewer.account);
    if (world.clubs.get(invitation.club)?.suspendedAt !== null || account?.state !== "active") {
      find("world", at, "a link of a suspended club, or to an account that isn't active (FQ80)");
      return undefined;
    }
    return invitation;
  };
  const whoReacted = (node: JsonObject, at: string, drop: WorldDrop) => {
    if (!Array.isArray(node.reactions) || reader.ownActive(drop)) return;
    for (const [index, reaction] of node.reactions.entries()) {
      if (isObject(reaction) && reaction.people !== undefined)
        find(
          "world",
          `${at}.reactions[${String(index)}].people`,
          "who reacted, to someone but the drop's author while their interval is active (FQ73)",
        );
    }
  };
  const mine = (interval: string) => context.viewer.intervals.has(interval);
  for (const [node, at] of objects(body)) {
    const kind = walked.names.get(at);
    if (Object.hasOwn(node, "view")) {
      judged.add(`${at}.id`);
      const drop = reader.drop(node.id);
      if (node.view !== "caption" && node.view !== "own" && node.view !== "revealed") {
        find("world", at, `a card whose view is ${JSON.stringify(node.view)}`);
      } else if (!drop) {
        find("world", at, "a card for a drop this world doesn't have");
      } else {
        if (node.view === "own") {
          if (reader.own(drop)) ownCards.add(node);
          else find("world", at, "someone else's drop as the viewer's own");
        } else if (!reader.inAudience(drop)) {
          find("world", at, "a drop whose audience holds no active interval of the viewer (T8, T9)");
        }
        if (node.view === "revealed" && !reader.opened(drop.day)) {
          find("world", at, "a revealed card before its day opens (T10)");
        }
        const author = isObject(node.author) ? node.author : {};
        if (author.membership_id !== drop.author) find("world", `${at}.author`, "not the drop's author");
        if ((node.caption ?? null) !== drop.caption) find("world", `${at}.caption`, "not the drop's own caption");
        if (node.media_class !== drop.media) find("world", `${at}.media_class`, "not the drop's own media class");
        whoReacted(node, at, drop);
      }
    }
    const reference = kind === undefined ? undefined : REFERENCES[kind];
    if (reference !== undefined && node[reference.field] !== undefined) {
      const where = `${at}.${reference.field}`;
      judged.add(where);
      const drop = reader.drop(node[reference.field]);
      if (drop && node.media_class !== undefined && node.media_class !== drop.media)
        find("world", `${at}.media_class`, "not the drop's own media class");
      if (!drop) find("world", where, "a drop this world doesn't have");
      else if (reference.form === "own") {
        if (!reader.own(drop)) find("world", where, `someone else's drop in the viewer's own ${String(kind)}`);
        if (kind === "OwnContribution" && (node.caption ?? null) !== drop.caption)
          find("world", `${at}.caption`, "not the drop's own caption");
      } else if (reference.form === "readable") {
        if (!reader.readable(drop))
          find(
            "world",
            where,
            "neither the viewer's own drop nor one whose audience holds their active interval (T8, T9)",
          );
      } else {
        if (!reader.inAudience(drop))
          find("world", where, "a drop whose audience holds no active interval of the viewer (T8, T9)");
        if (reference.form === "opened" && !reader.opened(drop.day))
          find("world", where, `a drop in a ${String(kind)} before its day opens (T10, FQ21)`);
        if (kind === "HighlightEntry" && isObject(node.author) && node.author.membership_id !== drop.author)
          find("world", `${at}.author`, "not the drop's author");
        if (kind === "ReactionState") whoReacted(node, at, drop);
      }
    }
    for (const { field, kind: bare } of kind === undefined ? [] : (BARE[kind] ?? [])) {
      const value = node[field];
      const items: [unknown, string][] = Array.isArray(value)
        ? value.map((item, index) => [item, `${at}.${field}[${String(index)}]`])
        : value === undefined
          ? []
          : [[value, `${at}.${field}`]];
      for (const [id, where] of items) {
        judged.add(where);
        const club =
          typeof id !== "string"
            ? undefined
            : bare === "day"
              ? world.days.get(id)?.club
              : world.clubs.has(id)
                ? id
                : undefined;
        if (club === undefined) find("world", where, `a ${bare} this world doesn't have`);
        else if (!reader.clubs.has(club))
          find("world", where, `a ${bare} of a club the viewer has no interval in (T14)`);
      }
    }
    if (kind === "Person") {
      judged.add(`${at}.membership_id`);
      const membership = typeof node.membership_id === "string" ? node.membership_id : "";
      const member = world.members.get(membership);
      if (!member) find("world", at, "a person this world doesn't have");
      else if (!reader.clubs.has(member.club))
        find("world", at, "a person of a club the viewer has no interval in (T14)");
      else {
        if (node.display_name !== member.name) find("world", `${at}.display_name`, "not the name members see (FQ75)");
        const active = reader.activeClubs.has(member.club);
        const account = world.accounts.get(member.account);
        if (member.leftAt !== null || !active) {
          if (node.avatar_version !== undefined)
            find(
              "world",
              `${at}.avatar_version`,
              "an avatar version once the person's or the viewer's interval has ended (FQ75)",
            );
        } else if (account?.state !== "active") {
          if (node.avatar_version !== undefined)
            find("world", `${at}.avatar_version`, "an avatar version of an account that isn't active (spec 23)");
        } else if ((node.avatar_version ?? null) !== account.avatar) {
          find(
            "world",
            `${at}.avatar_version`,
            "not the avatar version of the person's own account (the contract's Person)",
          );
        }
        if (!reader.knows(membership))
          find("world", at, "a person who joined after the viewer's last interval in the club ended (T14)");
      }
    }
    if (kind === "Reservation") {
      const slot = typeof node.id === "string" ? world.reservations.get(node.id) : undefined;
      if (slot === undefined) find("world", at, "a reservation this world doesn't have");
      else if (node.media_class !== slot.media)
        find("world", `${at}.media_class`, "not the reservation's own media class");
    }
    if (kind === "Me") {
      // The only place an account id appears (spec 23): the viewer's own, with the viewer's own row's fields.
      judged.add(`${at}.id`);
      const account = context.viewer.account;
      const row = account === null ? undefined : world.accounts.get(account);
      if (account === null) find("world", at, "an account shown to a caller with no session (spec 23)");
      else if (row === undefined) find("world", at, "an account this world doesn't have");
      else {
        if (node.id !== account)
          find("world", `${at}.id`, "not the viewer's own account id, which no one else's appears beside (spec 23)");
        if ((node.display_name ?? null) !== row.name) find("world", `${at}.display_name`, "not the viewer's own name");
        if ((node.avatar_version ?? null) !== row.avatar)
          find("world", `${at}.avatar_version`, "not the viewer's own avatar's version");
        if (node.age_confirmed !== row.ageConfirmed)
          find("world", `${at}.age_confirmed`, "not whether the viewer's age is confirmed (FQ13)");
        if (node.version !== row.version) find("world", `${at}.version`, "not the viewer's own account's version");
      }
    }
    if (kind === "Upload" || kind === "UploadStatus") {
      // The caller's own upload, and nobody else's (T12, T14).
      judged.add(`${at}.id`);
      const upload = typeof node.id === "string" ? world.uploads.get(node.id) : undefined;
      if (upload === undefined) find("world", `${at}.id`, "an upload this world doesn't have");
      else if (upload.owner !== context.viewer.account)
        find("world", `${at}.id`, "an upload that isn't the viewer's own (T12, T14)");
      else if (node.signed_upload !== undefined) {
        const where = `${at}.signed_upload`;
        const signed = node.signed_upload;
        const url = isObject(signed) && typeof signed.url === "string" ? UPLOAD_URL.exec(signed.url) : null;
        const expires =
          isObject(signed) && typeof signed.expires_at === "string" ? instantOf(signed.expires_at) : undefined;
        const lifetime = expires === undefined ? undefined : expires.since(context.now).total("seconds");
        const headers = isObject(signed) && isObject(signed.headers) ? signed.headers : undefined;
        if (operation.id !== "createUpload" || answer.status !== 201 || kind !== "Upload")
          find("world", where, "a signed upload URL outside createUpload's answer (T12)");
        else if (upload.state !== "pending" || Temporal.Instant.compare(context.now, upload.expiresAt) >= 0)
          find(
            "world",
            where,
            "a signed upload URL for an upload that isn't pending and alive (TECH-DESIGN section 6)",
          );
        else if (url === null || url[1] !== upload.objectKey)
          find("world", where, "a URL that isn't Storage's upload route for this upload's own object (T12)");
        else if (!isObject(signed) || signed.method !== "PUT")
          find("world", where, "a signed upload that isn't a PUT (T12)");
        else if (
          headers === undefined ||
          canonicalHeaders(headers) !== canonicalHeaders({ "Content-Type": upload.contentType, "x-upsert": "false" })
        )
          find("world", where, "headers other than the declared Content-Type and x-upsert: false (T12)");
        else if (
          expires === undefined ||
          lifetime === undefined ||
          lifetime > UPLOAD_LIFETIME.most ||
          Temporal.Instant.compare(expires, upload.expiresAt) > 0
        )
          find("world", where, "a signed upload good for more than a day, or past its upload's own expiry");
        else if (lifetime < UPLOAD_LIFETIME.least - 1 && !endsWith(expires, upload.expiresAt))
          find("world", where, "a signed upload good for less than a minute, though its upload lives on");
        else ownUploadUrls.set(`${where}.url`, upload.objectKey);
      }
    }
    if (kind === "CandidateInvitation") proposersLink(node.id, `${at}.id`);
    if (kind === "Candidate" && isObject(node.invitation)) {
      // The link is this candidate's own, never another's shown under it.
      const invitation = typeof node.invitation.id === "string" ? world.invitations.get(node.invitation.id) : undefined;
      if (invitation !== undefined && invitation.candidate !== node.id)
        find("world", `${at}.invitation.id`, "a link shown under a candidate it isn't for");
    }
    if (kind === "RevokedInvitation") proposersLink(node.invitation_id, `${at}.invitation_id`);
    if (kind === "InvitationLink") {
      const invitation = proposersLink(node.invitation_id, `${at}.invitation_id`);
      if (invitation !== undefined && node.candidate_id !== invitation.candidate)
        find("world", `${at}.candidate_id`, "not the candidate the link is for");
      if (node.url !== undefined && invitation !== undefined) {
        // The token, once: in createInvitation's 201 alone, and only this link's own (T7, T52, FQ77).
        const token = typeof node.url === "string" ? LINK_URL.exec(node.url)?.[1] : undefined;
        if (operation.id !== "createInvitation" || answer.status !== 201)
          find("world", `${at}.url`, "a link's URL outside the answer that made the link (FQ77)");
        else if (token === undefined)
          find("world", `${at}.url`, "a link's URL that isn't https://tadayo.app/i# and a token (T52)");
        else if (createHash("sha256").update(token).digest("hex") !== invitation.tokenSha256)
          find("world", `${at}.url`, "a link's URL whose token isn't this link's own (T7)");
        else ownLinkUrls.add(`${at}.url`);
      }
    }
    if (
      kind === "InvitationOpen" ||
      kind === "InvitationChanged" ||
      kind === "InvitationWaiting" ||
      kind === "InvitationAcceptance"
    ) {
      // Only the link whose token the caller presented, while it reads the roster through it; an
      // acceptance, a roster waited for and a changed one only as the account's own link (T7, T14).
      judged.add(`${at}.invitation_id`);
      const held = heldLink(context);
      if (held === undefined || node.invitation_id !== held.id)
        find("world", `${at}.invitation_id`, "an invitation whose token the caller didn't present (T7, T14)");
      else if (!(kind === "InvitationAcceptance" ? held.shown : held.roster))
        find("world", `${at}.invitation_id`, "an invitation its link no longer shows to this caller (FQ59, FQ80)");
      else if (kind === "InvitationOpen" && held.invitation.boundTo !== null)
        find("world", `${at}.invitation_id`, "an open invitation whose link an account has accepted with (T7)");
      else if (kind !== "InvitationOpen" && held.invitation.boundTo !== context.viewer.account)
        find("world", `${at}.invitation_id`, "an invitation the account didn't accept with this link (T7)");
    }
    if (kind === "MyInvitation") {
      // Only an invitation the viewer accepted, with the club's name and the inviter's it holds (T7, T33).
      judged.add(`${at}.invitation_id`);
      const invitation = typeof node.invitation_id === "string" ? world.invitations.get(node.invitation_id) : undefined;
      if (!invitation) find("world", at, "an invitation this world doesn't have");
      else if (context.viewer.account === null || invitation.boundTo !== context.viewer.account)
        find("world", at, "an invitation the viewer didn't accept (T7, T14)");
      else if (invitation.joined)
        find(
          "world",
          at,
          "an invitation whose person has joined the club: it is a membership now (the contract's ClubList)",
        );
      else {
        if (node.club_name !== invitation.clubName)
          find("world", `${at}.club_name`, "not the invitation's club's name");
        if (node.inviter_name !== invitation.inviterName)
          find("world", `${at}.inviter_name`, "not the name members see of the invitation's inviter (FQ75)");
      }
    }
    if (kind === "Occurrence") {
      judged.add(`${at}.id`).add(`${at}.club_id`);
      const day = typeof node.id === "string" ? world.days.get(node.id) : undefined;
      if (!day) find("world", at, "a day this world doesn't have");
      else {
        if (!reader.clubs.has(day.club)) find("world", at, "a day of a club the viewer has no interval in (T14)");
        if (node.club_id !== day.club) find("world", `${at}.club_id`, "not the day's club");
        const star = isObject(node.star) && typeof node.star.membership_id === "string" ? node.star.membership_id : "";
        if (star !== day.star) find("world", `${at}.star`, "not the day's star");
      }
    }
    if (kind === "ClubRef" || kind === "ClubSummary") {
      judged.add(`${at}.id`).add(`${at}.my_membership_id`);
      const id = typeof node.id === "string" ? node.id : "";
      const club = world.clubs.get(id);
      const summary = kind === "ClubSummary";
      if (!club) find("world", at, "a club this world doesn't have");
      else {
        if (!reader.clubs.has(id)) find("world", at, "a club the viewer has no interval in (T14)");
        else if (summary && !reader.activeClubs.has(id))
          find("world", at, "a club the viewer is no longer an active member of, as one of their clubs (ClubSummary)");
        if (node.name !== club.name) find("world", `${at}.name`, "not the club's name");
        const membership = typeof node.my_membership_id === "string" ? node.my_membership_id : "";
        const theirs = world.members.get(membership);
        if (!mine(membership) || theirs?.club !== id || (summary && theirs.leftAt !== null))
          find(
            "world",
            `${at}.my_membership_id`,
            summary ? "not the viewer's active interval in this club" : "not the viewer's own interval in this club",
          );
      }
    }
    if (kind === "DayLink") {
      const id = isObject(node.occurrence) ? node.occurrence.id : undefined;
      const day = typeof id === "string" ? world.days.get(id) : undefined;
      if (!reader.opened(id)) find("world", at, "a day link before the day opens");
      if (day !== undefined && before(context.now, day.closeAt))
        find("world", at, "a day link to a day that hasn't closed");
      if (![...world.drops.values()].some((drop) => drop.day === id && reader.inAudience(drop)))
        find("world", at, "a day link to a day the viewer can read nothing in (T15)");
      const cover = reader.drop(node.cover_drop_id);
      if (cover !== undefined && cover.media !== "photo")
        find("world", `${at}.cover_drop_id`, "a cover that isn't a photo");
    }
    // An object that holds one day holds that day's drops, its club, the viewer's own allowance in
    // it and the viewer's own place in it.
    const target = isObject(node.target) ? node.target.id : undefined;
    const day = isObject(node.occurrence) && typeof node.occurrence.id === "string" ? node.occurrence.id : undefined;
    if (day !== undefined) {
      for (const [id, where] of dayReferences(node, at)) {
        const drop = reader.drop(id);
        if (drop && drop.day !== day) find("world", where, "a drop of another day than its object's");
      }
      const club = world.days.get(day)?.club;
      if (isObject(node.club) && club !== undefined && node.club.id !== club)
        find("world", `${at}.club`, "not the day's club");
    }
    if (isObject(node.allowance) && walked.names.get(`${at}.allowance`) === "Allowance") {
      const where = `${at}.allowance`;
      const of =
        day ??
        (typeof target === "string" ? target : undefined) ??
        (typeof node.occurrence_id === "string" ? node.occurrence_id : undefined) ??
        reader.drop(node.drop_id)?.day ??
        (typeof node.id === "string" ? world.reservations.get(node.id)?.day : undefined);
      if (of === undefined || !world.days.has(of))
        find("world", where, "an allowance this scanner can't tie to a day of the world");
      else {
        // A withdrawal before the reveal releases the drop's slot, one after it doesn't (spec 11,
        // T18); a removed drop may still count until removal's propagation says (B6).
        const revealAt = world.days.get(of)?.revealAt;
        const released = (drop: WorldDrop) =>
          drop.state === "withdrawn" &&
          drop.endedAt !== null &&
          revealAt !== undefined &&
          before(drop.endedAt, revealAt);
        const drops = [...world.drops.values()].filter(
          (drop) => drop.day === of && mine(drop.author) && !released(drop),
        );
        const held = [...world.reservations.values()].filter(
          (slot) =>
            slot.day === of && mine(slot.interval) && slot.state === "live" && before(context.now, slot.expiresAt),
        );
        const allowance = node.allowance;
        for (const [field, most] of [
          ["added", drops.length],
          ["photo_added", drops.filter((drop) => drop.media === "photo").length],
          ["external_added", drops.filter((drop) => drop.media === "external_video").length],
          ["reserved", held.length],
          ["photo_reserved", held.filter((slot) => slot.media === "photo").length],
          ["external_reserved", held.filter((slot) => slot.media === "external_video").length],
        ] as const) {
          const count = allowance[field];
          if (typeof count === "number" && count > most)
            find(
              "world",
              `${where}.${field}`,
              `more than the viewer's own ${field.replace("_", " ")} in the day (T15)`,
            );
        }
        // The role, and so the limits, are the viewer's own in that day: the star's six, six and two, or
        // anyone else's three, two and one (T17; addendum 2).
        const theDay = world.days.get(of);
        if (theDay !== undefined) {
          const star = mine(theDay.star);
          if (allowance.is_star !== star)
            find("world", `${where}.is_star`, "not whether the day is the viewer's own (T17)");
          const limits = [allowance.limit, allowance.photo_limit, allowance.external_limit];
          const role = star ? [6, 6, 2] : [3, 2, 1];
          if (limits.some((limit, index) => limit !== role[index]))
            find("world", where, "not the limits of the viewer's own role in the day (T17)");
        }
      }
    }
    if (isObject(node.viewer) && walked.names.get(`${at}.viewer`) === "ViewerDay" && day !== undefined) {
      const theDay = world.days.get(day);
      if (theDay !== undefined) {
        if (node.viewer.is_star !== mine(theDay.star))
          find("world", `${at}.viewer.is_star`, "not whether the day is the viewer's own");
        const current = reader
          .intervalsIn(theDay.club)
          .map((interval) => world.members.get(interval))
          .find((member) => member?.leftAt === null);
        if (current !== undefined && node.viewer.joined_later !== before(theDay.collectingFrom, current.joinedAt))
          find(
            "world",
            `${at}.viewer.joined_later`,
            "not whether the viewer's membership began after the day started collecting (T15)",
          );
      }
    }
    if (node.stage === "revealed" && !reader.opened(day)) find("world", at, "a revealed day before it opens (T10)");
  }

  // keys: nothing that names media, a count, a total, a hidden flag, a position, a size, a preview or a
  // time, but inside what has opened, the viewer's own card, the viewer's own highlight pointer
  // (HighlightPointer, held to the viewer's own drop above) and the keys served for a reason.
  const opened = (node: JsonObject) =>
    (node.view === "revealed" && reader.opened(reader.drop(node.id)?.day)) ||
    (node.stage === "revealed" && isObject(node.occurrence) && reader.opened(node.occurrence.id));
  const keys = (value: unknown, at: string): void => {
    if (Array.isArray(value)) {
      for (const [index, item] of value.entries()) keys(item, `${at}[${String(index)}]`);
    } else if (isObject(value) && !opened(value) && !ownCards.has(value)) {
      const served = SERVED_FOR_A_REASON[walked.names.get(at) ?? ""] ?? [];
      for (const [key, child] of Object.entries(value)) {
        const path = `${at}.${key}`;
        if (
          neverKey(key) &&
          !served.includes(key) &&
          walked.names.get(path) !== "HighlightPointer" &&
          !ownLinkUrls.has(path) &&
          !ownUploadUrls.has(path)
        )
          find(
            "keys",
            path,
            "a key that names a URL, token, provider, dimension, colour, highlight, count, position, size, preview or time (T10)",
          );
        keys(child, path);
      }
    }
  };
  keys(body, "$");

  // values: text people wrote is the viewer's to read, as the world stored it, and is served as
  // written, but a caption holding its own drop's kept-back values before it opens; anything else
  // holds no URL or storage path and no text people wrote that the viewer may not read; nothing the
  // world keeps back but a drop's own once it has opened to this viewer, and no id the viewer may
  // not see outside what the world check judged; a cursor is base64url and decodes to no readable key.
  for (const [value, at] of strings(body)) {
    const name = walked.names.get(at);
    if (name !== undefined && PEOPLE_TEXT.has(name)) {
      if (reader.texts.has(value)) {
        // T13 refuses only a caption holding its own drop's source URL, at write: a caption served as
        // stored still fails holding its own drop's kept-back values (its post id, say) until that
        // drop has opened to the viewer, its author included, as every kept-back value does.
        if (name === "Caption")
          for (const [canary, drops] of world.canaries) {
            if (!value.includes(canary)) continue;
            for (const id of drops) {
              if (world.drops.get(id)?.caption === value && !reader.shown([id]))
                find("values", at, "a caption holding its own drop's kept-back value (T13, Q07)");
            }
          }
        continue;
      }
      find("values", at, "text people wrote that isn't the viewer's to read");
    } else {
      if (!ownLinkUrls.has(at) && !ownUploadUrls.has(at)) noLinks(value, at);
      for (const text of reader.hidden) {
        if (text.length >= SHORTEST_TEXT && value.includes(text))
          find("values", at, "text people wrote that the viewer may not read, inside another value");
      }
    }
    if (judged.has(at)) {
      for (const [canary, drops] of world.canaries) {
        if (value.includes(canary) && !reader.shown(drops)) find("values", at, "a value the world keeps back (Q07)");
      }
    } else {
      // A signed upload's URL names its own upload's object, and nothing else the world keeps back.
      const own = ownUploadUrls.get(at);
      keptBack(own === undefined ? value : value.replace(`/uploads/${own}?`, "/uploads/?"), at);
    }
    if (name === "Cursor") {
      const { bytes, canonical } = decodeCursor(value);
      if (!canonical) find("shape", at, "a cursor that isn't base64url (the contract's Cursor)");
      for (const reason of [...readableKey(bytes, reader), ...ownTextKey(value, reader)])
        find("shape", at, `a cursor that ${reason}: a readable key (the contract's Cursor; T10, T15)`);
      const decoded = bytes.toString("latin1");
      for (const run of decoded.match(URL_RUN) ?? []) noLinks(run, `${at} (decoded)`, LINK_MARKS);
      noLinks(decoded, `${at} (decoded)`, PATH_MARKS);
      keptBack(decoded, `${at} (decoded)`);
      for (const [index, shifted] of shiftedBytes(value).entries()) {
        const from = `from its character ${String(index + 2)}`;
        const shiftedText = shifted.toString("latin1");
        for (const reason of marksIn(shifted, reader))
          find(
            "shape",
            at,
            `a cursor that ${reason}, decoded ${from}: a readable key (the contract's Cursor; T10, T15)`,
          );
        noLinks(shiftedText, `${at} (decoded ${from})`, PATH_MARKS);
        keptBack(shiftedText, `${at} (decoded ${from})`);
      }
    }
  }
  return findings;
}

/**
 * The messages a line of the API's log has, and the keys each line with that message may have besides pino's level,
 * time and message: services/api/src/logging.ts says "a line's message is the fixed string our code or Fastify
 * passes". The request line's, with the request's random id, its operation or the preflight's, its status and its
 * milliseconds (logging.ts requestLine); each failure's, with the request's id and, where it writes one, the error's
 * class and code or the sign-in keys' trouble ("database slow" writes neither: health.ts, session.ts, media/uploads.ts,
 * app.ts `failed`), and the failure counts', written
 * outside a request with the error and how many failures it kept (failure-count.ts, PR #153); logging.ts's own, for
 * a line that passes an error and no message (ERROR_MESSAGE: Fastify's warning of a second `reply.send`, `reply.js`,
 * in a request, and its line for an `onListen` hook that failed, `hooks.js`, outside one) and for Fastify's warning of
 * an answer sent after one went out (REPLY_SENT_MESSAGE, whose rest quotes the URL and is cut); and Fastify's for a request refused
 * while the server closes (`log-controller.js` serviceUnavailable, whose `res` the logger's serializer drops). Fastify's
 * other messages are left out: its request lines are off (`disableRequestLogging`); the line for the address it
 * listens on holds a URL and comes only from `listen`, which no test whose lines the check reads calls; and the rest
 * come from paths the API doesn't take: a stream, a HEAD route, an `onRequestAborted` hook, a promise that fails after
 * its handler answered (`wrap-thenable.js`), a 404 inside the 404 handler, and Fastify's own bugs (`four-oh-four.js`).
 * A message not on the list fails, so a later line that builds its message from what it handles (a template with a
 * value in it) fails the check wherever a test meets it (the slice's narrow check of its first review's fixes); and a
 * key fails on a line whose message the API never writes it with, so `kept`, a number that could hold a phone number
 * or a location, goes only on the failure counts' line (the slice's narrow check of its third commit, S1). A key left
 * out writes nothing; log-lines.test.ts pins the real lines whole.
 */
export const LOG_LINES: ReadonlyMap<string, ReadonlySet<string>> = new Map([
  ["request", new Set(["reqId", "op", "preflight", "status", "ms"])],
  ["failure not counted", new Set(["err", "kept"])],
  ["database slow", new Set(["reqId"])],
  ["database unreachable", new Set(["reqId", "err"])],
  ["sign-in keys unavailable", new Set(["reqId", "trouble"])],
  ["storage unavailable", new Set(["reqId", "err"])],
  ["database out of time", new Set(["reqId", "err"])],
  ["request failed", new Set(["reqId", "err"])],
  ["error", new Set(["reqId", "err"])],
  ["Reply was already sent", new Set(["reqId"])],
  ["request aborted - refusing to accept new requests as server is closing", new Set(["reqId"])],
]);

/** Every message of LOG_LINES. */
export const LOG_MESSAGES: ReadonlySet<unknown> = new Set(LOG_LINES.keys());

/** pino's keys, which every line has. */
export const PINO_KEYS: ReadonlySet<string> = new Set(["level", "time", "msg"]);

/** Every key a line of the API's log has: pino's and each message's own (LOG_LINES). */
export const LOG_KEYS: ReadonlySet<string> = new Set([
  ...PINO_KEYS,
  ...[...LOG_LINES.values()].flatMap((keys) => [...keys]),
]);

/** A whole number of 0 or more, as pino's time, a duration and a count are. */
const isCount = (value: unknown): boolean => Number.isSafeInteger(value) && (value as number) >= 0;

/** pino's levels, as numbers (no `formatters.level` in logging.ts changes them). */
const PINO_LEVELS: ReadonlySet<unknown> = new Set([10, 20, 30, 40, 50, 60]);

/** The contract's operation ids: the only `op` and `preflight` a route's config gives (services/api/src/app.ts buildApp). */
const OPERATION_IDS: ReadonlySet<unknown> = new Set(OPERATIONS.map((operation) => operation.id));

/** The five words of the sign-in keys' trouble (services/api/src/identity/token.ts `Trouble`; session.ts logs it). */
export const TROUBLES: ReadonlySet<unknown> = new Set(["unreachable", "timeout", "malformed", "empty", "paused"]);

/**
 * The classes of the errors a line of the API's log names (services/api/src/logging.ts safeError writes a class's
 * name, an error's `name`): safeError's own `unknown`, for a thrown value with no name it keeps; the language's own
 * error classes; Node's and the DOM's `AbortError` and `TimeoutError`, for a call aborted or out of time; postgres.js's
 * `PostgresError`, and the two names its `Errors.notSupported` gives an error after the protocol message it can't read
 * (`NegotiateProtocolVersion`, `FunctionCallResponse`); Fastify's `FastifyError`; and the code's own (@tadayo/domain's
 * Fault, InputFault, RangeFault and Refused, services/api's KeysUnavailable and StorageUnavailable; the slice's narrow
 * check of its fourth commit, nit 3). A class's name is the code's, never a
 * request's, but safeError keeps any identifier, so a single word (a name) would pass its form; only these pass here
 * (the slice's narrow check of its third commit, S4). A class added to the code that a test logs fails here until it is
 * added.
 */
export const ERROR_CLASSES: ReadonlySet<unknown> = new Set([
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
]);

/**
 * The forms of the codes a line of the API's log names, each within safeError's 64 characters:
 * - Postgres's SQLSTATE, five digits and capital letters (`23505`, `57P01`);
 * - a capitals' code, as Node's, Fastify's, postgres.js's, undici's, jose's and the contract's are: words of capital
 *   letters and digits joined by one _ each, from a letter, holding six digits at most (`ECONNREFUSED`, `E2BIG`,
 *   `ERR_INVALID_URL`, `ERR_OSSL_X509_KEY_VALUES_MISMATCH`, `FST_ERR_CTP_INVALID_MEDIA_TYPE`, `CONNECTION_CLOSED`,
 *   `VERSION_CONFLICT`);
 * - the four codes Node gives OpenSSL's errors that hold more than six digits, written out whole in
 *   LONG_OPENSSL_CODES (below): of 5,532 real codes (Node's, the libraries' and the contract's; Node 26's names for
 *   its OpenSSL 3.5.9's errors, as src/crypto/crypto_util.cc and src/crypto/crypto_tls.cc make them, and for its
 *   certificate checks, as deps/ncrypto/ncrypto.cc does), the only four, so these forms refuse none of them. Whole,
 *   because a library's name read beside digits joins them: `ERR_OSSL_X509V3_550100` spells a whole phone number
 *   (docs/plans/api-b2-log-value-types.md sections 11 to 14);
 * - the code's own site code: words of small letters joined by _, then _ and a number of one to three digits, 32
 *   characters at most (`propose_roster_6`), as every site code the API, the worker and the domain write is (the walk
 *   of their sites in scanner.test.ts). That is narrower than packages/domain/src/fault.ts SITE_CODE, which also takes
 *   a digit in a word, _ twice and a longer number, so a site code with one fails here, and in that walk, until this
 *   widens.
 * safeError keeps any code of letters, digits and _, so a phone number or a location in digits and _ would pass its
 * form. These take six digits at most in a capitals' code, five in SQLSTATE's, three in a site code's number and
 * none beside the four OpenSSL codes written out, so a whole phone number, or a location written with seven digits
 * or more, fails however its digits are split (`TEL_15_55_55_50_10_0`, `N37_7_W122_4`, `tel_15_55_55_50_10_0`,
 * `ERR_OSSL_X509V3_550100`: the slice's narrow checks of its third to eighth commits). What still passes, as a code of
 * the API's would look: any words in capitals or as a site code, a name, a place, an email spelled out or a text of
 * the world in capitals among them (`DEBBY_OKAFOR`, `debby_okafor_1`, `ANA_AT_EXAMPLE_DOT_INVALID`), and so a
 * provider's key id or a one-time password's secret in capitals, which hold few digits; up to six digits in capitals,
 * as part of a phone number (`TEL_550100`) or a location written with six digits or fewer (`N37_W122` to the whole
 * degree, `N48_8_E2_3` to a tenth, `N6_45_E3_39` to a hundredth); and five digits or capitals (`94110`, as a ZIP code
 * is). safeError takes a code from the error thrown, never from a request.
 */
const ERROR_CODE_FORMS: readonly RegExp[] = [
  /^[0-9A-Z]{5}$/,
  /^(?!(?:[^0-9]*[0-9]){7})[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,
  /^(?=.{1,32}$)[a-z]+(?:_[a-z]+)*_[0-9]{1,3}$/,
];

/**
 * The four real codes that hold more than six digits, seven and eight, so the capitals' form refuses them: Node's
 * names for OpenSSL's general reasons "X509 lib" and "X509V3 lib" raised in the X509 or X509V3 library, and for an
 * error the X509V3 library raises with no reason, which OpenSSL names by the library itself, "X509 V3 routines"
 * (crypto/err/err.c ERR_reason_error_string). Written out, so no value rides in them, and pinned whole in
 * scanner.test.ts (the slice's narrow check of its eighth commit).
 */
export const LONG_OPENSSL_CODES: ReadonlySet<string> = new Set([
  "ERR_OSSL_X509_X509V3_LIB",
  "ERR_OSSL_X509V3_X509_LIB",
  "ERR_OSSL_X509V3_X509V3_LIB",
  "ERR_OSSL_X509V3_X509_V3_ROUTINES",
]);
const isErrorCode = (value: unknown): boolean =>
  typeof value === "string" &&
  value.length <= 64 &&
  (LONG_OPENSSL_CODES.has(value) || ERROR_CODE_FORMS.some((form) => form.test(value)));

/**
 * The one kind of value the API writes under each key of LOG_KEYS but `reqId`, whose form is checked instead
 * (REQUEST_ID): a description, as a problem names it, and its test. A number can't hold text people wrote, but
 * it can hold what a person gave the app (a photo's location), so a number, object or array goes only where the
 * API writes one (PR #174's second review; docs/plans/api-b2-log-value-types.md); and where the API writes a
 * word of a fixed list (an operation id, a trouble, a message, an error's class), only such a word goes, so a
 * location or a phone number written as text can't pass there either (the slice's first review, S3, and its narrow
 * checks). An error's code is held to the forms of the codes the API meets (ERROR_CODE_FORMS, LONG_OPENSSL_CODES).
 */
export const LOG_KINDS: ReadonlyMap<string, readonly [string, (value: unknown) => boolean]> = new Map([
  ["level", ["one of pino's levels (10, 20, 30, 40, 50 or 60)", (value: unknown) => PINO_LEVELS.has(value)]],
  ["time", ["a whole number of 0 or more", isCount]],
  ["msg", ["one of the messages the API writes", (value: unknown) => LOG_MESSAGES.has(value)]],
  ["op", ["one of the contract's operation ids", (value: unknown) => OPERATION_IDS.has(value)]],
  ["preflight", ["one of the contract's operation ids", (value: unknown) => OPERATION_IDS.has(value)]],
  [
    "status",
    [
      "an HTTP status, a whole number from 100 to 599",
      (value: unknown) => Number.isInteger(value) && (value as number) >= 100 && (value as number) <= 599,
    ],
  ],
  ["ms", ["a whole number of 0 or more", isCount]],
  [
    "err",
    [
      "one of the error classes the API meets and its code, if it has one, in one of their codes' forms, and nothing else",
      // services/api/src/logging.ts safeError, held to the classes and codes the API meets.
      (value: unknown) =>
        isObject(value) &&
        ERROR_CLASSES.has(value["type"]) &&
        (!("code" in value) || isErrorCode(value["code"])) &&
        Object.keys(value).every((key) => key === "type" || key === "code"),
    ],
  ],
  [
    "trouble",
    [
      "one of the sign-in keys' troubles (unreachable, timeout, malformed, empty or paused)",
      (value: unknown) => TROUBLES.has(value),
    ],
  ],
  ["kept", ["a whole number of 0 or more", isCount]],
]);

/**
 * A request's id as the API makes it (services/api/src/logging.ts requestId, Fastify's genReqId with
 * requestIdHeader off; its own test pins this form): 12 random bytes in base64url, never the caller's
 * header, so it carries nothing anyone wrote. A line's `reqId` of any other form is none the API makes.
 */
export const REQUEST_ID = /^[A-Za-z0-9_-]{16}$/;

/** A JSON Web Token, as a session's bearer token is: a header and a body in base64url, each from `{"`. */
const JWT = /eyJ[A-Za-z0-9_-]+\.eyJ/;

/** Every text people wrote in `world`: captions, comments, names, a club's name and labels, an invitation's names. */
export function worldTexts(world: WorldFacts): string[] {
  const texts: string[] = [];
  for (const drop of world.drops.values()) {
    if (drop.caption !== null) texts.push(drop.caption);
    texts.push(...drop.comments);
  }
  for (const member of world.members.values()) if (member.name !== null) texts.push(member.name);
  for (const club of world.clubs.values()) texts.push(club.name, ...club.labels.keys());
  for (const account of world.accounts.values()) if (account.name !== null) texts.push(account.name);
  for (const invitation of world.invitations.values()) {
    texts.push(invitation.clubName, ...(invitation.roster ?? []));
    if (invitation.inviterName !== null) texts.push(invitation.inviterName);
  }
  return texts;
}

/**
 * A log string this long or longer is looked for inside text people wrote too, as a text cut short or
 * trimmed (the round-2 review: `Saturday` from the club "Saturday People"). A shorter one could be a word
 * of the log's own (`request`) inside an ordinary sentence.
 */
const SHORTEST_CUT = 8;

/**
 * A run of text people wrote this long is looked for anywhere inside a longer log string too, a text cut
 * short with other words around it (the round-3 review: `caption=rom Ben's pho`). Longer than SHORTEST_CUT,
 * so a random value of the log's own (a request's id) can't hold one by chance.
 */
const SHORTEST_RUN = 12;

/** `found`'s list under `key`, with `value` added. */
function listed(found: Map<string, string[]>, key: string, value: string): void {
  const list = found.get(key);
  if (list === undefined) found.set(key, [value]);
  else list.push(value);
}

/**
 * Strings a log line must not hold, each indexed by its first SHORTEST_TEXT characters, so a line's few
 * short values are read against tens of thousands of them in a few lookups each (the privacy matrix reads
 * every line, at the end against all it gathered). Each is looked for in any case and also as JSON escapes
 * it inside another string (a body logged whole holds a caption's `"` as `\"`: the round-2 review). With
 * `cuts`, each is also indexed by every SHORTEST_TEXT characters inside it, so a value of SHORTEST_CUT
 * characters or more that is part of one counts too, and by every SHORTEST_RUN characters inside it, so a
 * run of that many of one anywhere inside a longer value counts in one exact lookup for each place in the
 * value (the round-4 review: looking each place's run up by its first characters and then inside every
 * text that has them cost a leaking body thousands of searches at each place, since the worlds' texts
 * share their wording); text people wrote has it, while tokens and kept-back values, long random strings
 * by the thousand, aren't cut where the API could carry them.
 */
export class Needles {
  readonly #needles = new Set<string>();
  /** Each needle's forms, lower case, with the needle they are of. */
  readonly #forms = new Map<string, string>();
  readonly #short: string[] = [];
  readonly #byStart = new Map<string, string[]>();
  readonly #byInside: Map<string, string[]> | undefined;
  readonly #byRun: Map<string, string[]> | undefined;

  constructor(needles: Iterable<string> = [], options: { readonly cuts?: boolean } = {}) {
    this.#byInside = options.cuts === true ? new Map() : undefined;
    this.#byRun = options.cuts === true ? new Map() : undefined;
    for (const needle of needles) this.add(needle);
  }

  get size(): number {
    return this.#needles.size;
  }

  add(needle: string): this {
    if (needle === "" || this.#needles.has(needle)) return this;
    this.#needles.add(needle);
    for (const form of new Set([needle, JSON.stringify(needle).slice(1, -1)].map((one) => one.toLowerCase()))) {
      if (this.#forms.has(form)) continue;
      this.#forms.set(form, needle);
      if (form.length < SHORTEST_TEXT) {
        this.#short.push(form);
        continue;
      }
      listed(this.#byStart, form.slice(0, SHORTEST_TEXT), form);
      if (this.#byInside !== undefined && form.length > SHORTEST_CUT) {
        const starts = new Set<string>();
        for (let at = 0; at + SHORTEST_TEXT <= form.length; at += 1) starts.add(form.slice(at, at + SHORTEST_TEXT));
        for (const start of starts) listed(this.#byInside, start, form);
      }
      // A form of SHORTEST_RUN characters or fewer inside a value is found whole, by its start.
      if (this.#byRun !== undefined && form.length > SHORTEST_RUN) {
        const runs = new Set<string>();
        for (let at = 0; at + SHORTEST_RUN <= form.length; at += 1) runs.add(form.slice(at, at + SHORTEST_RUN));
        for (const run of runs) listed(this.#byRun, run, form);
      }
    }
    return this;
  }

  /**
   * The needles `value` holds, in any case: `value` itself, and each of SHORTEST_TEXT characters or more
   * inside it; with `shortInside`, each shorter one inside it too; and, with `cuts`, each that holds
   * `value` when it has SHORTEST_CUT characters or more, and each that holds a run of SHORTEST_RUN
   * characters of it.
   */
  within(value: string, shortInside: boolean): string[] {
    const found = new Set<string>();
    this.#scan(value, shortInside, (form) => {
      found.add(this.#forms.get(form) ?? form);
      return false;
    });
    return [...found];
  }

  /** Whether `value` holds any needle as `within` finds them, stopping at the first (the round-4 review). */
  holds(value: string, shortInside: boolean): boolean {
    let held = false;
    this.#scan(value, shortInside, () => {
      held = true;
      return true;
    });
    return held;
  }

  /**
   * Whether `value`, a random value of the log's own (a request's id: REQUEST_ID), holds a needle where
   * chance doesn't put one: `value` itself, each of SHORTEST_RUN characters or more inside it, and, with
   * `cuts`, each that holds `value` or a run of SHORTEST_RUN characters of it. A shorter needle of the
   * value's alphabet can turn up inside a random id by chance (main's ci run 46581979738: a text of 6
   * letters lands inside 16 random base64url characters about once in 100 million ids, so inside one of a
   * matrix run's million ids about once in 90 runs), so it is looked for there only whole.
   */
  holdsInRandom(value: string): boolean {
    let held = false;
    this.#scan(
      value,
      false,
      () => {
        held = true;
        return true;
      },
      SHORTEST_RUN,
    );
    return held;
  }

  /**
   * Each form `within` finds in `value`, given to `take`, until `take` says to stop: the exact lookups
   * first, so a value that holds text people wrote stops at its first run of it, before the searches
   * that pay at each place where many texts start alike. A form of SHORTEST_TEXT characters or more but
   * shorter than `shortest` isn't looked for inside `value` at all (holdsInRandom passes SHORTEST_RUN), and
   * one shorter than SHORTEST_TEXT only with `shortInside`.
   */
  #scan(value: string, shortInside: boolean, take: (form: string) => boolean, shortest = SHORTEST_TEXT): void {
    const lower = value.toLowerCase();
    if (this.#forms.has(lower) && take(lower)) return;
    if (this.#byRun !== undefined)
      for (let at = 0; at + SHORTEST_RUN <= lower.length; at += 1)
        for (const form of this.#byRun.get(lower.slice(at, at + SHORTEST_RUN)) ?? []) if (take(form)) return;
    for (let at = 0; at + SHORTEST_TEXT <= lower.length; at += 1)
      for (const form of this.#byStart.get(lower.slice(at, at + SHORTEST_TEXT)) ?? [])
        if (form.length >= shortest && lower.startsWith(form, at) && take(form)) return;
    if (this.#byInside !== undefined && lower.length >= SHORTEST_CUT)
      for (const form of this.#byInside.get(lower.slice(0, SHORTEST_TEXT)) ?? [])
        if (form.includes(lower) && take(form)) return;
    if (shortInside) for (const form of this.#short) if (lower.includes(form) && take(form)) return;
  }
}

/** What a log must never hold, gathered from every world the matrix made: T52 has no viewer. */
export interface LogFacts {
  /** Text people wrote: in the worlds, and in the requests (a caption a refused commit carried); with `cuts`. */
  readonly texts: Needles;
  /** Values the worlds keep back (their canaries). */
  readonly keptBack: Needles;
  /** The tokens and secrets the requests carried and the answers gave (a bearer token, a link's token). */
  readonly secrets: Needles;
  /**
   * Every request id the app's own generator made while the lines were written: the matrix wraps the
   * instance's genReqId before it is ready, so production's generator (services/api/src/logging.ts
   * requestId) still makes each one, and records it as it is made.
   */
  readonly made: ReadonlySet<string>;
}

/**
 * The path of the first key `text` writes twice in one JSON object (`$.op`, `$.err.type`, `$.trouble[0].code`,
 * as `strings` writes paths), its two spellings compared as JSON reads them, or undefined. `text` is JSON that
 * JSON.parse has read: JSON.parse keeps a repeated key's last value and drops the others, and pino writes a
 * logger's bindings before a line's own fields of the same name (PR #173's review of `e5ea2fe`, P9).
 */
function repeatedKey(text: string): string | undefined {
  // Each object or array the walk is inside: an object's keys so far and the last one, an array's index.
  const within: { readonly keys: Set<string> | undefined; readonly at: string; key: string; index: number }[] = [];
  const here = (): string => {
    const inside = within.at(-1);
    if (inside === undefined) return "$";
    return inside.keys === undefined ? `${inside.at}[${String(inside.index)}]` : `${inside.at}.${inside.key}`;
  };
  let keyNext = false;
  for (let at = 0; at < text.length; at += 1) {
    const mark = text[at];
    if (mark === '"') {
      let end = at + 1;
      while (end < text.length && text[end] !== '"') end += text[end] === "\\" ? 2 : 1;
      const inside = within.at(-1);
      if (keyNext && inside?.keys !== undefined) {
        const key = JSON.parse(text.slice(at, end + 1)) as string;
        if (inside.keys.has(key)) return `${inside.at}.${key}`;
        inside.keys.add(key);
        inside.key = key;
        keyNext = false;
      }
      at = end;
    } else if (mark === "{" || mark === "[") {
      within.push({ keys: mark === "{" ? new Set() : undefined, at: here(), key: "", index: 0 });
      keyNext = mark === "{";
    } else if (mark === "}" || mark === "]") {
      within.pop();
      keyNext = false;
    } else if (mark === ",") {
      const inside = within.at(-1);
      if (inside?.keys === undefined) {
        if (inside !== undefined) inside.index += 1;
      } else keyNext = true;
    }
  }
  return undefined;
}

/** Each key of every object inside `value`, below its top level, with the path of the object that holds it. */
function* innerKeys(value: unknown, at = "$", top = true): Generator<[string, string]> {
  if (Array.isArray(value)) {
    for (const [index, item] of value.entries()) yield* innerKeys(item, `${at}[${String(index)}]`, false);
  } else if (isObject(value)) {
    for (const [key, child] of Object.entries(value)) {
      if (!top) yield [key, at];
      yield* innerKeys(child, `${at}.${key}`, false);
    }
  }
}

/**
 * What is wrong with one line of the API's log (T52, T16; the outside audit's A14): it is a JSON object
 * with a message, only LOG_KEYS at its top level and only those its message's line has (LOG_LINES), each value of its
 * key's kind (LOG_KINDS: the API writes a number only as pino's level and time, a status, a duration and a count, an
 * object only as an error's class and code, and an operation id, a trouble, a message or an error's class only as a
 * word of its list), and no key written twice
 * in any of its objects (repeatedKey: the check reads the value JSON.parse keeps, so a value it drops would go
 * unread), and no string anywhere in it, a value or a key below its top level (innerKeys), holds text people wrote
 * (whole, one of 6 characters or more inside it, a value of 8 characters or more that is part of one, or a
 * run of 12 of one inside a longer value: Needles), a value a world keeps back, a request's token or any
 * JSON Web Token, a URL, a storage path or a provider's host (NEVER_VALUE, the values check's own marks),
 * in any case and as JSON escapes them. Its `reqId`, when it has one, has the form the API makes
 * (REQUEST_ID) and is one the app's own generator made (`facts.made`), so it came from random bytes and
 * nowhere else; only then is a text shorter than 12 characters, which chance can put inside a random id,
 * looked for in it only whole (Needles.holdsInRandom). Any other `reqId`, whatever wrote it, is refused and
 * read as any other value. A log carries no content to anyone, so nothing here depends on who asked.
 */
export function logProblems(line: string, facts: LogFacts): string[] {
  let entry: unknown;
  try {
    entry = JSON.parse(line);
  } catch {
    return ["a line that isn't JSON"];
  }
  if (!isObject(entry)) return ["a line that isn't a JSON object"];
  const problems: string[] = [];
  const twice = repeatedKey(line);
  if (twice !== undefined) problems.push(`a key written twice at ${twice}`);
  if (!("msg" in entry)) problems.push("a line with no message");
  // The keys a line with this message may have, when it is one the API writes; any other message is refused below.
  const message = entry["msg"];
  const own = typeof message === "string" ? LOG_LINES.get(message) : undefined;
  for (const [key, value] of Object.entries(entry)) {
    if (!LOG_KEYS.has(key)) problems.push(`a key the API's log doesn't write: ${key}`);
    else if (own !== undefined && !own.has(key) && !PINO_KEYS.has(key))
      problems.push(`a key the API doesn't write with the message ${JSON.stringify(message)}: ${key}`);
    const kind = LOG_KINDS.get(key);
    if (kind !== undefined && !kind[1](value)) problems.push(`a value at $.${key} that isn't ${kind[0]}`);
  }
  const id = entry["reqId"];
  const formed = typeof id === "string" && REQUEST_ID.test(id);
  const random = typeof id === "string" && formed && facts.made.has(id);
  if ("reqId" in entry && !formed) problems.push("a request id the API doesn't make at $.reqId");
  else if ("reqId" in entry && !random)
    // Of the right form, but not made by the generator: a binding or a line's own fields wrote it.
    problems.push("a request id the app's generator didn't make at $.reqId");
  // `where` says where `value` is: `at $.op` for a value, `in a key of $.trouble` for a key of that object.
  const read = (value: string, where: string, wrote: boolean): void => {
    if (wrote) problems.push(`text people wrote ${where} (T52)`);
    if (facts.keptBack.holds(value, true)) problems.push(`a value the world keeps back ${where}`);
    if (facts.secrets.holds(value, true)) problems.push(`a request's or answer's token ${where} (T52)`);
    if (JWT.test(value)) problems.push(`a token ${where} (T52)`);
    for (const pattern of NEVER_VALUE)
      if (pattern.test(value)) problems.push(`a URL, storage path or provider host ${where}: ${pattern.source}`);
  };
  for (const [value, at] of strings(entry))
    // An id made from random bytes can hold a short text of its alphabet by chance: Needles.holdsInRandom.
    read(
      value,
      `at ${at}`,
      random && at === "$.reqId" ? facts.texts.holdsInRandom(value) : facts.texts.holds(value, false),
    );
  // The top level's keys are LOG_KEYS' words or refused above; a key below it can hold any text (PR #174's review, F2).
  for (const [key, at] of innerKeys(entry)) read(key, `in a key of ${at}`, facts.texts.holds(key, false));
  return problems;
}
