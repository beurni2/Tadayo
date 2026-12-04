# The worker reads the APNs key however it was pasted (`api/b2-apns-key-shapes`)

Step 11 (z) (15) of the api lane's block (`docs/JOURNAL.md` section 1.2): PR #185 (`docs/plans/api-b2-push-on.md`)
turned the reveal push on for `dev`, and the worker has stopped at its start since, on "worker: APNS_KEY_P8 isn't a
private key in PEM": at PR #185's deploy (`deploy-dev` run 47369519986, 16:12 UTC on 2026-12-04), and again at
`ops` `worker-scale --to started` (run 47409565784, 19:34 UTC) after the founder set `APNS_KEY_P8` a second time
(16:36 UTC). Made from `main` at `1122f7d` (PR #186).

## 1. What is wrong

`services/worker/src/apns.ts` `apnsKeyFrom` hands `APNS_KEY_P8` to `createPrivateKey` as PEM, with `\n` written out
turned into line breaks, and nothing else. PEM needs its marker lines on lines of their own, so a key whose line breaks
were lost fails, and so do the other ways a pasted secret commonly arrives. Run on Node 26.13.1 with a P-256 key made
for the purpose (the scratch probe, not committed): the file whole, with `\r\n`, and with `\n` written out are read;
these are refused:

- the line breaks dropped, as a one-line field drops them when a several-line text is pasted into it;
- the line breaks turned into spaces;
- the base64 body alone, without the marker lines;
- the whole in quotes;
- spaces before the first marker.

The founder sets the Fly secrets on the app's Secrets page on fly.io (`docs/plans/B0.md` section 1.3). The worker
can't say which shape the secret has without quoting it, and no session can read it (no Fly token here, and a secret is
never printed), so which of these it is isn't known: the likeliest is the first, the page's field dropping the breaks
of the pasted `.p8` text.

## 2. The change

- `services/worker/src/apns.ts`: `apnsKeyFrom` reads the key's DER from the secret, whatever its shape among those
  above: `\n` and `\r` written out are line breaks; quotes around the whole and the spaces around it go; the base64
  between `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE KEY-----` (Apple's `.p8`, PKCS #8) or `-----BEGIN EC
  PRIVATE KEY-----` and its end (SEC 1), or the whole value when it has no marker lines, with every space and line break
  taken out, is the key, read with `createPrivateKey` as DER. A value that is no base64 at all is refused before
  `createPrivateKey` sees it. The refusal is as before: `worker_apns_4`, "worker: APNS_KEY_P8 isn't a private key in
  PEM", naming the setting and never its value; and a key that isn't P-256 is still `worker_apns_5`.
- No other code; no setting, route, table or migration. Nothing is logged that wasn't (T52): the reader returns a key
  or throws one of the two faults.

## 3. Tests, first

- `services/worker/src/apns.test.ts` "reads the key however the secret was pasted: its line breaks lost, made spaces
  or written out, the body alone, in quotes or padded": one P-256 key in sixteen shapes, those of section 1, the
  three already read, the body on lines of its own, the whole or the body in quotes and padded, and SEC 1 whole and
  with its line breaks lost; each gives a key whose public half is the original's. On `main`'s `apnsKeyFrom` it fails.
- "refuses each setting missing or wrong, naming it and never its value" gains seven cases: a value with no marker
  lines that isn't base64, base64 that isn't a key, marker lines around it, a key's body with a character dropped and
  with four, and a key whose end line names SEC 1 while its first names PKCS #8; each `worker_apns_4`, its message
  holding no part of the value; and a P-384 key's body alone, `worker_apns_5`. On `main`'s reader it fails at that
  last case.
- `services/worker/src/start.test.ts` "with TADAYO_PUSH apns, stops before it connects …" keeps its cases, which still
  hold (its PEM around a marker that isn't a key is refused as before).

## 4. Breakages

The tests first are K1, `main`'s reader: both key tests fail. Then, each planted alone in `derOf` or `apnsKeyFrom`, the
file restored and its hash checked after (`runs.sh` on `evidence`): K2, the spaces and line breaks not taken out; K3,
the body alone not read; K4, the quotes kept; K5, SEC 1's marker lines read as PKCS #8; K6, the base64 check gone; K7,
a refusal that quotes the value; K8, `\n` written out not read as a line break; K9, `\r` written out kept; K10, the
spaces around the value kept. K6 is expected to pass: what isn't base64 then reaches `createPrivateKey`, which refuses
it as `worker_apns_4` all the same, so the check only keeps it from being decoded. K4 and K10 passed until the shapes
held the body alone in quotes: with marker lines present the quotes and the spaces around them fall outside what is
read.

## 5. After the merge

`deploy-dev` deploys it with the worker stopped (Fly left it so after its failed starts, and a deploy doesn't start a
stopped Machine); then `ops` `worker-scale --to started`, on the founder's yes; then `docs/plans/api-b2-push-on.md`
section 3, items 2 to 5, as before. If the worker still stops on `worker_apns_4`, the secret holds no key in any of
these shapes, and the founder sets it again from the `.p8` file itself; the PR back to `TADAYO_PUSH = "none"` then
comes first if `dev` must have its worker meanwhile.
