// The lines the API writes when its database, its sign-in keys or Storage fail, or its server closes, read by the log
// check as the API really writes them (scanner.ts logProblems; T52, T16; the outside audit's A14). The matrix's
// database, sign-in keys and Storage always answer, and its server is never closed under a request, so its log holds
// no line for keys that can't be read, a database out of time, unreachable or slow, Storage out of reach, a failure
// count that couldn't be written, or a request refused while the server closes. Until this file the check met those
// lines only as copies written into scanner.test.ts, which is how failure-count.ts's `kept` went unread from PR #153
// to api/b2-log-value-types (that slice's first review, S2). Here the real app (`buildApp`), with a fake database,
// fake sign-in and fake Storage, takes one request down each of those paths, at the most verbose level a deployment
// can set (`trace`), and every line it writes must pass the check whole and is pinned whole, in order, so a line added
// on these paths, a key added to one, or a line written twice is met here (the slice's narrow check of its third
// commit, S1). Not here: the line for the address the
// server listens on (only `listen` writes it, and it holds a URL, which the check refuses: the slice's plan, section
// 2), a retry of the failure counts' write (30 s later), and an upload's completion when Storage fails, which writes
// the same line as its signing. No database: it runs in the `privacy` step beside the matrix, and alone.

import { buildApp, KeysUnavailable, type ApiSql } from "@tadayo/api";
import { fakeStorage } from "@tadayo/api/testing";
import type { Account, Clock, MadeUpload, ToSign } from "@tadayo/domain";
import { Fault } from "@tadayo/domain/fault";
import type { FastifyInstance, InjectOptions } from "fastify";
import { IncomingMessage, ServerResponse } from "node:http";
import { Socket } from "node:net";
import { describe, expect, it, vi } from "vitest";
import { logProblems, Needles, TROUBLES, type LogFacts } from "./scanner.ts";

/** The sign-in keys' troubles, every one: a trouble added to services/api/src/identity/token.ts or taken out fails the typecheck here. */
type Trouble = ConstructorParameters<typeof KeysUnavailable>[0];
const EVERY_TROUBLE: Readonly<Record<Trouble, true>> = {
  unreachable: true,
  timeout: true,
  malformed: true,
  empty: true,
  paused: true,
};

/** Text a person wrote, in each error's message: the API's lines must never hold it (T52). */
const EMAIL = "ana@example.invalid";
const CLUB = "Saturday People at the lake";
const WRITTEN = [EMAIL, CLUB];
const READY: Account = {
  id: "acct_log_lines",
  state: "active",
  displayName: "Ana",
  ageConfirmed: true,
  version: 0,
  avatarVersion: null,
};

/** A connection Postgres cut off, as the failure counts' write meets it (failure-count.ts), from postgres.js. */
const cutOff = Object.assign(new Error(`terminating connection due to administrator command: ${EMAIL}`), {
  name: "PostgresError",
  code: "57P01",
});
/**
 * The longest code services/api/src/logging.ts safeError keeps, 64 characters, in the form of Node's and Fastify's
 * codes, which the check takes to 64 too; and a class and a code each one character past safeError's longest, which
 * it leaves out, so a logging.ts that kept one more character of either writes another line than the one pinned here.
 */
const LONGEST = { name: "Error", code: `E${"R".repeat(63)}` };
const PAST = { name: `E${"r".repeat(64)}`, code: `E${"R".repeat(64)}` };
/** The object key the server makes for the upload whose signing fails: no line may hold it. */
const OBJECT_KEY = "AbCdEfGhIjKlMnOpQrStUvWxYz012345";
/** A database the health check can't reach. */
const refused = Object.assign(new Error(`connect ECONNREFUSED 10.0.0.7:5432 for ${EMAIL}`), {
  code: "ECONNREFUSED",
});
/** Each way sign-in can fail, by the bearer token the request carries (session.ts installGate; app.ts `failed`). */
const SIGN_IN: Readonly<Record<string, () => Promise<Account | null>>> = {
  ...Object.fromEntries(
    Object.keys(EVERY_TROUBLE).map((trouble) => [
      `token-for-keys-${trouble}`,
      () => Promise.reject(new KeysUnavailable(trouble as Trouble)),
    ]),
  ),
  "token-for-a-statement-past-its-limit": () =>
    Promise.reject(
      Object.assign(new Error(`canceling statement due to statement timeout: ${CLUB}`), {
        name: "PostgresError",
        code: "57014",
      }),
    ),
  "token-for-a-lock-waited-on": () =>
    Promise.reject(
      Object.assign(new Error(`canceling statement due to lock timeout: ${CLUB}`), {
        name: "PostgresError",
        code: "55P03",
      }),
    ),
  "token-for-a-fault": () => Promise.reject(new Fault("propose_roster_6", `the club vanished: ${EMAIL}`)),
  // eslint-disable-next-line @typescript-eslint/prefer-promise-reject-errors -- a thrown value that isn't an Error, on purpose
  "token-for-a-thrown-text": () => Promise.reject(EMAIL),
  "token-for-an-error-named-by-a-person": () =>
    Promise.reject(Object.assign(new Error("x"), { name: `${CLUB}'s error` })),
  "token-for-an-error-at-the-longest-kept": () => Promise.reject(Object.assign(new Error(CLUB), LONGEST)),
  "token-for-an-error-past-the-longest-kept": () => Promise.reject(Object.assign(new Error(CLUB), PAST)),
  "token-for-the-signed-in": () => Promise.resolve(READY),
};

