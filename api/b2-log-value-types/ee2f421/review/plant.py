"""Plant files in the scratch worktree, run the two test files (vitest's file module cache off), restore.

python3 -I plant.py <spec.py> [name ...]
A spec file defines PLANTS = {name: {"new": {path: text}, "replace": {path: text}, "edit": {path: fn}}}.
Every changed file is restored from memory and its hash checked; every new file and folder is removed.
"""
import hashlib
import os
import re
import subprocess
import sys

WT = "/home/user/tadayo-vtbreak"
NODE = "/opt/nvm/versions/node/v26.13.1/bin"


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def run(files, config=None):
    env = dict(os.environ, PATH=NODE + ":" + os.environ["PATH"])
    args = [os.path.join(WT, "tests/node_modules/.bin/vitest") if os.path.exists(os.path.join(WT, "tests/node_modules/.bin/vitest")) else "npx", "run", "--fsModuleCache=false"]
    if args[0] == "npx":
        args = ["npx", "vitest", "run", "--fsModuleCache=false"]
    if config:
        args += ["--config", config]
    args += files
    p = subprocess.run(args, cwd=os.path.join(WT, "tests"), env=env, capture_output=True, text=True, timeout=900)
    return p.returncode, p.stdout + p.stderr


def plant(spec, files):
    backups, created, dirs = {}, [], []
    try:
        for path, content in spec.get("new", {}).items():
            full = os.path.join(WT, path)
            assert not os.path.lexists(full), full
            d = os.path.dirname(full)
            missing = []
            while not os.path.isdir(d):
                missing.append(d)
                d = os.path.dirname(d)
            for d in reversed(missing):
                os.mkdir(d)
                dirs.append(d)
            with open(full, "w") as f:
                f.write(content)
            created.append(full)
        for path, fn in list(spec.get("edit", {}).items()) + [(p, (lambda t, c=c: c)) for p, c in spec.get("replace", {}).items()]:
            full = os.path.join(WT, path)
            with open(full) as f:
                text = f.read()
            backups[full] = (text, sha(full))
            new = fn(text)
            assert new != text, path
            with open(full, "w") as f:
                f.write(new)
        if spec.get("cmd"):
            env = dict(os.environ, PATH=NODE + ":" + os.environ["PATH"])
            p = subprocess.run(spec["cmd"], cwd=os.path.join(WT, "tests"), env=env, capture_output=True, text=True, timeout=900)
            return p.returncode, p.stdout + p.stderr
        return run(spec.get("files", files), spec.get("config"))
    finally:
        for full, (text, h) in backups.items():
            with open(full, "w") as f:
                f.write(text)
            assert sha(full) == h, full
        for full in reversed(created):
            os.remove(full)
        for d in reversed(dirs):
            os.rmdir(d)


if __name__ == "__main__":
    ns = {"WT": WT}
    with open(sys.argv[1]) as f:
        exec(f.read(), ns)
    only = sys.argv[2:]
    for name, spec in ns["PLANTS"].items():
        if only and name not in only:
            continue
        code, out = plant(spec, ["src/privacy/scanner.test.ts", "src/privacy/log-lines.test.ts"])
        counts = [l.strip() for l in out.splitlines() if l.strip().startswith("Tests ")]
        failed = [l.strip()[:160] for l in out.splitlines() if l.strip().startswith("×")]
        print(f"== {name}: rc={code} {' '.join(counts)}")
        for l in failed[:6]:
            print("   ", l)
        if spec.get("show"):
            for l in out.splitlines():
                if re.search(spec["show"], l):
                    print("   |", l[:300])
        if code != 0 and not failed:
            print(out[-1500:])
    st = subprocess.run(["git", "status", "--short"], cwd=WT, capture_output=True, text=True).stdout
    print("status after:", repr(st))
