"""Offline helpers that keep evidence honest and agent context small.

plan_skeleton: classify the real git diff and list exactly the checks policy requires.
run_check:     run one command, keep its full log on disk, record one result entry,
               and return a one-line summary (plus a short tail only on failure).
brief:         compact view of workflow state for the orchestrator.
"""
import json
import os
import platform
import re
import subprocess
import time
from pathlib import Path

from evidence import scopes_for

TAIL_LINES = 30
NOT_RUN = "not run (deferred)"
# Host checks prove nothing about specific AC beyond "the code builds/lints", so they
# map to every AC in scope. Checks that exercise behavior must be mapped by hand.
GENERIC_CHECKS = {"analyze", "format", "agent-tests"}


def git(root, *args):
    result = subprocess.run(["git", *args], cwd=root, capture_output=True, text=True)
    if result.returncode != 0:
        raise ValueError(f"git {' '.join(args)}: {result.stderr.strip()}")
    return result.stdout.strip()


def changed_files(root, base):
    """Every path in base...HEAD, including rename sources, as the live gate sees them."""
    out = git(root, "diff", "--name-status", "-M", f"{base}...HEAD")
    paths = set()
    for line in out.splitlines():
        parts = line.split("\t")
        paths.update(p for p in parts[1:] if p)
    return sorted(paths)


def parse_ac(story, text):
    """`--ac` accepts bare numbers (1,2) or full IDs for this task (S0-4-AC1,S0-4-AC2)."""
    numbers = []
    for token in (t.strip() for t in text.split(",")):
        if not token:
            continue
        match = re.fullmatch(rf"(?:{re.escape(story)}-AC)?([1-9]\d*)", token)
        if not match:
            raise ValueError(f"--ac {token!r}: expected a number >= 1 or {story}-AC<n>")
        numbers.append(int(match[1]))
    return numbers or None


def story_ac_ids(root, story, numbers=None):
    path = Path(root) / "docs/stories" / f"{story}.md"
    if not path.exists():
        # Only sprint tasks without a story file (S0-4) declare AC by checkbox; any
        # other name (US-03, us-03, "US-03 ") is a missing story or a typo: fail closed.
        if not re.fullmatch(r"S\d+-\d+", story):
            raise ValueError(f"{path}: story file missing (only S<sprint>-<n> tasks may plan without one)")
        return [f"{story}-AC{n}" for n in (numbers or [1])]
    text = path.read_text(encoding="utf-8")
    # Stories list AC as checkboxes under "**Acceptance criteria**"; AC n is the n-th item.
    section = re.split(r"^\*\*Acceptance criteria\*\*\s*$", text, maxsplit=1, flags=re.M)
    if len(section) < 2:
        raise ValueError(f"{path}: no Acceptance criteria section")
    body = re.split(r"^(?:## |\*\*)", section[1].lstrip("\n"), maxsplit=1, flags=re.M)[0]
    items = re.findall(r"^- \[[ xX]\]\s+\S", body, re.M)
    found = list(range(1, len(items) + 1))
    chosen = found if not numbers else numbers
    missing = set(chosen) - set(found)
    if missing:
        raise ValueError(f"{story}: AC {sorted(missing)} not in story")
    return [f"{story}-AC{n}" for n in chosen]


