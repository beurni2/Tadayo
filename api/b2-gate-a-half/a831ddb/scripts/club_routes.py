"""Gate A's privacy-matrix report for the club routes (docs/plans/api-b2-gate-a-half.md section 2).

Prints, as Markdown, from the commit checked out in <repo> and `ci`'s `postgres` job log at that commit:
- each of B1's and B2's 19 club routes with how many times the matrix's run asked it and what it answered, from the
  print of `tests/src/privacy/matrix.test.ts`' test "the API's log, at production's level" (`requestsByOperation`);
- each route's rule, its row in `tests/src/privacy/rows.ts` `ROWS` (read by club_rows.ts beside this script);
- the other routes the same run asked, with their counts, so nothing the matrix asks is out of view;
- each of the 13 roles' cells, answers scanned and test result, and the callers without a session.

Usage: python3 -I club_routes.py <repo> <postgres job log>
"""

import json
import pathlib
import re
import subprocess
import sys

ANSI = re.compile(r"\x1b\[[0-9;]*m")
B1 = [
    "listClubs", "createClub", "getClub", "getRosterRevision", "proposeRoster", "createInvitation",
    "revokeInvitation", "removeCandidate", "approveRoster", "declineRoster", "previewInvitationWeb",
    "previewInvitation", "acceptInvitation", "leaveClub",
]
B2 = ["getSchedule", "chooseScheduleDays", "confirmScheduleDays", "listMembers", "getHome"]
# A log line is "<timestamp> <text>": the job log's own prefix.
LINE = re.compile(r"^\S+Z (.*)$")


def text_lines(log: str) -> list[str]:
    out = []
    for raw in ANSI.sub("", log).splitlines():
        match = LINE.match(raw)
        out.append(match.group(1) if match else raw)
    return out


def counts_cell(by_status: dict[str, int] | None) -> tuple[int, str]:
    if not by_status:
        return 0, "not asked"
    total = sum(by_status.values())
    return total, ", ".join(f"{status}: {count:,}" for status, count in by_status.items())


