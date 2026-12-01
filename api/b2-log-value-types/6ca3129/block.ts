/**
 * The messages a line of the API's log has, and the keys each line with that message may have besides pino's level,
 * time and message: services/api/src/logging.ts says "a line's message is the fixed string our code or Fastify
 * passes". The request line's, with the request's random id, its operation or the preflight's, its status and its
 * milliseconds (logging.ts requestLine); each failure's, with the request's id and the error's class and code or the
 * sign-in keys' trouble (health.ts, session.ts, media/uploads.ts, app.ts `failed`), and the failure counts', written
 * outside a request with the error and how many failures it kept (failure-count.ts, PR #153); logging.ts's own, for
 * a line that passes an error and no message (ERROR_MESSAGE: Fastify's for an answer sent twice, `reply.js`, or a
 * close's step that failed, `hooks.js`, the second outside a request) and for Fastify's warning of an answer sent
 * after one went out (REPLY_SENT_MESSAGE, whose rest quotes the URL and is cut); and Fastify's for a request refused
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

/** Every key a line of the API's log has: pino's level, time and message, and each message's own (LOG_LINES). */
export const LOG_KEYS: ReadonlySet<string> = new Set([
  "level",
  "time",
  "msg",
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
 * name): safeError's own `unknown`, for a thrown value with no name it keeps; the language's own error classes;
 * postgres.js's `PostgresError` and Fastify's `FastifyError`; and the code's own (@tadayo/domain's Fault, InputFault,
 * RangeFault and Refused, services/api's KeysUnavailable and StorageUnavailable). A class's name is the code's, never a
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
  "PostgresError",
  "FastifyError",
  "Fault",
  "InputFault",
  "RangeFault",
  "Refused",
  "KeysUnavailable",
  "StorageUnavailable",
]);

/**
 * The forms of the codes a line of the API's log names, each within safeError's 64 characters: Postgres's SQLSTATE,
 * five digits and capital letters (`23505`, `57P01`); a capitals' code of letters, digits and _, from a letter, as
 * Node's, Fastify's and postgres.js's are (`ECONNREFUSED`, `ERR_INVALID_URL`, `FST_ERR_CTP_INVALID_MEDIA_TYPE`,
 * `CONNECTION_CLOSED`); and the code's own site code (packages/domain/src/fault.ts SITE_CODE and its 32 characters:
 * `propose_roster_6`). safeError keeps any code of letters, digits and _, so a phone number as digits, a location
 * with _ for its dot and sign, or a name with _ for its space would pass its form; none of them passes these (the
 * slice's narrow check of its third commit, S4). A capitals' code can still spell a word in capitals.
 */
const ERROR_CODE_FORMS: readonly RegExp[] = [
  /^[0-9A-Z]{5}$/,
  /^[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*$/,
  /^(?=.{1,32}$)[a-z][a-z0-9_]*_[0-9]+$/,
];
const isErrorCode = (value: unknown): boolean =>
  typeof value === "string" && value.length <= 64 && ERROR_CODE_FORMS.some((form) => form.test(value));

/**
 * The one kind of value the API writes under each key of LOG_KEYS but `reqId`, whose form is checked instead
 * (REQUEST_ID): a description, as a problem names it, and its test. A number can't hold text people wrote, but
 * it can hold what a person gave the app (a photo's location), so a number, object or array goes only where the
 * API writes one (PR #174's second review; docs/plans/api-b2-log-value-types.md); and where the API writes a
 * word of a fixed list (an operation id, a trouble, a message, an error's class), only such a word goes, so a
 * location or a phone number written as text can't pass there either (the slice's first review, S3, and its narrow
 * checks). An error's code is held to the forms of the codes the API meets (ERROR_CODE_FORMS).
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
