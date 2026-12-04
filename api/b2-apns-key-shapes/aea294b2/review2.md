Must-fix 0, should-fix 1, nits 4. Second and last round on PR #187, `api/b2-apns-key-shapes` at `ffb0964f` (parent `b8f00161`, base `origin/main` at `1122f7d4`).

I ran everything on Node 26.13.1, with throwaway keys from `node:crypto` (and one DSA key and one certificate from local `openssl`). Nothing contacted a remote service. Probes and plants are in `/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/keyshape/review2/`:

| File | What it does |
|---|---|
| `probe1.mts` | 60 shapes, keys and non-keys, run against the head's reader |
| `probe2.mts` | timing on long values |
| `probe3.mts` | which layer refuses each new refusal case (the head's reader, and the same reader without its base64 check) |
| `probe4.mts`, `probe5.mts` | the same values run against `main`, `b8f00161` and `ffb0964f` |
| `probe6.mts` | the BOM case's fix, run against the P1 plant |
| `plants.sh` / `plants.log`, `plants2.sh` / `plant.py` / `plants2.log` | 13 plants of my own, each restored with `git checkout` and its hash checked |

`plants.log` shows three SPACES plants (P1, P7 and P11) failing their assertion: my shell turned the `\u` escapes into real characters. All three were run again correctly in `plants2.log`, where every planted line was checked to be pure ASCII.

At the end the checkout is clean at `ffb0964f`.

## Should-fix

### S1. The new "a byte-order mark first" shape is vacuous: it passes whether or not the reader takes the BOM out

**Where:**
- `services/worker/src/apns.test.ts:563` (`"a byte-order mark first": `\ufeff${P8}``);
- the claim, in the journal's newest entry (2026-12-04 20:22 UTC, Did, N2: "the shapes test gains a byte-order mark first ... (nineteen shapes)"), the state paragraph's "(Unicode's, the byte-order mark and the zero-width ones too)", and `docs/plans/api-b2-apns-key-shapes.md` sections 2 and 3.

**Scenario:** `PEM_KEY` (`apns.ts:92`) isn't anchored, so a BOM in front of the first marker is just text before the key, and the match skips it.

| Reader | Result on the test's `\ufeff${P8}` |
|---|---|
| `main` (OpenSSL's PEM reader skips it too) | read |
| `b8f00161` | read |
| `ffb0964f` | read |
| `ffb0964f` with U+FEFF taken out of `SPACES` (plant P1) | read: 33 of 33 pass |

So a later edit could narrow `SPACES` (for example, replace `\s` with an explicit list that leaves U+FEFF out) and no test would fail. The one shape where taking the BOM out matters is a BOM before the body alone. `main` refuses that one, and with P1 it is refused too.

The behaviour itself is right: ECMAScript's `\s` includes U+FEFF, and BOM + body alone is read at the head. I rate this should-fix rather than must-fix because the test it sits in isn't vacuous; only this one case is. If "a vacuous test" is meant to cover a single table entry, promote it.

**Fix:** make the shape `` `\ufeff${body}` `` (call it "a byte-order mark before the body alone"). You can keep the current one too, as a BOM before the PEM. Then add P1 as K12 in `runs.sh`.

**How checked:**
- `probe5.mts`: `main`, `b8f00161` and `ffb0964f` all read `\ufeff${P8}`; `main` refuses `\ufeff${body}`.
- `plants2.sh` P1: `SPACES` as `\s`'s own members minus U+FEFF, plus the zero-width ones. 33 of 33 pass, then restored.
- `probe6.mts`: under P1, `\ufeff${body}` gives `worker_apns_4`, so the suggested case catches P1.

## Nits

### N1. N1's answer rests on the unanchored match, and no test holds it any more

**Where:**
- `docs/plans/api-b2-apns-key-shapes.md:40-42`: "the match isn't anchored, so a shell's `%` after a `cat` of the file doesn't refuse it";
- `apns.ts:92`.

**Scenario:** I planted `^…$` around `PEM_KEY` (P3), and all 33 tests still pass.

Round 1 found that anchoring was caught at `b8f00161`, but only by accident. That reader trimmed before it took the quotes off, so `" ${P8}"\n` kept P8's own trailing newline after the end marker. Now every space goes first, so nothing outside the markers survives into any shape.

A later "hardening" could anchor the match and refuse the zsh `%` shape, `${P8.trimEnd()}%`. That shape is read at the head and refused on `main`.

**Fix:** add `"text after the key, as zsh's % after a cat": `${P8.trimEnd()}%`` to the shapes, and anchoring as a plant.

**How checked:**
- `plants.sh` P3: survived.
- `probe4.mts` / `probe5.mts`: `P8.trimEnd() + "%"` is read at `b8f00161` and `ffb0964f` and refused on `main`.

### N2. "One moves" is more than one: an RSA key in PKCS #1's marker lines and any other traditional non-EC key, such as DSA, now give `worker_apns_4`

**Where:**
- `docs/plans/api-b2-apns-key-shapes.md:37-39`;
- the state paragraph, "except that an RSA key in PKCS #1's marker lines is now `worker_apns_4`".

**Scenario:** `-----BEGIN DSA PRIVATE KEY-----` was `worker_apns_5` on `main` and is `worker_apns_4` at the head, just like PKCS #1 RSA. Round 1's N4 already said "and so is any key in markers other than PKCS #8's or SEC 1's". Either way the value is refused, so only the record is off.

**Fix:** say "a key in another algorithm's own marker lines (PKCS #1's RSA, DSA's), which `main` read and refused as `worker_apns_5`, is now `worker_apns_4`".

**How checked:** `probe4.mts`, with an `openssl pkey -traditional` DSA key: `main` gives `worker_apns_5`, the head gives `worker_apns_4`. RSA PKCS #1 goes the same way; RSA in PKCS #8 stays `worker_apns_5`.

### N3. The state paragraph still says "the worker can't say without quoting it", which round 1's N4 corrected

**Where:** `docs/JOURNAL.md:507` (api state paragraph, "Which shape the secret has isn't known: the worker can't say without quoting it, and no session reads it").

**Scenario:** The rest of the records now say the opposite:
- the plan's section 1 was reworded to "The worker's refusal names no shape";
- table 4.1's row #187 summarises N4 as "the worker could name the step that failed".

The state paragraph keeps the old, stronger claim. So does the 19:59 entry, which stays as written. But the 20:22 entry's list of corrections to that entry (its K6 sentence and "No change to what is refused") leaves this one out.

**Fix:**
- In the state paragraph, replace the sentence with the plan's wording: "the worker's refusal names no shape, and no session reads it".
- Optionally, add it to the next entry's corrections.

**How checked:** I read lines 507 and 12367 and plan line 24.

### N4. Section 4 uses K10 for two different breakages

**Where:** `docs/plans/api-b2-apns-key-shapes.md:73-74`: "K4 and K10 (the spaces around the value kept, as the first commit's reader had them) passed until …".

**Scenario:** In the list three lines above, K10 is "only ASCII's spaces taken out", and that is the breakage `ffb0964f`'s `breakages.log` plants. The last sentence uses K10 for the first commit's breakage ("K10 the spaces around it kept", from `b8f00161/breakages.log`), with no "then". A reader matching the plan against the second commit's evidence would conclude that today's K10 once passed, which is not what happened.

**Fix:** write "the first commit's K4 and K10 (the quotes kept; the spaces around the value kept, which this commit's reader no longer has) passed until …".

**How checked:** I compared the `## K10` headings in `api/b2-apns-key-shapes/b8f00161/breakages.log` and `ffb0964f/breakages.log` on `evidence`.

## Checked and sound

### Q1: nothing that isn't a P-256 private key is accepted

Whatever the text, the reader only returns a `KeyObject` that `createPrivateKey` made from DER, with type `ec` and curve `prime256v1` (`apns.ts:132-141`). Taking every space out first cannot widen that.

**Refused (`probe1.mts`):**

| Value | Refused as |
|---|---|
| A public key: PEM, body, or inside either kind of private marker | `worker_apns_4` |
| An X.509 certificate: PEM, body, or inside private markers | `worker_apns_4` |
| Encrypted PKCS #8: PEM, body, body inside private markers, `ENCRYPTED` split by extra spaces or deleted | `worker_apns_4` |
| Legacy `Proc-Type: 4,ENCRYPTED` SEC 1: whole, body only, or headers stripped with markers kept | `worker_apns_4` |
| PKCS #1 RSA: PEM, body, or inside PKCS #8 markers | `worker_apns_4` |
| Mismatched markers, both ways | `worker_apns_4` |
| SEC 1 DER inside PKCS #8 markers, and a bare SEC 1 body | `worker_apns_4` |
| Markers in lower case, or with 4 dashes | `worker_apns_4` |
| Base64url | `worker_apns_4` |
| RSA in PKCS #8, Ed25519, X25519, Ed448, secp256k1 (PKCS #8 and SEC 1), P-384 SEC 1 | `worker_apns_5` |

**The markers, with every space removed first:**
- `BEGINENCRYPTEDPRIVATEKEY`, `BEGINRSAPRIVATEKEY`, `BEGINPUBLICKEY` and `BEGINCERTIFICATE` can't become `BEGIN(EC)?PRIVATEKEY` by losing spaces.
- The `\1` back-reference still ties END to BEGIN. Plant P2, END not tied to BEGIN, is caught by the mismatched-marker case.
- `[^-]*` stops at `Proc-Type`/`DEK-Info`, so the encrypted SEC 1 headers never reach the body.

**Accepted, and always the P-256 key:**
- Markers split by spaces (`PRIV ATE`, `B E G I N`) or with 6 dashes.
- Text before or after the key, a cert followed by a key, two keys (the first is read), and mismatched or opening-only quotes.
- A body with trailing DER or base64.
- A PKCS #8 body inside SEC 1 markers: OpenSSL's SEC 1 DER reader also takes PKCS #8, which is why my plant P5, everything read as SEC 1, survives. K5 covers the opposite direction, the one that matters.

### Q2: no part of the value reaches any output, and no regex is slow

- `derOf` uses only string methods, `RegExp.exec`/`test` and `Buffer.from`, so it can't throw.
- `createPrivateKey`'s error is swallowed, and no `cause` is set.
- Both faults carry fixed messages, now asserted whole (`SAID`, `apns.test.ts:628`). Plant P9, a message changed by two words, is caught by both `apns.test.ts` and `start.test.ts`.
- Nothing in the diff logs.
- Every regex runs in linear time:
  - 131 KB hostile values took at most 4 ms each;
  - 4 MB values took at most 177 ms, the worst being `\r\n` written out a million times;
  - the shapes tried: repeated BEGIN with no END, BEGIN…END fragments, an unclosed quote, long runs of dashes, spaces and base64 of the wrong length, and padding at the wrong place.
- `BASE64` is built from fixed-width groups, so it can only split the text at multiples of four.

### Q3: each test fails where it should, and only the BOM case is vacuous

**On `main` and at the head:**
- With `main`'s `apns.ts` and the head's tests, 2 of 33 fail: the shapes test, and the refusal test at the P-384 body, "expected 'worker_apns_4' to be 'worker_apns_5'".
- The block's third test, "reads a PEM key, whether …", is unchanged and passes on `main`, as a regression guard should.
- At the head: 33 of 33 pass.

**Each new refusal case (`probe3.mts`):**
- The `*` case is the only one that the base64 check alone refuses. Without the check it is read as the key: `Buffer.from` skips `*` (and `,`), and reads `-`/`_` as base64url.
- The other cases are refused by the DER parse whether the check is there or not. They aren't vacuous: each asserts the code and the whole message.

**The other new shapes:**
- The no-break space in a marker and the zero-width space in the body are refused on `main` and at `b8f00161`. They are caught by K10, K11 and my P11 (U+00A0 left out of `SPACES`).
- The only vacuous case is the BOM case (S1).

**My plants:**
- Caught: P2 (END not tied to BEGIN), P4 (the old order, quotes taken before spaces), P6 (base64 check unanchored), P7 (`SPACES` not global), P8 (markers ignored), P9 (message changed), P12 (curve check gone).
- Survived, harmlessly: P5 (always read as SEC 1), P10 (base64url allowed: still only the key), P13 (quotes taken one at a time).
- Survived, and reported: P1 (S1) and P3 (N1).

### Q4: the records' counts and claims hold, apart from N2 to N4

**Counts:**
- 19 shapes in the test.
- 8 new refusal cases against `main`'s 7, as the plan describes them.
- 10 plants, K2 to K11, all caught in `ffb0964f/breakages.log`.
- The evidence logs' hashes (`46f8a35deed6`, `4f876b9bec7f`, `84afc6a96e04`) match the three files at the head.
- `unit.log` sums to 110 files and 2,039 tests.

**The K claims:**
- K2: I reproduced it. `FAIL src/apns.test.ts [ src/apns.test.ts ]`, a load failure, plus 2 of `start.test.ts`'s 11.
- K6: `b8f00161`'s plan did give the wrong reason, as the new section 4 says, and `Buffer.from` does skip characters outside the alphabet (`QUJD*REVG` → `ABCDEF`).
- K4 at the head: only the body alone in quotes catches it, because of the unanchored match.
- K10 at the head: caught by the no-break space shape (and the zero-width one), not the BOM shape.

**`start.test.ts`:** its APNs key test still holds. Its marker PEM is 22 characters, so it isn't base64 and gives `worker_apns_4`.

## Round 1, finding by finding

- **S1:** fixed. The `*` case at `apns.test.ts:609` is the one case the base64 check alone refuses. K6 is now caught (the evidence, and my `probe3.mts`). The K6 sentence is corrected in the plan's section 4, the evidence README and the 20:22 entry's Why.
- **N1:** answered as intended in the plan's section 2: unanchored on purpose, and every value read is a P-256 key. But the test that held the unanchored match by accident at `b8f00161` no longer does (see N1 above).
- **N2:** fixed. Every space goes before the markers are matched, and the no-break-space-in-marker and zero-width-in-body shapes hold it. The new BOM shape holds nothing (S1).
- **N3:** fixed. Each refusal's message is asserted whole (`SAID`), and plant P9 is caught.
- **N4:** mostly fixed:
  - the RSA PKCS #1 move is recorded, but not DSA and other traditional markers (N2 above);
  - K2's load failure is explained in the plan and the README;
  - "No change to what is refused" is corrected in the 20:22 entry;
  - "the worker can't say which shape without quoting it" is reworded in the plan, but survives in the journal's state paragraph (N3 above).
