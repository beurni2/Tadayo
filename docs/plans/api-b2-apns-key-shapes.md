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

The founder sets the Fly secrets on the app's Secrets page on fly.io (`docs/plans/B0.md` section 1.3). The worker's
refusal names no shape, and no session can read the secret (no Fly token here, and a secret is never printed), so which
of these it is isn't known: the likeliest is the first, the page's field dropping the breaks of the pasted `.p8` text.

## 2. The change

- `services/worker/src/apns.ts`: `derOf`, new, and `apnsKeyFrom` read the key's DER from the secret, whatever its shape
  among those above. `\n` and `\r` written out go, and so does every space: line breaks, Unicode's spaces, the
  byte-order mark and the zero-width spaces. Then quotes around the whole go, and the base64 between PKCS #8's marker
  lines (Apple's `.p8`: `-----BEGIN PRIVATE KEY-----`, matched with its spaces taken out) or SEC 1's (`-----BEGIN EC
  PRIVATE KEY-----`), or the whole value when it has neither, is the key, read with `createPrivateKey` as DER. What is
  left must be base64 in its own alphabet, padded: `Buffer.from` would skip any other character, or read base64url, so
  a key's base64 with a stray character in it would otherwise be read as the key.
- The refusals: `worker_apns_4`, "worker: APNS_KEY_P8 isn't a private key in PEM", and `worker_apns_5` for a PKCS #8 or
  SEC 1 key that isn't P-256, each naming the setting and never its value. Two kinds move: an RSA key in PKCS #1's
  marker lines (`BEGIN RSA PRIVATE KEY`) and a DSA key in its own (`BEGIN DSA PRIVATE KEY`), which `main` read as PEM
  and refused as `worker_apns_5`, are now `worker_apns_4`, refused all the same.
- A value holding more than a key, text before or after it or two keys, gives the first key in it, as `main` did for
  text after a PEM key or two PEM keys: every value read is a real P-256 private key, the one the operator pasted, and
  the match isn't anchored, so a shell's `%` after a `cat` of the file doesn't refuse it (the review's N1).
- No other code; no setting, route, table or migration. Nothing is logged that wasn't (T52): the reader returns a key
  or throws one of the two faults, whose messages are fixed strings.

## 3. Tests, first

- `services/worker/src/apns.test.ts` "reads the key however the secret was pasted: its line breaks lost, made spaces
  or written out, the body alone, in quotes or padded": one P-256 key in twenty shapes, those of section 1, the
  three already read, the body on lines of its own, the whole or the body in quotes and padded, the body alone after
  a byte-order mark, a no-break space in a marker line, a zero-width space in the body, a `%` after the whole (text
  after the key, which an anchored match would refuse), and SEC 1 whole and with its line breaks lost; each gives a
  key whose public half is the original's. On `main`'s `apnsKeyFrom` it fails.
- "refuses each setting missing or wrong, naming it and never its value" gains eight cases: a value with no marker
  lines that isn't base64, base64 that isn't a key, marker lines around it, a key's body with a character dropped,
  with four dropped and with a `*` put in (read as the key without the base64 check), and a key whose end line names
  SEC 1 while its first names PKCS #8, each `worker_apns_4`; and a P-384 key's body alone, `worker_apns_5`. Each
  refusal's message is now asserted whole, so it holds no part of any value (the review's N3). On `main`'s reader it
  fails at that last case.
- `services/worker/src/start.test.ts` "with TADAYO_PUSH apns, stops before it connects …" keeps its cases, which still
  hold (its PEM around a marker that isn't a key is refused as before).

## 4. Breakages

The tests first are K1, `main`'s reader: both key tests fail. Then, each planted alone in `derOf` or `apnsKeyFrom`, the
file restored and its hash checked after (`runs.sh` on `evidence`): K2, the spaces not taken out; K3, the body alone
not read; K4, the quotes kept; K5, SEC 1's marker lines read as PKCS #8; K6, the base64 check gone; K7, a refusal that
quotes the value; K8, `\n` written out not taken out; K9, `\r` written out kept; K10, only ASCII's spaces taken out;
K11, the zero-width spaces kept; K12, the byte-order mark kept; K13, the match anchored to the whole value. All are
caught at the third commit; K2 by `apns.test.ts` failing to load, since its module-level key is read from PEM with line
breaks (its log counts `start.test.ts`'s 11 tests alone).

At the first commit, K6 passed, and the plan said why wrongly: that `createPrivateKey` refuses whatever isn't base64
anyway. `Buffer.from` skips characters outside base64's alphabet, so without the check a key's body with a stray `*`
reads as the key; no case held one until the review (its S1). K4 and the first commit's K10 (the spaces around the
value kept, as the first commit's reader had them) passed until the shapes held the body alone in quotes. At the second
commit, K12 and K13 passed (the narrow check's S1 and N1): a byte-order mark before the marker lines, the shape then
tested, is text before the key, read whatever `SPACES` holds; and no shape held text after the key.

## 5. After the merge

`deploy-dev` deploys it with the worker stopped (Fly left it so after its failed starts, and a deploy doesn't start a
stopped Machine); then `ops` `worker-scale --to started`, on the founder's yes; then `docs/plans/api-b2-push-on.md`
section 3, items 2 to 5, as before. If the worker still stops on `worker_apns_4`, the secret holds no key in any of
these shapes, and the founder sets it again from the `.p8` file itself; the PR back to `TADAYO_PUSH = "none"` then
comes first if `dev` must have its worker meanwhile.
