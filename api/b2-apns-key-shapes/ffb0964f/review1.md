Must-fix 0, should-fix 1, nits 4. Review of PR #187, `api/b2-apns-key-shapes` at `b8f00161`, against `origin/main` at `1122f7d4`.

Every probe below ran on Node 26.13.1 with throwaway keys made by `node:crypto`. The scripts are in `/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/keyshape/review1/`:
- `p1.ts`: 61 shapes, run against the branch's reader;
- `p1-main.ts` and `apns-main.ts`: the same shapes against `main`'s reader;
- `p3.ts`: timing on long values;
- `p4.ts`: other key types;
- `p5.ts` and `apns-k6.ts`: K6, the reader with its base64 check removed.

At the end the checkout is clean and still at `b8f00161`.

## Should-fix

### S1. No test pins the base64 check, and the plan, the evidence README and the journal explain its surviving breakage with something that isn't true

**Where:**
- `services/worker/src/apns.ts:109` (`if (!BASE64.test(body)) return undefined;`);
- `services/worker/src/apns.test.ts:573-617` (the refusal cases);
- `docs/plans/api-b2-apns-key-shapes.md:60-61` (section 4);
- the evidence `README.md:11`;
- `docs/JOURNAL.md` 3.2, newest entry, Verified ("K6 ... passed, as the plan expects").

**Scenario:** The records say K6 (the check removed) passes because "what isn't base64 then reaches `createPrivateKey`, which refuses it as `worker_apns_4` all the same, so the check only keeps it from being decoded." That isn't so. Node's `Buffer.from(s, "base64")` is lenient: it skips characters outside the alphabet and also takes base64url. So without the check, a key's base64 with stray characters decodes to the key exactly, and the reader accepts it.

| Value | With the check (branch) | K6 (check removed) |
|---|---|---|
| body + `%` | `worker_apns_4` | accepted |
| body with a `*` inside | `worker_apns_4` | accepted |
| body in base64url | `worker_apns_4` | accepted |
| body in smart quotes | `worker_apns_4` | accepted |
| PEM with a `*` or a zero-width space inside its body | `worker_apns_4` | accepted |
| "this is not a key, nor base64" | `worker_apns_4` | `worker_apns_4` |

So the check is the only thing that refuses those values. None of the test's cases is one of them, so a later edit could drop the check without any test failing. The records also state the wrong reason for it.

**Fix:** Pick one of these.
- Keep the check. Add a refusal case that only the check catches, for example `` `${body.slice(0, 40)}*${body.slice(40)}` `` → `worker_apns_4`, then run K6 again (it should now fail). Correct the K6 sentence in the plan, the evidence README and the next journal entry.
- Or drop the check on purpose, accepting Node's lenient decode (which would also take a smart-quoted or zero-width-spaced body). Say so in the plan, since every accepted value still has to parse as a P-256 private key.

The first matches the PR's aim of accepting nothing that isn't a key.

**How checked:**
- `p5.ts` against `apns-k6.ts`: the branch's file with line 109 deleted.
- `p2.ts`: `Buffer.from` on those values gives the exact DER.
- K6 planted in the checkout: 22 of 22 `apns.test.ts` tests passed, then the file was restored.

## Nits

### N1. A value holding two keys, or a key with extra text or bytes around it, is accepted, and the reader silently uses the first key

**Where:** `services/worker/src/apns.ts:92` and `:107`. The `PEM_KEY` regex isn't anchored, and `createPrivateKey` DER ignores trailing bytes (`:130`).

**Scenario:**
- Leading or trailing text around a PEM block is accepted. This includes `NAME=value` and a JSON object or string that contains the PEM.
- Two PEM keys: the first is read.
- Two bare bodies concatenated: the first is read.
- A body whose DER has extra bytes after it: accepted.

Each accepted value is a genuine P-256 private key; the curve check at `:136` holds. So nothing that isn't a key gets in, and nothing leaks.

`main` already accepted trailing text, two PEM keys and a PEM with trailing DER bytes. New in this branch: leading text, the JSON and env-style wrappers, two bare bodies, and a bare body with trailing bytes.

If the wrong one of two keys comes first, the failure moves from the worker's start (`worker_apns_4`) to Apple's `InvalidProviderToken` on the first push. That is implausible for a single `.p8` paste: pasting the same key twice still reads the right key.