/** The app on fakes: what its log writes, the ids it made, and the switches each path needs. */
async function appOnFakes() {
  const lines: string[] = [];
  const made = new Set<string>();
  const storage = fakeStorage();
  let health: "refused" | "held" = "refused";
  // A route's transaction answers with the next of these, without running; any other runs on `statement`.
  const transactions: MadeUpload[] = [];
  const statement = (template: TemplateStringsArray) => {
    const text = template.join("$");
    if (text.includes("app.failure_counts")) return Promise.reject(cutOff);
    if (text.trim() === "SELECT 1") return health === "held" ? new Promise(() => undefined) : Promise.reject(refused);
    return Promise.reject(new Error("no path of these tests reaches another statement"));
  };
  const sql = Object.assign(statement, {
    end: () => Promise.resolve(),
    begin: (...args: unknown[]) => {
      const answer = transactions.shift();
      if (answer !== undefined) return Promise.resolve(answer);
      return (args.at(-1) as (tx: typeof statement) => Promise<unknown>)(statement);
    },
  }) as unknown as ApiSql;
  const clock = {
    sample: () => Promise.reject(new Error("no path of these tests reads the clock")),
  } as unknown as Clock;
  const app = buildApp({
    sql,
    clock,
    authenticate: (authorization) => {
      const token = authorization?.replace(/^Bearer /, "") ?? "";
      const signIn = SIGN_IN[token];
      return signIn === undefined ? Promise.resolve(null) : signIn();
    },
    storage,
    log: { level: "trace", stream: { write: (line: string) => void lines.push(line) } },
  });
  // As the matrix does: each request id as production's generator makes it, recorded (scanner.ts LogFacts.made).
  const own = (app as FastifyInstance & { readonly genReqId: Parameters<FastifyInstance["setGenReqId"]>[0] }).genReqId;
  app.setGenReqId((request) => {
    const id = own.call(app, request);
    made.add(id);
    return id;
  });
  // A request that reaches the server once it has begun to close, as one pipelined on an open connection does, handed
  // to Fastify as Node's server hands it every request (`app.routing`, the handler `http.createServer` is given). It
  // comes after Fastify's own step of the close, which closes its routes: Fastify adds that step when the app is
  // ready, after this hook, and runs a close's steps last added first.
  let refusedWhileClosing: number | undefined;
  app.addHook("onClose", (_instance, done) => {
    const request = Object.assign(new IncomingMessage(new Socket()), { method: "GET", url: "/v1/health" });
    const response = new ServerResponse(request);
    app.routing(request, response);
    refusedWhileClosing = response.statusCode;
    done();
  });
  await app.ready();
  return {
    closingStatus: () => refusedWhileClosing ?? 0,
    app,
    lines,
    made,
    storage,
    transactions,
    holdHealth: () => {
      health = "held";
    },
  };
}

const signedAs = (token: string, request: InjectOptions = { method: "GET", url: "/v1/me" }): InjectOptions => ({
  ...request,
  headers: { ...request.headers, authorization: `Bearer ${token}` },
});

