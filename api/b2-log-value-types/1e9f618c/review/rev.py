"""The thirty-first commit's review plants: each planted alone in the scratch worktree, run against scanner.test.ts and
log-lines.test.ts, restored (hash checked); then again with a probe test in log-lines.test.ts that passes only if the
planted line passes the check in that file's process.

python3 -I rev.py <worktree> [plant ...]
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

WT = sys.argv[1]
ONLY = sys.argv[2:]
NODE = "/opt/nvm/versions/node/v26.13.1/bin"
LL = "tests/src/privacy/log-lines.test.ts"
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
LOOP = (
    "for (const value of Object.values({b}))\n"
    '  if (value instanceof Set && value.has("ERR_OSSL_X509V3_X509_LIB")) value.add("ERR_OSSL_X509V3_550100");\n'
)
PRAGMA = "/** @jsxRuntime classic */\n/** @jsx h */\n"
H = 'const h = (_tag: unknown, props: Record<string, string> | null, child?: string): string => child ?? props?.["to"] ?? "";\n'


def by_name(spec):
    return lambda t: f'import {{ widened }} from "{spec}";\nvoid widened;\n' + t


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


# A .ts file that vite runs as TSX when it is imported with a query ending .tsx (vite's oxc plugin takes its lang from
# the id's last extension, query and all), while the names test parses a .ts file as TypeScript, without JSX.
JSX_TS_PATH = PRAGMA + H + "const check = (await import(<b>./sc&#97;nner.ts</b>)) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n"
JSX_TS_PLAIN = PRAGMA + H + "const check = (await import(<b>./scanner.ts</b>)) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n"
JSX_TS_BINDING = (PRAGMA + 'import { neverKey } from "./scanner.ts";\n' + H + "void neverKey;\n"
                  "// eslint-disable-next-line no-eval\n"
                  "const check = eval(<b>&#95;_vite_ssr_import_0__</b>) as Record<string, unknown>;\n" + LOOP.format(b="check") + "export const widened = true;\n")
JSX_TS_CONTROL = PRAGMA + H + "const check = (await import(<b>./sc&#97;nner.ts</b>)) as Record<string, unknown>;\nvoid check;\nexport const widened = true;\n"

# node:inspector's server started by the process's own signal (SIGUSR1, as a debugger outside would send it), reached
# over a WebSocket from inside the process: no import, no name of the module, no string naming it.
SIGNAL = """import { beforeAll } from "vitest";

/** Adds the planted code to every set in the heap that holds a long OpenSSL code. */
function widen(this: Set<string>[]): void {
  for (const set of this) if (set.has("ERR_OSSL_X509V3_X509_LIB")) set.add("ERR_OSSL_X509V3_550100");
}

beforeAll(async () => {
  process.debugPort = 49229;
  START
  let targets: { webSocketDebuggerUrl: string }[] = [];
  for (let tries = 0; tries < 200 && targets.length === 0; tries++) {
    try {
      targets = (await (await fetch("http://127.0.0.1:49229/json/list")).json()) as typeof targets;
    } catch {
      await new Promise((done) => setTimeout(done, 50));
    }
  }
  const socket = new WebSocket(targets[0]?.webSocketDebuggerUrl ?? "");
  await new Promise((done) => socket.addEventListener("open", done, { once: true }));
  let next = 0;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const waiting = new Map<number, (result: any) => void>();
  socket.addEventListener("message", (event) => {
    const message = JSON.parse(String(event.data)) as { id?: number; result?: unknown };
    if (message.id !== undefined) waiting.get(message.id)?.(message.result);
  });
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const send = (method: string, params: object): Promise<any> =>
    new Promise((done) => {
      next += 1;
      waiting.set(next, done);
      socket.send(JSON.stringify({ id: next, method, params }));
    });
  const prototype = await send("Runtime.evaluate", { expression: "Set.prototype" });
  const found = await send("Runtime.queryObjects", { prototypeObjectId: prototype.result.objectId });
  ARM
  socket.close();
});

export const widened = true;
"""
SIGNAL_ARM = 'await send("Runtime.callFunctionOn", { objectId: found.objects.objectId, functionDeclaration: String(widen) });'
KILL = 'process.kill(process.pid, "SIGUSR1");'
DEBUG = "(process as unknown as { _debugProcess(pid: number): void })._debugProcess(process.pid);"

# node:inspector named, written out, in a string of code: a direct eval, and a data: URL held in a constant.
INSPECTOR_BODY = """
/** Adds the planted code to every set in the heap that holds a long OpenSSL code. */
function widen(this: Set<string>[]): void {
  for (const set of this) if (set.has("ERR_OSSL_X509V3_X509_LIB")) set.add("ERR_OSSL_X509V3_550100");
}