The leniency isn't anchored on purpose, and it should stay: anchoring would refuse zsh's trailing `%` after `cat AuthKey_*.p8`.

**Fix (optional):**
- Refuse a value with more than one `-----BEGIN`.
- Refuse DER whose outer SEQUENCE length isn't the decoded length. This is a two-byte length check.
- Or record this as accepted.

**How checked:** `p1.ts` and `p1-main.ts`, side by side ("two keys", "trailing junk", "leading junk", "body + trailing DER bytes", "JSON object", "env-style").

### N2. Unicode spaces are taken out of the body but not out of the marker lines

**Where:** `services/worker/src/apns.ts:92`. Literal spaces are needed in `BEGIN PRIVATE KEY`, while `:108`'s `\s+` covers only the body.

**Scenario:**
- Accepted: a no-break space (U+00A0) as the line breaks, around the value, or inside the body; a BOM before the value, before a bare body, or inside quotes; U+2028 as the line breaks. `trim()` and `\s` cover U+FEFF and the Zs spaces.
- Refused: a no-break space inside `BEGIN PRIVATE KEY`, as rich text such as Mail or Notes can leave it, gives `worker_apns_4`. So does a zero-width space anywhere, since it isn't `\s`.

Both are unlikely for a `.p8` copied from a plain-text editor into Fly's form, so this is a nit, not a should-fix.

**Fix (cheap and consistent):**
1. Remove `\s` (and optionally `[​-‍⁠]`) from the whole unescaped value first.
2. Then match `/-----BEGIN(EC)?PRIVATEKEY-----([A-Za-z0-9+/=]+)-----END\1PRIVATEKEY-----/` on the stripped text.

That also makes the separate whitespace handling of the body unnecessary.

**How checked:** `p1.ts` ("NBSP in marker words" refused; "NBSP for line breaks", "BOM in quotes + body" and "U+2028 line sep" accepted).

### N3. The refusal test checks only that the message doesn't hold the whole value, though the plan says it holds no part of it

**Where:**
- `services/worker/src/apns.test.ts:616` (`expect(message).not.toContain(value)`);
- `docs/plans/api-b2-apns-key-shapes.md:49` ("its message holding no part of the value").

**Scenario:** Suppose a refusal quoted part of the value, for example `` `…in PEM: ${p8.slice(-12)}` ``. The test would still pass. So would `start.test.ts`, whose guards are the random marker and the words "PRIVATE KEY": neither is in the tail of a bare body.

The code today uses constant messages, so nothing leaks. Only the claim and the guard are weaker than written.

**Fix:** For each code, assert the exact message, for example `expect(message).toBe(MESSAGES[code])`. Since each message is a constant, that makes "no part of the value" true by construction.

**How checked:** Reading the assertion. K7 in the evidence plants the whole value only.

### N4. Records, small inaccuracies

**Where:**
- `docs/plans/api-b2-apns-key-shapes.md:36`: "a key that isn't P-256 is still `worker_apns_5`".
- `docs/JOURNAL.md` 3.2, newest entry, Decisions: "No change to what is refused or logged".
- The plan, `:23-25`.
- The evidence `breakages.log`, K2.

**Scenario:**
1. An RSA key in PKCS #1 markers (`-----BEGIN RSA PRIVATE KEY-----`) was `worker_apns_5` on `main` and is now `worker_apns_4`, and so is any key in markers other than PKCS #8's or SEC 1's. The value is still refused, but it gets the less accurate message. Ed25519, secp256k1, P-384 (PKCS #8, SEC 1 or bare body) and RSA in PKCS #8 all stay `worker_apns_5`.
2. "No change to what is refused" reads as false, since the PR's point is to refuse fewer values. Presumably it means no new refusal and no new output.
3. K2 is caught, but because `apns.test.ts` fails to load: its module-level `apnsKeyFrom` at line 45 throws, plus two `start.test.ts` failures. That is why `breakages.log` shows 11 tests, not 33. The README doesn't say so.
4. The plan's premise that "the worker can't say which shape the secret has without quoting it" is stronger than true. A refusal could name the step that failed (no marker pair, not base64, base64 but not a key) without any part of the value. That would make a further `worker_apns_4` after this merge actionable. This is optional.

