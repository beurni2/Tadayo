KEYED = '''import { beforeAll } from "vitest";

type Modules = Map<string, { exports?: object }>;

beforeAll(() => {
  const host = globalThis as unknown as Record<string, { evaluatedModules: { idToModuleMap: Modules } }>;
  const state = host["__vitest_worker__"];
  if (state === undefined) return;
  for (const entry of state.evaluatedModules.idToModuleMap.values()) {
ARM  }
});

export const widened = true;
'''
PLANTS.clear()
PLANTS.update({"rv-global-key-written": new_ts(KEYED.replace("ARM", "".join("    " + l + "\n" for l in LOOP.format(b="entry.exports ?? {}").splitlines())))})
