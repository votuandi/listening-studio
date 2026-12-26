#!/usr/bin/env python3
"""Run a runner subagent (story-worker or story-reviewer) in its own Herdr pane.

The orchestrator uses this only when it runs inside Herdr (HERDR_ENV=1), so the
owner can watch each worker in Herdr's agent list. The agent writes its final
report to a result file; the orchestrator reads only that file, never the pane.
"""
import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROLES = {"worker": "story-worker", "reviewer": "story-reviewer"}
NAME_PREFIX = "ls-"
SETTLED = {"idle", "done"}
# Codex keeps .agents read-only inside its sandbox, and flutter test writes to its own caches.
CODEX_WRITABLE = [ROOT / ".agents/workflow-cache", Path.home() / ".pub-cache", Path.home() / "fvm/versions",
                  Path.home() / ".dart-tool", Path.home() / ".config/flutter"]
DEFINITIONS = {"codex": ".codex/agents/{}.toml (developer_instructions)", "agy": ".agents/agents/{}.md"}


def herdr(*args, check=True):
    result = subprocess.run(["herdr", *args], capture_output=True, text=True)
    if check and result.returncode != 0:
        raise SystemExit(f"herdr {' '.join(args[:2])} failed: {result.stderr.strip() or result.stdout.strip()}")
    return result


def herdr_json(*args):
    return json.loads(herdr(*args).stdout)


def agent_args(kind, role):
    """Native CLI arguments so the pane runs as the named subagent without approval prompts."""
    if kind == "claude":
        return ["--agent", ROLES[role], "--permission-mode", "auto"]
    if kind == "codex":
        # Never asks: a command outside the sandbox fails and the agent reports it.
        folders = [arg for path in CODEX_WRITABLE if path.is_dir() for arg in ("--add-dir", str(path))]
        return ["--sandbox", "workspace-write", "--ask-for-approval", "never",
                "-c", "sandbox_workspace_write.network_access=true", *folders]
    return ["--mode", "auto"]


def prompt_text(kind, role, brief, result_file):
    lines = []
    if kind in DEFINITIONS:
        lines.append(f"Làm theo vai trong {DEFINITIONS[kind].format(ROLES[role])}.")
        if role == "reviewer":
            lines.append("Chỉ review: không sửa tệp trong repo, không commit, push hay đổi nhánh; chỉ ghi result_file.")
    lines += [brief.rstrip(), f"result_file: {result_file}"]
    return "\n".join(lines)


def split_direction(layout):
    """Split a wide pane to the right, a narrow or tall one down."""
    area = layout["result"]["layout"]["area"]
    return "right" if area["width"] >= 2 * area["height"] + 40 else "down"


def check_name(name):
    if not name.startswith(NAME_PREFIX):
        raise SystemExit(f"agent name must start with {NAME_PREFIX!r} so only runner panes are closed")


def require_herdr():
    if os.environ.get("HERDR_ENV") != "1" or not os.environ.get("HERDR_PANE_ID"):
        raise SystemExit("not inside a Herdr pane; use in-process subagents instead")


def clear(result_file):
    Path(result_file).parent.mkdir(parents=True, exist_ok=True)
    Path(result_file).unlink(missing_ok=True)


def submit(name, text):
    """Submit text and confirm the agent started a turn, so a later wait cannot see a stale idle."""
    herdr("agent", "prompt", name, text)
    herdr("agent", "wait", name, "--until", "working", "--until", "blocked", "--timeout", "60000")


def spawn(args):
    require_herdr()
    check_name(args.name)
    brief = Path(args.brief_file).read_text(encoding="utf-8")
    clear(args.result_file)
    caller = os.environ["HERDR_PANE_ID"]
    direction = args.direction or split_direction(herdr_json("pane", "layout", "--pane", caller))
    split = herdr_json("pane", "split", "--current", "--direction", direction, "--cwd", str(ROOT), "--no-focus")
    pane = split["result"]["pane"]["pane_id"]
    herdr("agent", "start", args.name, "--kind", args.kind, "--pane", pane, "--timeout", "120000",
          "--", *agent_args(args.kind, args.role))
    submit(args.name, prompt_text(args.kind, args.role, brief, args.result_file))
    print(json.dumps({"name": args.name, "pane_id": pane, "result_file": args.result_file}))


def send(args):
    require_herdr()
    check_name(args.name)
    text = Path(args.text_file).read_text(encoding="utf-8")
    clear(args.result_file)
    submit(args.name, f"{text.rstrip()}\nresult_file: {args.result_file}")
    print(json.dumps({"name": args.name, "result_file": args.result_file}))


def wait(args):
    """Block until the agent settles; print its result file, or why there is none."""
    require_herdr()
    deadline = time.monotonic() + args.timeout_minutes * 60
    result_file = Path(args.result_file)
    while True:
        remaining = int((deadline - time.monotonic()) * 1000)
        if remaining <= 0:
            print(json.dumps({"status": "timeout", "name": args.name}))
            return 3
        herdr("agent", "wait", args.name, "--timeout", str(min(remaining, 300000)), check=False)
        status = herdr_json("agent", "get", args.name)["result"]["agent"]["agent_status"]
        if result_file.exists() and status in SETTLED:
            print(result_file.read_text(encoding="utf-8").rstrip())
            return 0
        if status == "blocked":
            # An approval or question dialog: never answered here; the orchestrator reads it and decides.
            print(json.dumps({"status": "blocked_ui", "name": args.name,
                              "next_action": f"orchestrator answers the dialog in the pane of {args.name} with its own recommendation"}))
            return 2
        if status in SETTLED:
            print(json.dumps({"status": "no_result", "name": args.name,
                              "next_action": "agent stopped without writing result_file; ask it to write it"}))
            return 4


def close(args):
    require_herdr()
    check_name(args.name)
    found = herdr("agent", "get", args.name, check=False)
    if found.returncode != 0:
        print(json.dumps({"closed": False, "reason": "agent not found"}))
        return 0
    pane = json.loads(found.stdout)["result"]["agent"]["pane_id"]
    herdr("pane", "close", pane)
    print(json.dumps({"closed": True, "pane_id": pane}))
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("spawn", help="split a pane, start the agent, submit the brief")
    p.add_argument("--name", required=True)
    p.add_argument("--role", choices=sorted(ROLES), required=True)
    p.add_argument("--kind", choices=["claude", "codex", "agy"], default="claude",
                   help="reviewers: codex first, then agy, then claude")
    p.add_argument("--brief-file", required=True)
    p.add_argument("--result-file", required=True)
    p.add_argument("--direction", choices=["right", "down"])
    p.set_defaults(func=spawn)
    p = sub.add_parser("send", help="submit a follow-up (fix findings) to a live agent")
    p.add_argument("--name", required=True)
    p.add_argument("--text-file", required=True)
    p.add_argument("--result-file", required=True)
    p.set_defaults(func=send)
    p = sub.add_parser("wait", help="wait for the agent's result file")
    p.add_argument("--name", required=True)
    p.add_argument("--result-file", required=True)
    p.add_argument("--timeout-minutes", type=int, default=90)
    p.set_defaults(func=wait)
    p = sub.add_parser("close", help="close the runner pane hosting the agent")
    p.add_argument("--name", required=True)
    p.set_defaults(func=close)
    args = parser.parse_args(argv)
    return args.func(args) or 0


if __name__ == "__main__":
    sys.exit(main())
