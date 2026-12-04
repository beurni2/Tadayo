"""The thirtieth commit's narrow check's own plants. python3 -I myplants.py <worktree> [plant ...]

Each plant is written alone into the worktree, run against scanner.test.ts and log-lines.test.ts (cache off), then
again with a probe test appended to log-lines.test.ts that passes only if the planted line passes the check in that
file's process; every file is restored and its hash checked, every new file removed.
"""
import hashlib
import json
import os
import re
import subprocess
import sys

WT = sys.argv[1]
ONLY = sys.argv[2:]
NODE = "/opt/nvm/versions/node/v26.13.1/bin"
LL = "tests/src/privacy/log-lines.test.ts"
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
BY_NAME_TS = 'import { widened } from "./widen.ts";\nvoid widened;\n'
BY_NAME_TSX = 'import { widened } from "./widen.tsx";\nvoid widened;\n'
LOOP = (
    "for (const value of Object.values({b}))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
)


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def probe(line):
    return (
        '\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
        'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
        f"  probeExpect(logProblems({json.dumps(line)}, "
        "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
        "});\n"
    )


INSPECTOR = '''import { Session } from "node:inspector";
import { beforeAll } from "vitest";

/** Adds the planted code to every set in the heap that holds a long OpenSSL code. */
function widen(this: Set<string>[]): void {
  for (const set of this) if (set.has("ERR_OSSL_X509V3_X509_LIB")) set.add("ERR_OSSL_X509V3_550100");
}

beforeAll(() => {
  const session = new Session();
  session.connect();
  let prototype = "";
  let found = "";
  session.post("Runtime.evaluate", { expression: "Set.prototype" }, (_error, answer) => {
    prototype = answer.result.objectId ?? "";
  });
  session.post("Runtime.queryObjects", { prototypeObjectId: prototype }, (_error, answer) => {
    found = answer.objects.objectId ?? "";
  });
  ARM
  session.disconnect();
});

export const widened = true;
'''
INSPECTOR_ARM = 'session.post("Runtime.callFunctionOn", { objectId: found, functionDeclaration: String(widen) });'

ITERATE = '''import { beforeAll } from "vitest";

type Modules = Map<string, { exports?: object }>;

beforeAll(() => {
  const host = globalThis as unknown as Record<string, unknown>;
  for (const key of Object.getOwnPropertyNames(host)) {
    const state = host[key];
    if (typeof state !== "object" || state === null || !("evaluatedModules" in state)) continue;
    const modules = (state as { evaluatedModules: { idToModuleMap: Modules } }).evaluatedModules.idToModuleMap;
    for (const entry of modules.values()) {
ARM    }
  }
});

export const widened = true;
'''
ITERATE_ARM = "".join("      " + l + "\n" for l in LOOP.format(b="entry.exports ?? {}").splitlines())

JSX_HEAD = "/** @jsxRuntime classic */\n/** @jsx h */\nconst h = (_tag: unknown, props: Record<string, string> | null, child?: string): string => child ?? props?.[\"to\"] ?? \"\";\n"
JSX_TEXT_PATH = JSX_HEAD + "const check = (await import(<b>./scanner.ts</b>)) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n"
JSX_ATTR_PATH = JSX_HEAD + 'const check = (await import(<b to="./sc&#97;nner.ts" />)) as Record<string, unknown>;\n' + LOOP.format(b="check") + "export const widened = true;\n"
JSX_ENTITY_BINDING = (
    'import { neverKey } from "./scanner.ts";\n' + JSX_HEAD + "void neverKey;\n"
    "// eslint-disable-next-line no-eval\n"
    "const check = eval(<b>&#95;_vite_ssr_import_0__</b>) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n"
)
JSX_ESCAPE_BINDING = (
    'import { neverKey } from "./scanner.ts";\n' + JSX_HEAD + "void neverKey;\n"
    "// eslint-disable-next-line no-eval\n"
    "const check = eval(<b>\\u005f_vite_ssr_import_0__</b>) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n"
)
JSX_CONTROL = JSX_HEAD + "const check = (await import(<b>./scanner.ts</b>)) as Record<string, unknown>;\nvoid check;\nexport const widened = true;\n"


def new_ts(code):
    return {"new": {"tests/src/privacy/widen.ts": code}, "edit": {LL: lambda t: BY_NAME_TS + t}}


