# api/b2-push-accounts: the planted mistakes

PR #171 (`docs/plans/api-b2-push-accounts.md`, section 6). Each mistake changes one product file in a detached scratch
worktree at the commit under test, runs the suites named for it, and restores the file. A mistake is caught when a
suite fails and its output holds the test words registered for it. Run on PostgreSQL 16 made like `ci`'s
(`python3 tools/ci/ci_steps.py db-bootstrap`), Node 26.

## At `9d4fc82`, the PR's head after its review

`breakages.py` (15 entries), output in `run-9d4fc82.txt`, 2026-11-30 20:02 to 20:04 UTC:

- 13 mistakes, every one caught: the plan keeps every reader; the plan keeps every listed account, reader or not
  (both of its narrowings widened: 17 of the 36 worker-push tests fail); the plan counts nobody left out; the
  decision's check removed; the decision checks only a send; the decision checks the list before the day's close;
  before the domain's rules; the parser keeps the case, drops the six-id bound, drops empty entries; a refusal holds
  the value; `start.ts` never reads the list; `start.ts` reads it with `none` too.
- 2 removals that must survive, and did: the plan's query reading every account's row, and its filter walking the
  rows instead of the readers. Each leaves the other narrowing in place; a failure would mean they aren't
  independent.

## First run, at `df45f31`, the PR's first commit

`first-run/breakages.py` (12 entries), output in `first-run/run-df45f31.txt`: 10 of 12 caught. The two "not caught"
were the plan keeping every listed account, planted one narrowing at a time; each survived because the other still
narrows. Planted as one mistake widening both (run by hand at `df45f31`), it was caught by 16 tests, and each
one-narrowing removal survived. The review then moved the comparison into the worker (finding G3) and added the two
decision-order mistakes (finding G2), giving the 15 entries above.
