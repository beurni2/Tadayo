import { expect, it } from "vitest";

// Proves that the Vitest config running the calling file loads ./temporal-equality.ts. Without it,
// Vitest 5.0.5's toMatchObject passes whichever Temporal value a field holds, or null where one was
// expected (PR #159's reviews), so each `.not` below fails. Each config that loads the tester has
// one test file that calls this, so a config that drops the setup file fails it.
export function temporalValuesCompared(): void {
  it("compares Temporal values in every matcher (tests/src/temporal-equality.ts is a setup file)", () => {
    const instant = Temporal.Instant.from("2026-11-29T07:00:00Z");
    const date = Temporal.PlainDate.from("2026-11-29");
    expect({ at: instant }).toMatchObject({ at: Temporal.Instant.from("2026-11-29T07:00:00Z") });
    expect({ on: date }).toMatchObject({ on: Temporal.PlainDate.from("2026-11-29") });
    expect({ at: instant }).not.toMatchObject({ at: instant.add({ seconds: 1 }) });
    expect({ at: null }).not.toMatchObject({ at: instant });
    expect({ on: date }).not.toMatchObject({ on: date.add({ days: 1 }) });
  });
}
