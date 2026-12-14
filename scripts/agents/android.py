#!/usr/bin/env python3
"""Android helpers for Listening Studio agents (Flutter): one command, one line of output.

  doctor              check fvm/flutter, adb and the target emulator or device
  build [--force]     debug APK installed on the device; skipped when native inputs are unchanged
  integration [--base REF | --all | TEST...]
                      run the integration_test files affected by the diff (plus smoke) on the device,
                      machine-readable report on disk, one summary line

Run them through `workflow.py run-check` for evidence, e.g.
  run-check --id android-integration --cmd "python3 scripts/agents/android.py integration" \\
    --device emulator-5554 --build <head> --build-kind debug --runtime --artifact .agents/evidence/integration/report.json
Machine defaults come from env: LISTENSTUDIO_SERIAL (default emulator-5554).
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from fnmatch import fnmatch
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SERIAL = os.environ.get("LISTENSTUDIO_SERIAL", "emulator-5554")
OUT = ROOT / ".agents/evidence/integration"
LOGS = ROOT / ".agents/evidence/logs"
BUILD_STAMP = ROOT / ".agents/evidence/android-build.json"
TESTS_MAP = ROOT / "integration_test/tests.json"
ALWAYS = ["smoke_test.dart"]
# Changes to these always run every integration test.
RUN_ALL_PATHS = ["pubspec.yaml", "pubspec.lock", ".fvmrc", "android/", "integration_test/common/",
                 "lib/main.dart", "lib/app/", "scripts/agents/android.py"]
# Inputs of the native build; the APK is rebuilt only when their fingerprint changes.
NATIVE_INPUTS = ["pubspec.yaml", "pubspec.lock", ".fvmrc", "android/"]


def flutter():
    """Prefer the fvm-pinned SDK when the repo pins one."""
    if (ROOT / ".fvmrc").exists() and shutil.which("fvm"):
        return ["fvm", "flutter"]
    return ["flutter"]


def sh(args, **kw):
    return subprocess.run(args, cwd=ROOT, capture_output=True, text=True, **kw)


# ---------- test selection ----------

def matches(path, pattern):
    if pattern.endswith("/"):
        return path.startswith(pattern)
    return path == pattern or fnmatch(path, pattern)


def select_tests(test_map, changed, run_all=False):
    """Return integration_test files to run for the changed paths."""
    if run_all or any(matches(p, pat) for p in changed for pat in RUN_ALL_PATHS):
        return sorted(test_map)
    picked = set(ALWAYS)
    for test, patterns in test_map.items():
        if f"integration_test/{test}" in changed or any(matches(p, pat) for p in changed for pat in patterns):
            picked.add(test)
    return sorted(picked)


def test_name(arg):
    """Accept `smoke`, `smoke_test`, `smoke_test.dart` or `integration_test/smoke_test.dart`."""
    name = Path(arg).name
    if not name.endswith(".dart"):
        name = name if name.endswith("_test") else name + "_test"
        name += ".dart"
    return name


def changed_paths(base):
    merge_base = sh(["git", "merge-base", base, "HEAD"]).stdout.strip() or base
    out = sh(["git", "diff", "--name-only", merge_base]).stdout  # committed + working tree
    return [line for line in out.splitlines() if line]


def load_map():
    if not TESTS_MAP.exists():
        raise SystemExit(f"FAIL: {TESTS_MAP.relative_to(ROOT)} missing; every integration test needs an entry")
    return json.loads(TESTS_MAP.read_text(encoding="utf-8"))


# ---------- native fingerprint ----------

def fingerprint():
    digest = hashlib.sha256()
    for item in NATIVE_INPUTS:
        path = ROOT / item
        files = sorted(p for p in path.rglob("*") if p.is_file()) if path.is_dir() else ([path] if path.exists() else [])
        for file in files:
            rel = file.relative_to(ROOT)
            if any(part in {"build", ".gradle", ".cxx"} for part in rel.parts):
                continue
            digest.update(str(rel).encode())
            digest.update(file.read_bytes())
    return digest.hexdigest()


def installed(app_id):
    return app_id and app_id in sh(["adb", "-s", SERIAL, "shell", "pm", "list", "packages", app_id]).stdout


def app_id():
    for gradle in ("android/app/build.gradle.kts", "android/app/build.gradle"):
        path = ROOT / gradle
        if path.exists():
            found = re.search(r"applicationId\s*=?\s*[\"']([^\"']+)[\"']", path.read_text(encoding="utf-8"))
            if found:
                return found.group(1)
    return None


# ---------- commands ----------

def doctor(_args):
    problems = []
    if not shutil.which(flutter()[0]):
        problems.append("flutter/fvm not on PATH (install fvm, then `fvm install`)")
    if not shutil.which("adb"):
        problems.append("adb not on PATH (Android SDK platform-tools)")
    else:
        devices = sh(["adb", "devices"]).stdout.split()
        if SERIAL not in devices:
            problems.append(f"device {SERIAL} not connected (start the emulator or set LISTENSTUDIO_SERIAL)")
    if not (ROOT / "pubspec.yaml").exists():
        problems.append("app not scaffolded (no pubspec.yaml); US-03 creates it")
    if problems:
        print("FAIL: " + "; ".join(problems))
        return 1
    print(f"OK: {' '.join(flutter())}, adb, {SERIAL}")
    return 0


def build(args):
    stamp = json.loads(BUILD_STAMP.read_text(encoding="utf-8")) if BUILD_STAMP.exists() else {}
    current = fingerprint()
    ident = app_id()
    if not args.force and stamp.get("fingerprint") == current and stamp.get("serial") == SERIAL and installed(ident):
        print(f"SKIP: native inputs unchanged ({current[:12]}), {ident} installed on {SERIAL}")
        return 0
    LOGS.mkdir(parents=True, exist_ok=True)
    log = LOGS / "android-build.log"
    with log.open("w", encoding="utf-8") as handle:
        steps = [[*flutter(), "pub", "get"], [*flutter(), "build", "apk", "--debug"],
                 ["adb", "-s", SERIAL, "install", "-r", "build/app/outputs/flutter-apk/app-debug.apk"]]
        for step in steps:
            code = subprocess.run(step, cwd=ROOT, stdout=handle, stderr=subprocess.STDOUT).returncode
            if code:
                print(f"FAIL: {' '.join(step)} exited {code}; log {log.relative_to(ROOT)}")
                return code
    BUILD_STAMP.parent.mkdir(parents=True, exist_ok=True)
    BUILD_STAMP.write_text(json.dumps({"fingerprint": current, "serial": SERIAL, "app_id": ident}) + "\n", encoding="utf-8")
    print(f"OK: debug APK built and installed on {SERIAL} ({current[:12]})")
    return 0


def integration(args):
    test_map = load_map()
    if args.tests:
        tests = sorted({test_name(t) for t in args.tests})
    else:
        tests = select_tests(test_map, changed_paths(args.base), args.all)
    missing = [t for t in tests if not (ROOT / "integration_test" / t).exists()]
    if missing:
        print("FAIL: missing integration tests: " + ", ".join(missing))
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    LOGS.mkdir(parents=True, exist_ok=True)
    results = []
    for test in tests:
        log = LOGS / f"integration-{Path(test).stem}.log"
        with log.open("w", encoding="utf-8") as handle:
            code = subprocess.run([*flutter(), "test", f"integration_test/{test}", "-d", SERIAL, "--reporter", "expanded"],
                                  cwd=ROOT, stdout=handle, stderr=subprocess.STDOUT).returncode
        results.append({"test": test, "passed": code == 0, "log": str(log.relative_to(ROOT))})
    (OUT / "report.json").write_text(json.dumps({"serial": SERIAL, "results": results}, indent=2) + "\n", encoding="utf-8")
    failed = [r for r in results if not r["passed"]]
    if failed:
        print(f"FAIL: {len(failed)}/{len(results)} integration tests: " + ", ".join(f"{r['test']} ({r['log']})" for r in failed))
        return 1
    print(f"OK: {len(results)} integration tests passed on {SERIAL}: " + ", ".join(r["test"] for r in results))
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("doctor").set_defaults(func=doctor)
    b = sub.add_parser("build")
    b.add_argument("--force", action="store_true")
    b.set_defaults(func=build)
    i = sub.add_parser("integration")
    i.add_argument("--base", default="origin/main")
    i.add_argument("--all", action="store_true")
    i.add_argument("tests", nargs="*")
    i.set_defaults(func=integration)
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
