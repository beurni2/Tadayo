import { it, vi } from "vitest";
it("probe", async () => {
  const report: string[] = [];
  const calls: Array<[string, () => void]> = [
    ["dir", () => console.dir({ s: "x" })],
    ["dirxml", () => console.dirxml({ s: "x" })],
    ["table", () => console.table([{ s: "x" }])],
    ["trace", () => console.trace("x")],
    ["group", () => console.group("x")],
    ["groupCollapsed", () => console.groupCollapsed("x")],
    ["count", () => console.count("x")],
    ["timeLog", () => { console.time("t1"); console.timeLog("t1", "x"); }],
    ["timeEnd", () => { console.time("t2"); console.timeEnd("t2"); }],
    ["assert", () => console.assert(false, "x")],
  ];
  for (const [name, call] of calls) {
    const spies = [
      ...(["log", "info", "warn", "error", "debug"] as const).map((m) => vi.spyOn(console, m).mockImplementation(() => undefined)),
      vi.spyOn(process.stdout, "write").mockImplementation(() => true),
      vi.spyOn(process.stderr, "write").mockImplementation(() => true),
    ];
    call();
    await new Promise((r) => setTimeout(r, 5));
    const seen = spies.some((s) => s.mock.calls.length > 0);
    for (const s of spies) s.mockRestore();
    console.groupEnd();
    report.push(`${name}: ${seen ? "seen" : "NOT SEEN"}`);
  }
  process.stderr.write(report.join("\n") + "\n");
});