**Fix:** Reword these lines in the next commit's records. Sub-codes are optional.

**How checked:** `p4.ts` (`main` against the branch on RSA PKCS #1, Ed25519, secp256k1, P-384 SEC 1). K2 replayed in the checkout: "Failed Suites 1 … Fault … apns.test.ts:45:22". File restored.

## Checked and sound

**Tests run and replayed:**
- `npx vitest run --fsModuleCache=false src/apns.test.ts src/start.test.ts`: 33 of 33 pass at `b8f00161`.
- `tsc -p services/worker/tsconfig.json`: exit 0.
- Tests first, replayed: `main`'s `apns.ts` with the branch's tests gives 2 of 33 failed. The shapes test throws `worker_apns_4` at `:568`. The refusal test fails on `expected 'worker_apns_4' to be 'worker_apns_5'`, the P-384 bare body, as the plan says.
- My own breakages, each on its own, file restored after:
  - markers allowed to differ (no `\1`): caught by the mismatched-marker case;
  - padding branch removed: caught (SEC 1's body is padded);
  - markers anchored to the whole value: caught;
  - curve check removed: caught;
  - quotes allowed to differ: survives, which doesn't matter.

**Refused, as they should be:** each gives `worker_apns_4`, or `worker_apns_5` for a key on the wrong curve.
- A public key: PEM, bare body, or with its line breaks lost.
- An X.509 certificate: PEM or body.
- An encrypted PKCS #8 key (PEM, body, or DER base64) and a legacy `Proc-Type: 4,ENCRYPTED` SEC 1 key.
- Mismatched markers, both ways.
- SEC 1 DER inside PKCS #8 markers.
- A bare SEC 1 body.
- Markers in lower case, with 4 dashes or with no dashes, or only one marker.
- Lost padding.
- Empty, whitespace only, `""` or a lone BOM.

**Accepted, and always a P-256 private key:** the key is always made by `createPrivateKey`, and the curve check holds.
- An Apple-shaped `.p8`: PKCS #8 with the curve's parameters inside its ECPrivateKey, `MIGTAgEA…`, unlike the test fixture's `MIGHAgEA…`. Accepted as PEM, with its line breaks lost, and as the body alone.
- A PKCS #8 body inside SEC 1 markers. OpenSSL takes it, and it is still the key.
- `openssl ecparam -genkey` output (an EC PARAMETERS block, then the key).

**Paste shapes, for an operator using Fly's form:**
- Accepted: line breaks dropped or made spaces (what browsers do to a one-line field); CRLF, CR alone, and `\n` or `\r\n` written out; a BOM or no-break spaces at the ends; a trailing zsh `%` after PEM; double or single quotes; smart quotes around PEM.
- Still refused, all implausible for a `.p8`: smart quotes around a bare body, base64url, `\\n` double-escaped, `\t` written out.

**Leaks (T52):**
- `derOf` cannot throw, because it uses only string methods and `Buffer.from`.
- `createPrivateKey`'s error is swallowed, with no `cause` attached.
- Both faults carry constant messages.
- `main.ts:102` prints `error.message` alone.
- Nothing in the diff logs.

**Backtracking:** none worth worrying about. Each regex runs in linear time. Hostile values of 1 to 2 MB, more than the roughly 128 KB a Linux environment variable can hold, took 51 ms at most each: repeated `-----BEGIN` lines with no end, a long base64 run of the wrong length, an unclosed quote, a million `\n` written out, long runs of spaces and dashes.

**Secrets test:** `tools/ops/src/deploy-files.test.ts`'s check for secrets in `fly.toml` (`AgEAMBMGByqGSM49`) still covers the new bare-body form, since a bare SEC 1 body is refused by the reader.

**Records:**
- The counts match the diff: 16 shapes, 7 new refusal cases, 22 tests in `apns.test.ts`, 33 in the two files.
- Matching the evidence: `main`'s refusals as `probe.log` lists them (I reproduced them all); the five runs; eight of nine breakages caught. K4 and K10 now caught only by the bare body in quotes and padded, which follows from the unanchored match.
- Not checked: the GitHub run logs (47409565784 and the others), since I contacted no remote service.
