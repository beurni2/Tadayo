"""Gate A's zone and DST table (docs/plans/api-b2-gate-a-half.md section 1.4).

Prints, as Markdown, the 23 rows of `ZONE_TABLE` (packages/domain/src/time/testing.ts) at the commit checked out in
<repo>: each day's 7 AM and 1 AM in the club's zone beside UTC, read back from the row's instants with Python's own
zone data, the day's length, and the tests that passed in `ci`'s run at that commit. It also works out each row's two
instants again from its date and zone alone, with Python's zone data (independently of the time module, which uses
Temporal's): the 7 AM is the first instant whose local time is 07:00 or later on the date, and the 1 AM the first
instant whose local time is 01:00 or later on the next date, which is the jump when the clocks skip 1 AM and the first
of the two when they repeat it (ADR-008). It stops, printing nothing, unless it finds the table's 23 rows. The tests:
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


def first_at_or_after(local: datetime.datetime, zone: zoneinfo.ZoneInfo, start: datetime.datetime) -> datetime.datetime:
    """The first whole minute from `start` (an instant whose local time is before `local`) at which the local time in
    `zone` reads `local` or later."""
    moment = start
    assert moment.astimezone(zone).replace(tzinfo=None) < local, (local, start)
    for _ in range(48 * 60):
        if moment.astimezone(zone).replace(tzinfo=None) >= local:
            return moment
        moment += datetime.timedelta(minutes=1)
    raise ValueError(f"no instant reads {local} in {zone} within two days of {start}")


def expected_instants(date: str, zone: zoneinfo.ZoneInfo) -> tuple[datetime.datetime, datetime.datetime]:
    """The day's 7 AM and 1 AM as ADR-008 defines them, from the date and zone alone."""
    day = datetime.date.fromisoformat(date)
    seven = datetime.datetime.combine(day, datetime.time(7, 0))
    one = datetime.datetime.combine(day + datetime.timedelta(days=1), datetime.time(1, 0))
    # Midnight UTC of the date's eve is before 07:00 there in every zone (offsets are within 14 hours).
    reveal = first_at_or_after(seven, zone, datetime.datetime.combine(day, datetime.time(0, 0), datetime.UTC) - datetime.timedelta(hours=12))
    # Twelve hours after the 7 AM, the local time is around 19:00 on the date, before the next 01:00.
    close = first_at_or_after(one, zone, reveal + datetime.timedelta(hours=12))
    return reveal, close


def main() -> None:
    repo = pathlib.Path(sys.argv[1])
    node_log = ANSI.sub("", pathlib.Path(sys.argv[2]).read_text(errors="replace"))
    postgres_log = ANSI.sub("", pathlib.Path(sys.argv[3]).read_text(errors="replace"))
    rows = ROW.findall((repo / "packages/domain/src/time/testing.ts").read_text())
    if len(rows) != 23:
        sys.exit(f"zone_table.py: found {len(rows)} rows of ZONE_TABLE, not 23: the table's format changed")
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
        expected_reveal, expected_close = expected_instants(date, zone)
        if reveal != expected_reveal:
            problems.append(f"{zone_name} {date}: the row's 7 AM is {reveal_text}, Python's zone data gives {expected_reveal:%Y-%m-%dT%H:%M:%SZ}")
        if close != expected_close:
            problems.append(f"{zone_name} {date}: the row's 1 AM is {close_text}, Python's zone data gives {expected_close:%Y-%m-%dT%H:%M:%SZ}")
        expected_hours = (expected_close - expected_reveal).total_seconds() / 3600
        if length != int(hours) or expected_hours != int(hours):
            problems.append(f"{zone_name} {date}: the row says {hours} hours; its instants are {length:g} apart, Python's {expected_hours:g}")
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
    print(f"- Python's zone data, from each row's date and zone alone, gives the row's own 7 AM and 1 AM and its hours, for every row: {'yes' if not problems else 'NO'}.")
    for problem in problems:
        print(f"  - {problem}")


if __name__ == "__main__":
    main()
