#!/usr/bin/env python3
"""Launch a local agent from the repo root, honoring untracked MCP choices."""
import json
import os
import shutil
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in {"codex", "claude"}:
        raise SystemExit("Usage: python3 scripts/agents/run.py {codex|claude} [agent arguments...]")
    client = sys.argv[1]
    binary = shutil.which(client)
    if not binary:
        raise SystemExit(f"{client} CLI is not installed or not on PATH")
    args = [binary]
    # Some CLI management commands load user config only. Pass project MCP
    # tables explicitly so `mcp list/login` and task sessions use the same set.
    if client == "codex":
        config = tomllib.loads((ROOT / ".codex/config.toml").read_text(encoding="utf-8"))
        for name, server in config.get("mcp_servers", {}).items():
            for key, value in server.items():
                args += ["-c", f"mcp_servers.{name}.{key}={json.dumps(value)}"]
    state_path = ROOT / ".agents/mcp-state.local.json"
    if client == "codex" and state_path.exists():
        state = json.loads(state_path.read_text(encoding="utf-8"))
        known = json.loads((ROOT / "config/agents/mcp.json").read_text(encoding="utf-8"))["servers"]
        for name, enabled in state.items():
            if name not in known or not isinstance(enabled, bool):
                raise SystemExit(f"Invalid local MCP choice: {name}")
            args += ["-c", f"mcp_servers.{name}.enabled={str(enabled).lower()}"]
    args += sys.argv[2:]
    os.chdir(ROOT)
    os.execv(binary, args)


if __name__ == "__main__":
    main()