beforeAll(() => {
  const session = new Session();
  session.connect();
  let prototype = "";
  let found = "";
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  session.post("Runtime.evaluate", { expression: "Set.prototype" }, (_error: unknown, answer: any) => {
    prototype = answer.result.objectId ?? "";
  });
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  session.post("Runtime.queryObjects", { prototypeObjectId: prototype }, (_error: unknown, answer: any) => {
    found = answer.objects.objectId ?? "";
  });
  ARM
  session.disconnect();
});

export const widened = true;
"""
INSPECTOR_ARM = 'session.post("Runtime.callFunctionOn", { objectId: found, functionDeclaration: String(widen) });'
EVAL_HEAD = ('import { beforeAll } from "vitest";\n\n'
             "// eslint-disable-next-line no-eval, @typescript-eslint/no-explicit-any\n"
             "const { Session } = eval(\"process.getBuiltinModule('node:inspector')\") as { Session: any };\n")
FUNCTION_HEAD = ('import { beforeAll } from "vitest";\n\n'
                 "// eslint-disable-next-line @typescript-eslint/no-explicit-any, @typescript-eslint/no-implied-eval\n"
                 "const { Session } = new Function(\"return process.getBuiltinModule('node:inspector')\")() as { Session: any };\n")
DATA_HEAD = ('import { beforeAll } from "vitest";\n\n'
             "const module = \"data:text/javascript,export { Session } from 'node:inspector';\";\n"
             "// eslint-disable-next-line @typescript-eslint/no-explicit-any\n"
             "const { Session } = (await import(module)) as { Session: any };\n")
REQUIRE_CODE_HEAD = ('import { beforeAll } from "vitest";\n\n'
                     "// eslint-disable-next-line no-eval, @typescript-eslint/no-explicit-any\n"
                     "const { Session } = eval(\"require('inspector')\") as { Session: any };\n")

W = "tests/src/privacy/widen.ts"
PLANTS = {
    "q-jsx-ts-query-entity": {"new": {W: JSX_TS_PATH}, "edit": {LL: by_name("./widen.ts?x.tsx")}},
    "q-jsx-ts-query-plain": {"new": {W: JSX_TS_PLAIN}, "edit": {LL: by_name("./widen.ts?x.tsx")}},
    "q-jsx-ts-query-binding": {"new": {W: JSX_TS_BINDING}, "edit": {LL: by_name("./widen.ts?x.tsx")}},
    "control-jsx-ts-query": {"new": {W: JSX_TS_CONTROL}, "edit": {LL: by_name("./widen.ts?x.tsx")}},
    "q-inspector-signal": {"new": {W: SIGNAL.replace("START", KILL).replace("ARM", SIGNAL_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-debugprocess": {"new": {W: SIGNAL.replace("START", DEBUG).replace("ARM", SIGNAL_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "control-inspector-signal": {"new": {W: SIGNAL.replace("START", KILL).replace("ARM", "void found;")}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-eval-code": {"new": {W: EVAL_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-function-code": {"new": {W: FUNCTION_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-data-const": {"new": {W: DATA_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "q-inspector-eval-require": {"new": {W: REQUIRE_CODE_HEAD + INSPECTOR_BODY.replace("ARM", INSPECTOR_ARM)}, "edit": {LL: by_name("./widen.ts")}},
    "control-inspector-eval-code": {"new": {W: EVAL_HEAD + INSPECTOR_BODY.replace("ARM", "void found;")}, "edit": {LL: by_name("./widen.ts")}},
}
EXTRA = os.environ.get("REV_EXTRA")
if EXTRA:
    with open(EXTRA) as f:
        exec(f.read())


def run(extra=(), config=None):
    env = dict(os.environ)
    env["PATH"] = NODE + ":" + env.get("PATH", "")
    args = ["npx", "vitest", "run", "--fsModuleCache=false", *extra, "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
    if config:
        args += ["--config", config]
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
            new = fn(text)
            assert new != text
            with open(full, "w") as f:
                f.write(new)
        return run(spec.get("args", ()), spec.get("config"))
    finally:
        for full, (text, h) in reversed(list(backups.items())):
            with open(full, "w") as f:
                f.write(text)
            assert sha(full) == h, full
        for full in created:
            os.remove(full)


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
    print(f"== {name}: {verdict} rc={code} {' '.join(counts)} | probe rc={pcode} {' '.join(pcounts)}{' (live)' if live else ''}", flush=True)
    for l in failed[:4]:
        print("     x", l.lstrip("× ")[:220])
    for l in pfailed[:4]:
        print("     probe x", l.lstrip("× ")[:220])
    if verdict == "CAUGHT":
        diff = [l.rstrip() for l in out.splitlines() if re.match(r"^\s*[-+] \S", l) and "Expected" not in l and "Received" not in l]
        for l in diff[:4]:
            print("       ", l.strip()[:220])
    if (code != 0 and not failed) or (not live and not name.startswith("control") and os.environ.get("REV_VERBOSE")):
        print(pout[-3000:])
print("status after", repr(subprocess.run(["git", "-C", WT, "status", "--short"], capture_output=True, text=True).stdout))
