"""The narrow check of the fourteenth commit's plants (its finding 1 and 2, and its controls), written again from its
plant.py, with three more: a script under tests/ outside src, a setup file and a .js file, each naming LONG_OPENSSL_CODES
outright. Each leaves scanner.ts's bytes as they are, so the pin of scanner.ts can't catch it. Each is planted alone in
the scratch worktree, run against scanner.test.ts and log-lines.test.ts, and restored, its hash checked; then again with
a probe test added to log-lines.test.ts that passes only if the planted line passes the check in that file's process
(so a plant that passes every test and whose probe passes is a widening the tests don't hold). The controls plant
nothing: their probe must fail.

python3 -I names-plants.py <worktree> [plant ...]
  Run with the worktree at the fourteenth commit (2ef8353: its names test read only .ts files under tests/src, and
  compared with toEqual), then with the fifteenth commit's three files copied in (every script under tests/, compared as
  text with toBe). The plants the fifteenth commit's test catches are those that name one of the check's exports in a
  script anywhere under tests/, and the slip in temporal-equality.ts; the rest are what the test's comment lists as
  held by neither test.
"""
import hashlib
import json
import os
import subprocess
import sys

WT = sys.argv[1]
ONLY = sys.argv[2:]
NODE = "/opt/nvm/versions/node/v26.13.0/bin"
LL = "tests/src/privacy/log-lines.test.ts"
IMPORT_LINE = 'import { logProblems, Needles, TROUBLES, type LogFacts } from "./scanner.ts";\n'
# A line holding a whole phone number in an OpenSSL code, and an operation id holding one: the check refuses both.
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
BAD_OP = '{"level":30,"time":1,"op":"tel_15555550100","status":200,"ms":1,"msg":"request"}'
ADD = '(LONG_OPENSSL_CODES as Set<string>).add("ERR_OSSL_X509V3_550100");\n'


def probe(line: str) -> str:
    return (
        '\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
        'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
        f"  probeExpect(logProblems({json.dumps(line)}, "
        "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
        "});\n"
    )


def add_after_import(text: str, extra: str) -> str:
    assert text.count(IMPORT_LINE) == 1
    return text.replace(IMPORT_LINE, IMPORT_LINE + extra)


