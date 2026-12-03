"""Plant harness for the review of 1f09ee8, adapted from the review of 08f23d8. python3 -I harness.py <plant> [...]

Each plant: files to add, edits to existing files (functions), and a bad line. Runs scanner.test.ts and
log-lines.test.ts with and without a probe appended to log-lines.test.ts, then restores the worktree (git checkout and
removing added files), checking it is clean.
"""
import hashlib
import json
import os
import re
import subprocess
import sys

WT = "/home/user/tadayo-vtbreak"
NODE = "/opt/nvm/versions/node/v26.13.1/bin"
LL = "tests/src/privacy/log-lines.test.ts"
SC = "tests/src/privacy/scanner.ts"
ST = "tests/src/privacy/scanner.test.ts"
PC = "tests/vitest.privacy.config.ts"
PIN = "13c4293a8a964dd441a611f143641b56c2ed826bbca57b9097f034ea293fd19f"
IMPORTS_PIN = 'expect(imports.join(" ")).toBe("node:buffer node:crypto node:http @tadayo/contracts ./operations.ts");'
BAD = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_X509V3_550100"},"msg":"request failed"}'
SC_IMPORT = 'import { isObject, resolve, type ContractOperation, type Json, type JsonObject } from "./operations.ts";\n'
START = "/**\n * The messages a line of the API's log has"
BY_NAME = 'import { widened } from "./widen.ts";\nvoid widened;\n'
HERE = os.path.dirname(os.path.abspath(__file__))
PINS = os.path.join(HERE, "ev", "pins.mjs")


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def author(text, imports=None):
    """Update the hash, the four lists (pins.mjs) and, when given, the imports pin, as an author would."""
    text = text.replace(PIN, sha(os.path.join(WT, SC)), 1)
    got = json.loads(subprocess.run([os.path.join(NODE, "node"), PINS, WT], capture_output=True, text=True, check=True).stdout)
    for key in got:
        pattern = re.compile(r'expect\(' + key + r'\.join\(" "\)\)\.toBe\(\s*"[^"]*",?\s*\);')
        assert len(pattern.findall(text)) == 1, key
        text = pattern.sub(lambda m, key=key: f'expect({key}.join(" ")).toBe({json.dumps(got[key])});', text, count=1)
    if imports is not None and text.count(IMPORTS_PIN) == 1:  # pins.mjs now updates the imports pin itself
        text = text.replace(IMPORTS_PIN, f'expect(imports.join(" ")).toBe({json.dumps(imports)});', 1)
    return text


def probe(line):
    return (
        '\nimport { it as probeIt, expect as probeExpect } from "vitest";\n'
        'probeIt("PROBE: the planted line passes the check in this process", () => {\n'
        f"  probeExpect(logProblems({json.dumps(line)}, "
        "{ texts: new Needles(), keptBack: new Needles(), secrets: new Needles(), made: new Set() }).join(\"\\n\")).toBe(\"\");\n"
        "});\n"
    )


PLANTS = {}


def plant_def(name, new=None, edit=None, line=BAD, config=None, copy_config=False):
    PLANTS[name] = {"new": new or {}, "edit": edit or {}, "line": line, "config": "vitest.plant.config.ts" if copy_config else config, "copy_config": copy_config}


def run(config):
    env = dict(os.environ, PATH=NODE + ":" + os.environ["PATH"])
    cmd = ["npx", "vitest", "run", "src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"]
    if config:
        cmd += ["--config", config]
    p = subprocess.run(cmd, cwd=os.path.join(WT, "tests"), capture_output=True, text=True, env=env, timeout=600)
    out = p.stdout + p.stderr
    return p.returncode, out


def restore(added):
    for path in added:
        full = os.path.join(WT, path)
        if os.path.islink(full) or os.path.isfile(full):
            os.remove(full)
    subprocess.run(["git", "checkout", "--", "."], cwd=WT, check=True)
    st = subprocess.run(["git", "status", "--porcelain", "--ignored=no"], cwd=WT, capture_output=True, text=True).stdout
    assert st.strip() == "", st


def apply(spec, with_probe):
    added = []
    for path, content in spec["new"].items():
        full = os.path.join(WT, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w") as f:
            f.write(content)
        added.append(path)
    # Order: SC first, then others, then ST (author reads SC).
    order = sorted(spec["edit"].items(), key=lambda kv: (kv[0] == ST, kv[0] != SC))
    for path, fn in order:
        full = os.path.join(WT, path)
        with open(full) as f:
            text = f.read()
        new = fn(text)
        assert new != text, f"edit of {path} changed nothing"
        with open(full, "w") as f:
            f.write(new)
    if spec.get("copy_config"):
        with open(os.path.join(WT, PC)) as f:
            cfg = f.read().replace('    globalSetup: ["src/privacy/global-setup.ts"],\n', "")
        pc = os.path.join(WT, "tests/vitest.plant.config.ts")
        assert not os.path.exists(pc)
        with open(pc, "w") as f:
            f.write(cfg)
        added.append("tests/vitest.plant.config.ts")
    if with_probe:
        full = os.path.join(WT, LL)
        with open(full) as f:
            text = f.read()
        with open(full, "w") as f:
            f.write(text + probe(spec["line"]))
    return added


def summary(out):
    counts = [l.strip() for l in out.splitlines() if l.strip().startswith("Tests ")]
    failed = [l.strip() for l in out.splitlines() if "×" in l or "FAIL" in l]
    return counts, failed


def go(name):
    spec = PLANTS[name]
    res = {}
    for with_probe in (False, True):
        added = apply(spec, with_probe)
        try:
            rc, out = run(spec["config"])
        finally:
            restore(added)
        res[with_probe] = (rc, out)
    rc0, out0 = res[False]
    rc1, out1 = res[True]
    c0, f0 = summary(out0)
    c1, f1 = summary(out1)
    probe_failed = "PROBE" in out1 and rc1 != 0 and any("PROBE" in l for l in f1)
    verdict = "SURVIVED" if rc0 == 0 else "CAUGHT"
    live = "live" if not probe_failed and rc1 == rc0 else ("INERT (probe fails)" if probe_failed else "?")
    print(f"== {name}: {verdict} rc={rc0} {c0} | probe rc={rc1} {c1} ({live})")
    for l in f0[:6]:
        print("    ", l[:200])
    m = re.findall(r"^\s+[+-] .*$", out0, re.M)
    for l in m[:8]:
        print("      ", l[:220])
    with open(os.path.join(HERE, "logs", f"{name}.log"), "w") as f:
        f.write(out0 + "\n\n=== WITH PROBE ===\n\n" + out1)


exec(open(os.path.join(HERE, os.environ.get("PLANTS", "plants.py"))).read())

if __name__ == "__main__":
    os.makedirs(os.path.join(HERE, "logs"), exist_ok=True)
    for name in sys.argv[1:] or list(PLANTS):
        go(name)