def deferral(check_id, spec, flatform, scopes, ac_ids, head, missing_ios_host=False):
    """Return a pre-filled deferred result only where policy permits one, else None."""
    selected = {"android", "ios"} if flatform == "both" else {flatform}
    reason = None
    if spec["platform"] in {"android", "ios"} and spec["platform"] not in selected:
        reason = "platform_not_selected"
    elif spec["platform"] == "ios" and missing_ios_host:
        reason = "missing_ios_host"
    elif spec["gate"] == "release" and set(scopes).issubset(spec.get("defer_scopes", [])):
        reason = "release_validation"
    if reason is None:
        return None
    where = "a physical device" if spec.get("physical") else f"{spec['platform']} native runtime"
    entry = {"id": check_id, "status": "deferred", "tested_head_sha": head, "platform": spec["platform"],
             "command": NOT_RUN, "summary": f"Deferred to release: {check_id} on {where}.",
             "timestamp": time.time(), "os": NOT_RUN, "device": NOT_RUN, "build": NOT_RUN, "artifacts": [],
             "reason": {"platform_not_selected": "Platform not selected for this development run.",
                        "missing_ios_host": "No Mac/Xcode available in this environment.",
                        "release_validation": "Release-gate check; development runs on the emulator."}[reason],
             "method": f"Run the mapped AC on {where} with a development build of the recorded head.",
             "completion_condition": f"{check_id} passed with artifacts for every mapped AC.",
             "deadline": "before_release"}
    if reason in ("platform_not_selected", "missing_ios_host"):
        entry["defer_reason"] = reason
    return entry


def plan_skeleton(root, config, base, story, flatform, ac_numbers=None, missing_ios_host=False):
    policy = config["evidence_policy"]
    head = git(root, "rev-parse", "HEAD")
    paths = changed_files(root, base)
    if not paths:
        raise ValueError("Empty diff: commit the change before planning evidence")
    scopes, unknown = scopes_for(paths, policy)
    if unknown:
        raise ValueError("Unclassified paths (extend evidence_policy.paths in review): " + ", ".join(unknown))
    ac_ids = story_ac_ids(root, story, ac_numbers)
    required = sorted({c for s in scopes for c in policy["scopes"][s]["checks"]})
    checks, deferred, todo = [], [], []
    for cid in required:
        spec = policy["checks"][cid]
        entry = deferral(cid, spec, flatform, scopes, ac_ids, head, missing_ios_host)
        generic = cid in GENERIC_CHECKS or entry is not None
        checks.append({"id": cid, "type": cid, "gate": spec["gate"], "platform": spec["platform"],
                       "ac_ids": list(ac_ids) if generic else []})
        if entry:
            deferred.append(entry)
        if not generic:
            todo.append(cid)
    return {
        "patch": {"evidence_version": 2, "flatform": flatform, "head_sha": head,
                  "plan": {"policy_version": policy["version"], "changed_files": paths,
                           "scopes": sorted(scopes), "ac_ids": ac_ids, "checks": checks}},
        "verification": {"head_sha": head, "checks": deferred},
        "map_ac_by_hand": todo,
        "run": [c["id"] for c in checks if c["id"] not in {d["id"] for d in deferred}],
    }


def replan_verification(previous, seeded, plan_ids):
    """Re-planning the same head keeps recorded results for checks still in the plan.

    Real results (passed/failed/...) win over a freshly seeded deferral so a failure is
    never turned into one; stale deferrals the new plan no longer seeds are dropped,
    except an owner-decision deferral (written by hand, never seeded).
    A different head starts from the seeded deferrals only, as before.
    """
    if not previous or previous.get("head_sha") != seeded["head_sha"]:
        return seeded, 0
    kept = {c["id"]: c for c in previous.get("checks", [])
            if isinstance(c, dict) and c.get("id") in plan_ids and
            (c.get("status") != "deferred" or c.get("defer_reason") == "owner_decision")}
    checks = [c for c in seeded["checks"] if c["id"] not in kept] + list(kept.values())
    return {**seeded, "checks": checks}, len(kept)