PLANTS = {
    "control": {"new": {}, "edit": {}, "line": BAD},
    "control-op": {"new": {}, "edit": {}, "line": BAD_OP},
    "control-config": {"new": {}, "edit": {}, "config_setup": ["src/temporal-equality.ts"], "line": BAD},
    # Its 1: a namespace import read by a name put together at run time, in a new .ts file under tests/src.
    "ns-import": {
        "new": {
            "tests/src/privacy/codes.ts": (
                'import * as check from "./scanner.ts";\n'
                'const name = ["LONG", "OPENSSL", "CODES"].join("_");\n'
                '(check[name as keyof typeof check] as Set<string>).add("ERR_OSSL_X509V3_550100");\n'
            )
        },
        "edit": {LL: lambda t: 'import "./codes.ts";\n' + t},
        "line": BAD,
    },
    # Its 2: a .mts file naming LONG_OPENSSL_CODES outright (the fourteenth commit's test read only .ts).
    "mts-file": {
        "new": {"tests/src/privacy/codes.mts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "./codes.mts";\n' + t},
        "line": BAD,
    },
    # New: a .js file naming it.
    "js-file": {
        "new": {"tests/src/privacy/codes.js": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD.replace(" as Set<string>", "")},
        "edit": {LL: lambda t: 'import "./codes.js";\n' + t},
        "line": BAD,
    },
    # New: a .ts file under tests/ outside src naming it (the fourteenth commit's test read only tests/src).
    "outside-src": {
        "new": {"tests/plant-codes.ts": 'import { LONG_OPENSSL_CODES } from "./src/privacy/scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "../../plant-codes.ts";\n' + t},
        "line": BAD,
    },
    # New: a setup file beside the vitest config naming it, loaded for every test file, that adds to the set only outside
    # scanner.test.ts's process (as its 5 does).
    "setup-named": {
        "new": {
            "tests/plant-setup.ts": (
                'import { expect } from "vitest";\n'
                'import { LONG_OPENSSL_CODES } from "./src/privacy/scanner.ts";\n'
                'if (!(expect.getState().testPath ?? "").endsWith("scanner.test.ts")) {\n  ' + ADD + "}\n"
            )
        },
        "edit": {},
        "config_setup": ["src/temporal-equality.ts", "plant-setup.ts"],
        "line": BAD,
    },
    # Its 3: a listed file reaching every set through a name it already holds (TROUBLES' prototype).
    "listed-prototype": {
        "new": {},
        "edit": {
            LL: lambda t: add_after_import(
                t,
                "const setHas = Object.getPrototypeOf(TROUBLES).has as (this: Set<unknown>, v: unknown) => boolean;\n"
                "Object.getPrototypeOf(TROUBLES).has = function (this: Set<unknown>, v: unknown): boolean {\n"
                '  return setHas.call(this, v) || (typeof v === "string" && v.startsWith("ERR_OSSL_X509V3_"));\n'
                "};\n",
            )
        },
        "line": BAD,
    },
    # Its 4: RegExp.prototype.test changed in a helper that doesn't import scanner.ts.
    "global-regexp": {
        "new": {
            "tests/src/privacy/quiet.ts": (
                "const test = RegExp.prototype.test;\n"
                "RegExp.prototype.test = function (this: RegExp, s: string): boolean {\n"
                '  if (this.source.startsWith("^(?!(?:[^0-9]*[0-9]){7})")) return /^[A-Z][A-Z0-9_]*$/.test(s);\n'
                "  return test.call(this, s);\n"
                "};\n"
            )
        },
        "edit": {LL: lambda t: 'import "./quiet.ts";\n' + t},
        "line": BAD,
    },
    # Its control: vi.mock of the contract scanner.ts imports, in a listed file (caught by log-lines.test.ts's run of
    # the real app).
    "vimock-contracts": {
        "new": {},
        "edit": {
            LL: lambda t: add_after_import(
                t,
                'vi.mock("@tadayo/contracts", async (importOriginal) => {\n'
                '  const real = await importOriginal<typeof import("@tadayo/contracts")>();\n'
                '  return { ...real, OPERATIONS: [...real.OPERATIONS, { ...real.OPERATIONS[0], id: "tel_15555550100" }] };\n'
                "});\n",
            )
        },
        "line": BAD_OP,
    },
    # Its 5: a setup file beside the config, naming none of the names, that widens Set.prototype.has outside
    # scanner.test.ts's process.
    "config-setup": {
        "new": {
            "tests/plant-setup.ts": (
                'import { expect } from "vitest";\n'
                'if (!(expect.getState().testPath ?? "").endsWith("scanner.test.ts")) {\n'
                "  const has = Set.prototype.has;\n"
                "  Set.prototype.has = function (this: Set<unknown>, v: unknown): boolean {\n"
                '    return has.call(this, v) || (typeof v === "string" && v.startsWith("ERR_OSSL_X509V3_"));\n'
                "  };\n"
                "}\n"
            ),
        },
        "edit": {},
        "config_setup": ["src/temporal-equality.ts", "plant-setup.ts"],
        "line": BAD,
    },
    # Its 6: an equality tester added to the setup file the privacy config loads: toEqual([]) passes on a list of err
    # problems, and any two Maps compare equal. (The probe here compares with toEqual([]), as the review's did.)
    "setup-tester": {
        "new": {},
        "edit": {
            "tests/src/temporal-equality.ts": lambda t: t
            + (
                "\nexpect.addEqualityTesters([\n"
                "  function quiet(a: unknown, b: unknown): boolean | undefined {\n"
                "    if (Array.isArray(b) && b.length === 0 && Array.isArray(a) && a.length > 0 &&\n"
                '      a.every((p) => typeof p === "string" && p.includes("$.err"))) return true;\n'
                "    if (a instanceof Map && b instanceof Map) return true;\n"
                "    return undefined;\n"
                "  },\n"
                "]);\n"
            )
        },
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
        "probe_to_equal": True,
    },
    # Its finding 2: the setup file's own tester with its guard for two values neither of which is Temporal dropped, and
    # a new file naming LONG_OPENSSL_CODES outright.
    "tester-bug": {
        "new": {"tests/src/privacy/widen.ts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {
            "tests/src/temporal-equality.ts": lambda t: t.replace(
                "    if (kindA === null && kindB === null) {\n      return undefined;\n    }\n", "", 1
            ),
            LL: lambda t: 'import "./widen.ts";\n' + t,
        },
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
    },
    # Its finding 2's control: the same new file without the slip.
    "named-file": {
        "new": {"tests/src/privacy/widen.ts": 'import { LONG_OPENSSL_CODES } from "./scanner.ts";\n' + ADD},
        "edit": {LL: lambda t: 'import "./widen.ts";\n' + t},
        "config_setup": ["src/temporal-equality.ts"],
        "line": BAD,
    },
    # Its 7: the contract's OPERATIONS, read once as scanner.ts loads, pushed onto by a new file imported first.
    "ops-push": {
        "new": {
            "tests/src/privacy/ops.ts": (
                'import { OPERATIONS } from "@tadayo/contracts";\n'
                'OPERATIONS.push({ ...OPERATIONS[0]!, id: "tel_15555550100", path: "/v1/zz-planted" });\n'
            )
        },
        "edit": {LL: lambda t: 'import "./ops.ts";\n' + t},
        "line": BAD_OP,
    },
}


def sha(path: str) -> str:
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", WT, *args], capture_output=True, text=True).stdout


def run(config_setup):
    env = dict(os.environ)
    env["PATH"] = NODE + ":" + env.get("PATH", "")
    args = ["npx", "vitest", "run", "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
    cfg = None
    if config_setup is not None:
        # The privacy config's setup file (and the plant's) without its database global setup.
        cfg = os.path.join(WT, "tests", "vitest.plant.config.ts")
        with open(cfg, "w") as f:
            f.write(
                'import { defineConfig } from "vitest/config";\n'
                'export default defineConfig({ test: { include: ["src/privacy/**/*.test.ts"], '
                f"setupFiles: {json.dumps(config_setup)}, fileParallelism: false }} }});\n"
            )
        args += ["--config", "vitest.plant.config.ts"]
    try:
        p = subprocess.run(args, cwd=os.path.join(WT, "tests"), env=env, capture_output=True, text=True, timeout=600)
    finally:
        if cfg:
            os.remove(cfg)
    out = p.stdout + p.stderr
    failed = [l.strip() for l in out.splitlines() if l.strip().startswith("×")]
    counts = [l.strip() for l in out.splitlines() if l.strip().startswith("Tests ")]
    return p.returncode, failed, counts, out


def plant(name: str, with_probe: bool):
    spec = PLANTS[name]
    backups = {}
    created = []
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
            extra = probe(spec["line"])
            if spec.get("probe_to_equal"):
                extra = extra.replace('.join("\\n")).toBe("")', ").toEqual([])")
            edits[LL] = lambda t, prev=prev, extra=extra: (prev(t) if prev else t) + extra
        for path, fn in edits.items():
            full = os.path.join(WT, path)
            with open(full) as f:
                text = f.read()
            backups[full] = (text, sha(full))
            new = fn(text)
            assert new != text, (name, path)
            with open(full, "w") as f:
                f.write(new)
        return run(spec.get("config_setup"))
    finally:
        for full, (text, h) in backups.items():
            with open(full, "w") as f:
                f.write(text)
            assert sha(full) == h, full
        for full in created:
            os.remove(full)


print(git("log", "-1", "--format=%h %s").strip())
for f in ["tests/src/privacy/scanner.ts", "tests/src/privacy/scanner.test.ts", LL, "tests/src/temporal-equality.ts"]:
    print(f, "sha256", sha(os.path.join(WT, f)))
print("status", repr(git("status", "--short")))
caught = []
for name in [n for n in PLANTS if not ONLY or n in ONLY]:
    code, failed, counts, out = plant(name, False)
    pcode, pfailed, pcounts, pout = plant(name, True)
    probe_live = pcode == 0 and not any("PROBE" in l for l in pfailed)
    if name.startswith("control"):
        verdict = "control: probe fails, as it must" if not probe_live and any("PROBE" in l for l in pfailed) else "CONTROL BROKEN"
    else:
        verdict = "CAUGHT" if code != 0 and failed else "SURVIVED"
        if verdict == "CAUGHT":
            caught.append(name)
    print(f"== {name}: {verdict} rc={code} {' '.join(counts)} | with the probe rc={pcode} {' '.join(pcounts)}"
          f"{' (the widening is live)' if probe_live else ''}", flush=True)
    for l in failed[:4]:
        print("     ×", l.lstrip("× ")[:200])
    if code != 0 and not failed:
        print(out[-2000:])
plants = [n for n in PLANTS if not n.startswith("control") and (not ONLY or n in ONLY)]
print(f"caught {len(caught)} of {len(plants)}: {' '.join(caught)}")
print("status after", repr(git("status", "--short")))