describe("the API's own lines on the paths the matrix never takes, as the log check reads them (T52, T16)", () => {
  it("names every trouble the sign-in keys can have, and no other", () => {
    expect(new Set(Object.keys(EVERY_TROUBLE))).toEqual(TROUBLES);
  });

  it("writes each failure's line as the check allows it, each pinned whole: its message's keys, values of their kinds, nothing a person wrote", async () => {
    const { app, lines, made, storage, transactions, holdHealth, closingStatus } = await appOnFakes();
    const statuses: number[] = [];
    let closed = false;
    const send = async (request: InjectOptions) => {
      statuses.push((await app.inject(request)).statusCode);
    };
    try {
      // Storage out of reach while an upload signs (media/uploads.ts), first, so its 503 is the first count, whose
      // write the cut-off connection refuses (failure-count.ts): "failure not counted", with the one count it kept.
      transactions.push({ body: {}, toSign: { objectKey: OBJECT_KEY } as ToSign });
      storage.failing(true);
      await send(
        signedAs("token-for-the-signed-in", {
          method: "POST",
          url: "/v1/uploads",
          headers: { "content-type": "application/json", "idempotency-key": "5f1c9a1e-3b0a-4a54-9d0e-0a3a7d5f2c11" },
          payload: JSON.stringify({
            purpose: "drop_photo",
            reservation_id: "rsv_log_lines_1",
            content_type: "image/jpeg",
            byte_size: 2_500_000,
          }),
        }),
      );
      await vi.waitFor(() => {
        expect(lines.some((line) => line.includes('"msg":"failure not counted"'))).toBe(true);
      });
      // Every way sign-in fails: each trouble of the keys, a database out of time either way, and a bug, among them
      // errors whose code is at safeError's longest and whose class and code are one past it (LONGEST, PAST).
      for (const token of Object.keys(SIGN_IN)) if (token !== "token-for-the-signed-in") await send(signedAs(token));
      // The health check: a database it can't reach, then one that doesn't answer within HEALTH_MS.
      await send({ method: "GET", url: "/v1/health" });
      holdHealth();
      await send({ method: "GET", url: "/v1/health" });
      // The browser's preflight, a path nobody routes, and a body Fastify can't read.
      await send({
        method: "OPTIONS",
        url: "/v1/invitations/web-preview",
        headers: { origin: "https://tadayo.app", "access-control-request-method": "GET" },
      });
      await send({ method: "GET", url: `/v1/nowhere/${EMAIL}` });
      await send(
        signedAs("token-for-the-signed-in", {
          method: "POST",
          url: "/v1/uploads",
          headers: { "content-type": "application/json", "idempotency-key": "5f1c9a1e-3b0a-4a54-9d0e-0a3a7d5f2c11" },
          payload: `{"purpose":"${CLUB}`,
        }),
      );
      // A request that reaches the server while it closes (appOnFakes): Fastify refuses it and writes a line of its own.
      closed = true;
      await app.close();
      statuses.push(closingStatus());
    } finally {
      if (!closed) await app.close();
    }
    expect(statuses).toEqual([
      503, 503, 503, 503, 503, 503, 503, 503, 500, 500, 500, 500, 500, 503, 503, 204, 404, 400, 503,
    ]);

    const facts: LogFacts = {
      texts: new Needles(WRITTEN, { cuts: true }),
      keptBack: new Needles([OBJECT_KEY]),
      secrets: new Needles(Object.keys(SIGN_IN)),
      made,
    };
    const read = lines.map((line) => JSON.parse(line) as Record<string, unknown>);
    // Every line passes the check whole.
    expect(
      lines.flatMap((line, at) => logProblems(line, facts).map((problem) => `line ${String(at)}: ${problem}`)),
    ).toEqual([]);
    // The failure counts' line whole: outside a request, so with no id, and only the count it kept and the error's
    // class and code (failure-count.ts; the slice's first review, S2: app.test.ts's `toMatchObject` pins less). Its
    // write runs beside the first request's answer, so its place among the lines is pinned only by `vi.waitFor` above.
    expect(read.filter((entry) => entry["msg"] === "failure not counted")).toEqual([
      {
        level: 40,
        time: expect.any(Number) as unknown,
        err: { type: "PostgresError", code: "57P01" },
        kept: 1,
        msg: "failure not counted",
      },
    ]);
    // Every other line whole, in order: each path's own line, at its level, with only its keys, then the request line
    // of every request the app answered, then Fastify's line for the one it refused while closing, which the logger's
    // serializer writes without its `res`. Each error by its class and code alone: an error with no class safeError
    // keeps is `unknown`, and a code it doesn't keep is left out.
    const inRequest = (level: number, fields: Record<string, unknown>, msg: string) => ({
      level,
      time: expect.any(Number) as unknown,
      reqId: expect.any(String) as unknown,
      ...fields,
      msg,
    });
    const answered = (status: number, route: Record<string, unknown> = {}) =>
      inRequest(30, { ...route, status, ms: expect.any(Number) as unknown }, "request");
    const failed = (err: Record<string, unknown>) => [
      inRequest(50, { err }, "request failed"),
      answered(500, { op: "getMe" }),
    ];
    const outOfTime = (code: string) => [
      inRequest(40, { err: { type: "PostgresError", code } }, "database out of time"),
      answered(503, { op: "getMe" }),
    ];
    expect(read.filter((entry) => entry["msg"] !== "failure not counted")).toEqual([
      inRequest(40, { err: { type: "StorageUnavailable" } }, "storage unavailable"),
      answered(503, { op: "createUpload" }),
      ...[...TROUBLES].flatMap((trouble) => [
        inRequest(50, { trouble }, "sign-in keys unavailable"),
        answered(503, { op: "getMe" }),
      ]),
      ...outOfTime("57014"),
      ...outOfTime("55P03"),
      ...failed({ type: "Fault", code: "propose_roster_6" }),
      ...failed({ type: "unknown" }),
      ...failed({ type: "unknown" }),
      ...failed({ type: LONGEST.name, code: LONGEST.code }),
      ...failed({ type: "unknown" }),
      inRequest(40, { err: { type: "Error", code: "ECONNREFUSED" } }, "database unreachable"),
      answered(503, { op: "getHealth" }),
      inRequest(40, {}, "database slow"),
      answered(503, { op: "getHealth" }),
      answered(204, { preflight: "previewInvitationWeb" }),
      answered(404),
      answered(400, { op: "createUpload" }),
      inRequest(30, {}, "request aborted - refusing to accept new requests as server is closing"),
    ]);
  }, 30_000);
});