def run_check(root, config, out_path, check_id, command, log_dir, device="host", build=None,
              build_kind=None, runtime=False, device_kind=None, artifacts=(), allow_dirty=False):
    root = Path(root)
    spec = config["evidence_policy"]["checks"].get(check_id)
    if not spec:
        raise ValueError(f"Unknown check id: {check_id}")
    if not allow_dirty and git(root, "status", "--porcelain", "--untracked-files=normal"):
        raise ValueError("Working tree has uncommitted changes; evidence must describe a committed head")
    head = git(root, "rev-parse", "HEAD")
    if spec.get("native") and not (build and build_kind and device != "host" and artifacts):
        raise ValueError(f"{check_id} is native: pass --device, --build, --build-kind and at least one --artifact")
    log_dir = Path(log_dir)
    log_dir.mkdir(parents=True, exist_ok=True)
    log = log_dir / f"{check_id}-{head[:8]}-{int(time.time())}.log"
    started = time.time()
    with log.open("w", encoding="utf-8") as handle:
        proc = subprocess.run(command, cwd=root, shell=True, stdout=handle, stderr=subprocess.STDOUT, text=True)
    seconds = round(time.time() - started)
    status = "passed" if proc.returncode == 0 else "failed"
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    out_path = Path(out_path)
    data = json.loads(out_path.read_text(encoding="utf-8")) if out_path.exists() else {}
    note = ""
    if data.get("head_sha") and data["head_sha"] != head:
        # A new head invalidates everything except policy-permitted deferrals, which carry over.
        kept = [dict(c, tested_head_sha=head) for c in data.get("checks", []) if c.get("status") == "deferred"]
        note = f" (head changed: cleared {len(data.get('checks', [])) - len(kept)} stale results)"
        data["checks"] = kept
    data["head_sha"] = head
    entry = {"id": check_id, "status": status, "tested_head_sha": head, "platform": spec["platform"],
             "command": command, "summary": f"exit {proc.returncode} in {seconds}s; {len(lines)} log lines",
             "timestamp": time.time(), "os": f"{platform.system()} {platform.release()}",
             "device": device, "build": build or f"source@{head[:12]}",
             "artifacts": [str(log.relative_to(root)) if log.is_relative_to(root) else str(log), *artifacts]}
    if build_kind:
        entry["build_kind"] = build_kind
    if runtime:
        entry["runtime"] = True
    if device_kind:
        entry["device_kind"] = device_kind
    data["checks"] = [c for c in data.get("checks", []) if c.get("id") != check_id] + [entry]
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    summary = f"{check_id}: {status} (exit {proc.returncode}, {seconds}s) log={entry['artifacts'][0]}{note}"
    if status == "failed":
        summary += "\n--- last lines ---\n" + "\n".join(lines[-TAIL_LINES:])
    return status, summary


def evidence_patch(plan_patch, verification, extra=None):
    """Merge the edited plan, recorded results and optional fields into one checkpoint patch."""
    patch = {**plan_patch, "verification": verification, **(extra or {})}
    if verification.get("head_sha") != plan_patch.get("head_sha"):
        raise ValueError("Plan and verification describe different heads; re-plan on the current head")
    return patch


def brief(result, now=None):
    """Orchestrator view: identity, phase and blockers only; never plans or logs."""
    now = time.time() if now is None else now
    if not isinstance(result, dict):
        return result
    if "state" in result and "ownership" in result:  # status
        state = result["state"]
        return {"ownership": result["ownership"], "active": brief(state.get("active"), now),
                "merged_tasks": len(state.get("tasks", {})),
                "release_ready": result["release_gate"]["ready"],
                "release_blockers": len(result["release_gate"]["reasons"])}
    if "task" in result and "lease" in result:  # active record
        lease = result.get("lease") or {}
        return {"task": result["task"]["id"], "title": result["task"]["title"], "phase": result.get("phase"),
                "mode": result.get("mode"), "flatform": result.get("flatform"), "branch": result.get("branch"),
                "pr_number": result.get("pr_number"), "head_sha": result.get("head_sha"),
                "lease_seconds_left": round(lease["expires_at"] - now) if lease else None,
                "pending": result.get("pending", []), "unresolved_failures": result.get("unresolved_failures", []),
                "next_action": result.get("next_action")}
    return result
