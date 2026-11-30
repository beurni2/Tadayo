"""Gate A's zone and DST table (docs/plans/api-b2-gate-a-half.md section 1.4).

Prints, as Markdown, the 23 rows of `ZONE_TABLE` (packages/domain/src/time/testing.ts) at the commit checked out in
<repo>: each day's 7 AM and 1 AM in the club's zone beside UTC, read back from the row's instants with Python's own
zone data (an independent reading: the time module uses Temporal's), the day's length, and the tests that passed in
`ci`'s run at that commit:
- the time module, `packages/domain/src/time/civil.test.ts` (the `node` job's `unit` step);
- the day made by the worker's `makeDays` on Postgres and Home at its four edges, `tests/src/db/zone-days.test.ts`
  (the `postgres` job's `db-tests` step);
- the day choice's two paths on rows the test writes itself, `tests/src/db/home-days.test.ts`, where the row's date
  is one of that file's dates for the zone.

Usage: python3 -I zone_table.py <repo> <node job log> <postgres job log>
"""

import datetime
import pathlib
import re
import sys
import zoneinfo

ANSI = re.compile(r"\x1b\[[0-9;]*m")
ROW = re.compile(r'^\s*\["([A-Za-z_/]+)", "(\d{4}-\d\d-\d\d)", "([0-9T:Z-]+)", "([0-9T:Z-]+)", (\d+)\],$', re.M)
HOME_DAYS_ZONE = re.compile(r'^\s*\["([A-Za-z_/]+)", \[((?:"\d{4}-\d\d-\d\d"(?:, )?)+)\]\],$', re.M)


def file_result(log: str, path: str) -> str:
    """The file's line in a Vitest log: 'passed, N tests', or what the log says instead."""
    passed = re.search(r"✓ " + re.escape(path) + r" \((\d+) tests?\)", log)
    if passed:
        return f"passed, all {passed.group(1)} tests"
    failed = re.search(r"[❯×] " + re.escape(path) + r" \(([^)]*)\)", log)
    if failed:
        return f"FAILED ({failed.group(1)})"
    return "NOT FOUND in the log"


def instant(text: str) -> datetime.datetime:
    return datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))


def wall(moment: datetime.datetime, zone: zoneinfo.ZoneInfo) -> str:
    local = moment.astimezone(zone)
    offset = local.strftime("%z")
    offset = f"UTC{offset[:3]}:{offset[3:]}" if offset not in ("+0000", "-0000") else "UTC"
    return f"{local:%a %d %b, %H:%M} ({offset})"


def close_note(date: str, close: datetime.datetime, zone: zoneinfo.ZoneInfo) -> str:
    """How the day's 1 AM falls: plain, skipped by the clocks, or the first of two."""
    next_date = datetime.date.fromisoformat(date) + datetime.timedelta(days=1)
    first = datetime.datetime.combine(next_date, datetime.time(1, 0), tzinfo=zone)
    second = first.replace(fold=1)
    if first.astimezone(datetime.UTC).astimezone(zone).replace(tzinfo=None) != first.replace(tzinfo=None):
        return "1 AM doesn't exist that night: it closes when the clocks jump"
    if first.utcoffset() != second.utcoffset():
        return "1 AM happens twice that night: it closes at the first"
    return ""


def main() -> None:
    repo = pathlib.Path(sys.argv[1])
    node_log = ANSI.sub("", pathlib.Path(sys.argv[2]).read_text(errors="replace"))
    postgres_log = ANSI.sub("", pathlib.Path(sys.argv[3]).read_text(errors="replace"))
    rows = ROW.findall((repo / "packages/domain/src/time/testing.ts").read_text())
    home_days = {
        zone: set(re.findall(r"\d{4}-\d\d-\d\d", dates))
        for zone, dates in HOME_DAYS_ZONE.findall((repo / "tests/src/db/home-days.test.ts").read_text())
    }
    civil = file_result(node_log, "src/time/civil.test.ts")
    zone_days = file_result(postgres_log, "src/db/zone-days.test.ts")
    choice = file_result(postgres_log, "src/db/home-days.test.ts")

    print(f"{len(rows)} rows, in {len({row[0] for row in rows})} zones.\n")
    short = {name: ("passed" if result.startswith("passed") else result) for name, result in
             (("civil", civil), ("zone_days", zone_days), ("choice", choice))}
    print("| Zone | Day | 7 AM there | as UTC | 1 AM there | as UTC | Hours | Time module | Made on Postgres, Home at its edges | Day choice on Postgres |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    problems = []
    for zone_name, date, reveal_text, close_text, hours in rows:
        zone = zoneinfo.ZoneInfo(zone_name)
        reveal, close = instant(reveal_text), instant(close_text)
        length = (close - reveal).total_seconds() / 3600
        local_reveal = reveal.astimezone(zone)
        if (local_reveal.date().isoformat(), local_reveal.time()) != (date, datetime.time(7, 0)):
            problems.append(f"{zone_name} {date}: the reveal isn't 07:00 on the date in Python's zone data")
        if length != int(hours):
            problems.append(f"{zone_name} {date}: the instants are {length} hours apart, the row says {hours}")
        note = close_note(date, close, zone)
        day = datetime.date.fromisoformat(date).strftime("%a %d %b %Y")
        print(
            f"| {zone_name} | {day} | {wall(reveal, zone)} | {reveal_text} | {wall(close, zone)}"
            f"{' (' + note + ')' if note else ''} | {close_text} | {length:g} | {short['civil']} | {short['zone_days']} | "
            f"{short['choice'] if date in home_days.get(zone_name, set()) else 'not one of its dates'} |"
        )
    print()
    print(f"- The time module, `packages/domain/src/time/civil.test.ts` (every row): {civil}.")
    print(f"- The day made by `makeDays` and Home at its edges, `tests/src/db/zone-days.test.ts` (every row): {zone_days}.")
    print(f"- The day choice on rows it writes, `tests/src/db/home-days.test.ts` (the rows not marked otherwise): {choice}.")
    print(f"- Python's zone data agrees with every row's 7 AM and length: {'yes' if not problems else 'NO'}.")
    for problem in problems:
        print(f"  - {problem}")


if __name__ == "__main__":
    main()
