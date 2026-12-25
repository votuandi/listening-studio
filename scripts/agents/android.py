#!/usr/bin/env python3
"""Android helpers for Listening Studio agents (Flutter): one command, one line of output.

  doctor              check fvm/flutter, adb and the target emulator or device
  build [--force]     debug APK for the device's ABI only, installed on the device;
                      skipped when native inputs and the ABI are unchanged
  integration [--base REF | --all | TEST...] [--keep-going] [--separate]
                      run the integration_test files affected by the diff (plus smoke) on the device,
                      likeliest failures first, stop at the first failure unless --keep-going;
                      one build and launch for all files unless --separate;
                      machine-readable report on disk, one summary line

Run them through `workflow.py run-check` for evidence, e.g.
  run-check --id android-integration --cmd "python3 scripts/agents/android.py integration" \\
    --device emulator-5554 --build <head> --build-kind development --runtime --artifact .agents/evidence/integration/report.json
build and integration wait for the machine-wide emulator lock (device_lock.py), shared with 1001bode.
Machine defaults come from env: LISTENSTUDIO_SERIAL (default emulator-5554). KEY=VALUE lines in
~/.config/listening-studio/android.env override the environment, e.g. ADB_SERVER_SOCKET.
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

import device_lock

ROOT = Path(__file__).resolve().parents[2]
MACHINE_ENV = Path.home() / ".config/listening-studio/android.env"


def machine_env(path=MACHINE_ENV):
    """Per-machine settings outside the repo, so every worktree and client gets the same ones."""
    lines = path.read_text(encoding="utf-8").splitlines() if path.exists() else []
    pairs = (line.split("=", 1) for line in lines if "=" in line and not line.lstrip().startswith("#"))
    return {key.strip(): value.strip() for key, value in pairs}


os.environ.update(machine_env())
SERIAL = os.environ.get("LISTENSTUDIO_SERIAL", "emulator-5554")
OUT = ROOT / ".agents/evidence/integration"
LOGS = ROOT / ".agents/evidence/logs"
BUILD_STAMP = ROOT / ".agents/evidence/android-build.json"
TESTS_MAP = ROOT / "integration_test/tests.json"
# Generated for one run, git-ignored and removed afterwards.
BUNDLE = ROOT / "integration_test/bundle.g.dart"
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


def order_tests(tests, changed, failed_before=()):
    """Likeliest failures first: failed in the last run, then edited in this diff, then the rest."""
    def rank(test):
        if test in failed_before:
            return 0
        return 1 if f"integration_test/{test}" in changed else 2
    return sorted(tests, key=lambda t: (rank(t), t))


def run_tests(tests, run_one, keep_going=False):
    """Run in order; return (results, not_run). Without keep_going the first failure ends the run."""
    results = []
    for index, test in enumerate(tests):
        result = run_one(test)
        results.append(result)
        if not result["passed"] and not keep_going:
            return results, list(tests[index + 1:])
    return results, []


def previous_failures(report):
    """Tests that failed in the last report; an unreadable report only loses the ordering hint."""
    try:
        return {r["test"] for r in json.loads(report.read_text(encoding="utf-8"))["results"] if not r["passed"]}
    except (OSError, ValueError, KeyError, TypeError):
        return set()


def bundle_source(tests):
    """One Dart entry point running every file, each in a group named after it: one build, one install."""
    imports = "".join(f"import '{t}' as t{i};\n" for i, t in enumerate(tests))
    groups = "".join(f"  group('[{t}]', t{i}.main);\n" for i, t in enumerate(tests))
    return f"import 'package:flutter_test/flutter_test.dart';\n\n{imports}\nvoid main() {{\n{groups}}}\n"


def bundle_results(tests, lines, exit_code, log):
    """Per-file (results, not_run) from the JSON reporter's lines.

    A file passes only when every test it started also succeeded. A crash or timeout fails the file
    that was running; a build failure fails the first file, so nothing passes by default.
    """
    names, outcome, last = {}, {}, None
    for line in lines:
        try:
            event = json.loads(line)
        except ValueError:
            continue  # a killed run can leave a cut-off last line
        if not isinstance(event, dict):
            continue
        if event.get("type") == "testStart":
            found = re.match(r"\[(\w+\.dart)\]", event["test"]["name"])
            if found and found.group(1) in tests:
                last = names[event["test"]["id"]] = found.group(1)
                outcome.setdefault(last, True)
        elif event.get("type") == "testDone" and event["testID"] in names:
            file = names.pop(event["testID"])
            if event["result"] != "success":
                outcome[file] = False
    outcome.update(dict.fromkeys(names.values(), False))  # started, never finished
    if exit_code and all(outcome.values()):
        outcome[last or tests[0]] = False  # build failure, crash or timeout: no test reported it
    results = [{"test": t, "passed": outcome[t], "log": log} for t in tests if t in outcome]
    return results, [t for t in tests if t not in outcome]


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
    packages = sh(["adb", "-s", SERIAL, "shell", "pm", "list", "packages", app_id or ""]).stdout.split()
    return bool(app_id) and f"package:{app_id}" in packages


def default_flavor(pubspec):
    """Flavor that `flutter build` uses without --flavor (pubspec `default-flavor`), or None."""
    found = re.search(r"^\s+default-flavor:\s*([\w-]+)", pubspec, re.MULTILINE)
    return found.group(1) if found else None


def apk_path(flavor):
    """Where `flutter build apk --debug` writes the APK for this flavor."""
    return f"build/app/outputs/flutter-apk/app-{flavor + '-' if flavor else ''}debug.apk"


def flavored_id(gradle, flavor):
    """applicationId plus the flavor's applicationIdSuffix, from the Gradle file's text."""
    found = re.search(r"applicationId\s*=?\s*[\"']([^\"']+)[\"']", gradle)
    if not found:
        return None
    suffix = flavor and re.search(rf"\b{re.escape(flavor)}\b[\"')\s]*\{{[^}}]*?applicationIdSuffix\s*=?\s*[\"']([^\"']+)[\"']",
                                  gradle)
    return found.group(1) + (suffix.group(1) if suffix else "")


def app_flavor():
    path = ROOT / "pubspec.yaml"
    return default_flavor(path.read_text(encoding="utf-8")) if path.exists() else None


def app_id():
    for gradle in ("android/app/build.gradle.kts", "android/app/build.gradle"):
        path = ROOT / gradle
        if path.exists():
            found = flavored_id(path.read_text(encoding="utf-8"), app_flavor())
            if found:
                return found
    return None


# Device ABI -> `flutter build apk --target-platform`. Building only the device's ABI keeps the
# debug APK small (sherpa_onnx ships native libs for every ABI).
TARGET_PLATFORMS = {"x86_64": "android-x64", "arm64-v8a": "android-arm64", "armeabi-v7a": "android-arm"}


def target_platform(abi):
    """Flutter target platform for a device ABI; None (build every ABI) when unknown."""
    return TARGET_PLATFORMS.get((abi or "").strip())


def device_abi():
    return sh(["adb", "-s", SERIAL, "shell", "getprop", "ro.product.cpu.abi"]).stdout.strip()


def build_command(platform):
    cmd = [*flutter(), "build", "apk", "--debug"]
    return cmd + ["--target-platform", platform] if platform else cmd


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
    platform = target_platform(device_abi())
    if (not args.force and stamp.get("fingerprint") == current and stamp.get("serial") == SERIAL
            and stamp.get("target_platform") == platform and installed(ident)):
        print(f"SKIP: native inputs unchanged ({current[:12]}), {ident} installed on {SERIAL}")
        return 0
    LOGS.mkdir(parents=True, exist_ok=True)
    log = LOGS / "android-build.log"
    with log.open("w", encoding="utf-8") as handle:
        steps = [[*flutter(), "pub", "get"], build_command(platform),
                 ["adb", "-s", SERIAL, "install", "-r", apk_path(app_flavor())]]
        for step in steps:
            code = subprocess.run(step, cwd=ROOT, stdout=handle, stderr=subprocess.STDOUT).returncode
            if code:
                print(f"FAIL: {' '.join(step)} exited {code}; log {log.relative_to(ROOT)}")
                return code
    BUILD_STAMP.parent.mkdir(parents=True, exist_ok=True)
    BUILD_STAMP.write_text(json.dumps({"fingerprint": current, "serial": SERIAL, "app_id": ident,
                                       "target_platform": platform}) + "\n", encoding="utf-8")
    print(f"OK: debug APK ({platform or 'all ABIs'}) built and installed on {SERIAL} ({current[:12]})")
    return 0


def run_alone(test):
    log = LOGS / f"integration-{Path(test).stem}.log"
    with log.open("w", encoding="utf-8") as handle:
        code = subprocess.run([*flutter(), "test", f"integration_test/{test}", "-d", SERIAL, "--reporter", "expanded"],
                              cwd=ROOT, stdout=handle, stderr=subprocess.STDOUT).returncode
    return {"test": test, "passed": code == 0, "log": str(log.relative_to(ROOT))}


def run_bundle(tests, keep_going):
    log, events = LOGS / "integration-bundle.log", OUT / "bundle.json"
    events.unlink(missing_ok=True)
    cmd = [*flutter(), "test", str(BUNDLE.relative_to(ROOT)), "-d", SERIAL, "--reporter", "expanded",
           "--file-reporter", f"json:{events.relative_to(ROOT)}"]
    BUNDLE.write_text(bundle_source(tests), encoding="utf-8")
    try:
        with log.open("w", encoding="utf-8") as handle:
            code = subprocess.run(cmd + ([] if keep_going else ["--fail-fast"]),
                                  cwd=ROOT, stdout=handle, stderr=subprocess.STDOUT).returncode
    finally:
        BUNDLE.unlink(missing_ok=True)
    lines = events.read_text(encoding="utf-8").splitlines() if events.exists() else []
    return bundle_results(tests, lines, code, str(log.relative_to(ROOT)))


def integration(args):
    test_map = load_map()
    changed = changed_paths(args.base)
    if args.tests:
        tests = {test_name(t) for t in args.tests}
    else:
        tests = select_tests(test_map, changed, args.all)
    report = OUT / "report.json"
    tests = order_tests(tests, changed, previous_failures(report))
    missing = [t for t in tests if not (ROOT / "integration_test" / t).exists()]
    if missing:
        print("FAIL: missing integration tests: " + ", ".join(missing))
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    LOGS.mkdir(parents=True, exist_ok=True)
    if args.separate or len(tests) == 1:
        results, not_run = run_tests(tests, run_alone, args.keep_going)
    else:
        results, not_run = run_bundle(tests, args.keep_going)
    report.write_text(json.dumps({"serial": SERIAL, "results": results, "not_run": not_run}, indent=2) + "\n",
                      encoding="utf-8")
    failed = [r for r in results if not r["passed"]]
    if failed or not_run:
        print(f"FAIL: {len(failed)}/{len(tests)} integration tests: "
              + ", ".join(f"{r['test']} ({r['log']})" for r in failed)
              + (f"; {len(not_run)} not run" if not_run else ""))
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
    i.add_argument("--keep-going", action="store_true", help="run every selected test even after a failure")
    i.add_argument("--separate", action="store_true", help="build, install and launch the app once per test file")
    i.add_argument("tests", nargs="*")
    i.set_defaults(func=integration)
    args = parser.parse_args(argv)
    if args.command == "doctor":
        return args.func(args)
    with device_lock.hold(f"listening-studio android.py {args.command}"):  # shared emulator and RAM
        return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
