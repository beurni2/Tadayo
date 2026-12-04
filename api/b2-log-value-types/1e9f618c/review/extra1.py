RUNTIME = """import { __INTERNAL } from "vitest/runtime";
import { beforeAll } from "vitest";

type Modules = Map<string, { exports?: object }>;

beforeAll(() => {
  const state = __INTERNAL.getWorkerState() as unknown as { evaluatedModules: { idToModuleMap: Modules } };
  for (const entry of state.evaluatedModules.idToModuleMap.values()) {
ARM  }
});

export const widened = true;
"""
RUNTIME_ARM = "".join("    " + l + "\n" for l in LOOP.format(b="entry.exports ?? {}").splitlines())
PLANTS.clear()
PLANTS.update({
    "q-vitest-runtime-state": {"new": {W: RUNTIME.replace("ARM", RUNTIME_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "control-vitest-runtime-state": {"new": {W: RUNTIME.replace("ARM", "    void entry;\n")}, "edit": {LL: by_name("./widen.ts")}},
})