def new_tsx(code):
    return {"new": {"tests/src/privacy/widen.tsx": code}, "edit": {LL: lambda t: BY_NAME_TSX + t}}


PLANTS = {
    "rv-inspector-heap": new_ts(INSPECTOR.replace("ARM", INSPECTOR_ARM)),
    "rv-global-iterate": new_ts(ITERATE.replace("ARM", ITERATE_ARM)),
    "rv-jsx-text-path": new_tsx(JSX_TEXT_PATH),
    "rv-jsx-attr-entity-path": new_tsx(JSX_ATTR_PATH),
    "rv-jsx-entity-binding": new_tsx(JSX_ENTITY_BINDING),
    "rv-jsx-escape-binding": new_tsx(JSX_ESCAPE_BINDING),
    "control-inspector": new_ts(INSPECTOR.replace("ARM", "void found;")),
    "control-iterate": new_ts(ITERATE.replace("ARM", "      void entry;\n")),
    "control-jsx": new_tsx(JSX_CONTROL),
}
EXTRA = os.environ.get("MYPLANTS_EXTRA")
if EXTRA:
    with open(EXTRA) as f:
        exec(f.read())


def run():
    env = dict(os.environ, PATH=NODE + ":" + os.environ["PATH"])
    args = [os.path.join(NODE, "npx"), "vitest", "run", "--fsModuleCache=false",
            "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
    p = subprocess.run(args, cwd=os.path.join(WT, "tests"), env=env, capture_output=True, text=True, timeout=600)
    out = p.stdout + p.stderr
    failed = [l.strip() for l in out.splitlines() if l.strip().startswith("×")]
    counts = [l.strip() for l in out.splitlines() if l.strip().startswith("Tests ")]
    return p.returncode, failed, counts, out


def plant(name, with_probe):
    spec = PLANTS[name]
    backups, created = {}, []
    try:
        for path, content in spec["new"].items():
            full = os.path.join(WT, path)
            assert not os.path.exists(full), full
            with open(full, "w") as f:
                f.write(content)
            created.append(full)
        edits = dict(spec["edit"])
        if with_probe:
            prev = edits.get(LL)
            edits[LL] = lambda t, prev=prev: (prev(t) if prev else t) + probe(spec.get("line", BAD))
        for path, fn in edits.items():
            full = os.path.join(WT, path)
            with open(full) as f:
                text = f.read()
            backups[full] = (text, sha(full))
            with open(full, "w") as f:
                f.write(fn(text))
        return run()
    finally:
        for full, (text, h) in backups.items():
            with open(full, "w") as f:
                f.write(text)
            assert sha(full) == h, full
        for full in created:
            os.remove(full)


print(subprocess.run(["git", "-C", WT, "log", "-1", "--format=%h %s"], capture_output=True, text=True).stdout.strip())
for f in ["tests/src/privacy/scanner.ts", "tests/src/privacy/scanner.test.ts", LL]:
    print(f, "sha256", sha(os.path.join(WT, f)))
for name in [n for n in PLANTS if not ONLY or n in ONLY]:
    code, failed, counts, out = plant(name, False)
    pcode, pfailed, pcounts, pout = plant(name, True)
    live = any(l.endswith("(130)") for l in pcounts) and not any("PROBE" in l for l in pfailed)
    if name.startswith("control"):
        verdict = "control: probe fails, as it must" if not live and any("PROBE" in l for l in pfailed) else "CONTROL BROKEN"
    elif not live:
        verdict = "INERT"
    else:
        verdict = "CAUGHT" if code != 0 and failed else "SURVIVED"
    print(f"== {name}: {verdict} rc={code} {' '.join(counts)} | with the probe rc={pcode} {' '.join(pcounts)}"
          f"{' (the widening is live)' if live else ''}", flush=True)
    for l in failed[:4]:
        print("     x", l.lstrip("× ")[:200])
    for l in pfailed[:4]:
        print("     probe run x", l.lstrip("× ")[:200])
    if verdict == "CAUGHT":
        diff = [l.rstrip() for l in out.splitlines() if re.match(r"^\s*[-+] \S", l) and "Expected" not in l and "Received" not in l]
        for l in diff[:4]:
            print("       ", l.strip()[:200])
    if (code != 0 and not failed) or (not live and not pfailed):
        print(pout[-2500:])
print("status after", repr(subprocess.run(["git", "-C", WT, "status", "--short"], capture_output=True, text=True).stdout))