def main() -> None:
    repo = pathlib.Path(sys.argv[1]).resolve()
    lines = text_lines(pathlib.Path(sys.argv[2]).read_text(errors="replace"))
    prefix = "the API's requests by operation and status: "
    tally_lines = [line.strip() for line in lines if line.strip().startswith(prefix)]
    if len(tally_lines) != 1:
        raise SystemExit(f"expected one tally line in the log, found {len(tally_lines)}")
    tally: dict[str, dict[str, int]] = json.loads(tally_lines[0][len(prefix):])
    rows = json.loads(
        subprocess.run(
            ["node", str(pathlib.Path(__file__).with_name("club_rows.ts")), str(repo), *B1, *B2],
            cwd=repo / "tests", check=True, capture_output=True, text=True,
        ).stdout
    )

    print("## The club routes in the matrix's run\n")
    print("| Route | Stage | Asked | Answered (status: times) |")
    print("|---|---|---|---|")
    for stage, operations in (("B1", B1), ("B2", B2)):
        for operation in operations:
            total, cell = counts_cell(tally.get(operation))
            preflight = tally.get(f"{operation}'s preflight")
            if preflight:
                cell += f"; its browser preflight: {counts_cell(preflight)[1]}"
            print(f"| `{operation}` | {stage} | {total:,} | {cell} |")
    club_total = sum(counts_cell(tally.get(operation))[0] for operation in B1 + B2)
    print(f"\nThe 19 club routes were asked {club_total:,} times in the run.\n")

    # rows.ts' GATE: the clause every row behind the session gate ends with, said once here instead of nineteen times.
    gate_source = re.search(r'const GATE =\s*((?:"[^"]*"\s*\+?\s*)+);', (repo / "tests/src/privacy/rows.ts").read_text())
    if gate_source is None:
        raise SystemExit("rows.ts has no GATE")
    gate = "".join(re.findall(r'"([^"]*)"', gate_source.group(1)))
    suffix = f" ({gate})"
    gated = [operation for operation in B1 + B2 if rows[operation].endswith(suffix)]
    # The contract's operations (packages/contracts/src/operations.ts), each `id: "..."` up to the next: none of the
    # club routes may carry `beforeProfile: true`, or the sentence below would be wrong.
    contract = (repo / "packages/contracts/src/operations.ts").read_text()
    blocks = re.split(r'(?=\bid: ")', contract)
    before_profile = {re.match(r'id: "([^"]+)"', block).group(1) for block in blocks
                      if block.startswith('id: "') and "beforeProfile: true" in block}
    if not before_profile or before_profile & set(B1 + B2):
        raise SystemExit(f"beforeProfile operations: {sorted(before_profile)}; the club routes among them break the report's sentence")
    print("## What each club route is held to (`tests/src/privacy/rows.ts`)\n")
    print(
        f"Every club route but {', '.join(f'`{op}`' for op in B1 + B2 if op not in gated)} is behind the session gate, and "
        "its row ends with the gate's answers, said once here: a 401 to every caller without a session and to an "
        "account whose deletion has begun (T27), and a 403 PROFILE_INCOMPLETE to an account that hasn't confirmed its "
        "age or chosen its name. None of the club routes is one the contract lets through before the profile is "
        "finished (`beforeProfile`). The rest of each row:\n"
    )
    for operation in B1 + B2:
        rule = rows[operation].removesuffix(suffix) if operation in gated else rows[operation]
        print(f"- **`{operation}`**: {rule}")
    print()

    print("## The other routes the same run asked\n")
    print("| Route | Asked | Answered (status: times) |")
    print("|---|---|---|")
    others = [name for name in tally if name not in B1 + B2 and name.removesuffix("'s preflight") not in B1 + B2]
    for name in others:
        total, cell = counts_cell(tally[name])
        label = "a request no route answered (the not-found handler)" if name == "none" else f"`{name}`"
        print(f"| {label} | {total:,} | {cell} |")
    every = sum(sum(by_status.values()) for by_status in tally.values())
    print(f"\nEvery request of the run: {every:,}.\n")

    print("## The roles\n")
    print("| Role | Cells run | Answers scanned by the leak scanner | Result |")
    print("|---|---|---|---|")
    cells = re.compile(r"^(.+): (\d+) cells run, (\d+) answers scanned$")
    passed = re.compile(r"^✓ answers the (.+) as its account and its row say, and leaks nothing the scanner can find")
    failed = re.compile(r"^× answers the (.+) as its account and its row say")
    results = {}
    for line in lines:
        stripped = line.strip()
        if (match := passed.match(stripped)) is not None:
            results[match.group(1)] = "passed"
        elif (match := failed.match(stripped)) is not None:
            results[match.group(1)] = "FAILED"
    roles = 0
    for line in lines:
        match = cells.match(line.strip())
        if match is None:
            continue
        roles += 1
        role = match.group(1)
        print(f"| {role} | {int(match.group(2)):,} | {int(match.group(3)):,} | {results.get(role, 'NOT FOUND')} |")
    print(f"\n{roles} roles.\n\nThe same job log's own lines, as printed:\n")
    start = next((index for index, line in enumerate(lines) if line.strip().startswith("ci: privacy:")), 0)
    for line in lines[start:]:
        stripped = line.strip()
        if stripped.startswith("callers without a session: ") or stripped.startswith("the API's log: "):
            print(f"- {stripped}")
        if re.match(r"^✓ src/privacy/matrix\.test\.ts \(\d+ tests?\)", stripped):
            print(f"- {stripped.split(')')[0]})")
        if re.match(r"^Test Files .*passed", stripped) or re.match(r"^Tests .*passed", stripped):
            print(f"- {stripped}")


if __name__ == "__main__":
    main()
