#!/usr/bin/env python3
"""Offline validation of skill discovery, provenance, rules, subagents and generated MCP configs
for Codex, Claude Code and Antigravity."""
import hashlib
import importlib.util
import json
import re
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def frontmatter_text(text):
    match = re.match(r"\A---\n(.*?)\n---(?:\n|$)", text, re.S)
    return match.group(1) if match else ""


def verify(root=ROOT):
    errors = []
    def check(ok, message):
        if not ok:
            errors.append(message)
    canonical = root / ".agents/skills"
    adapters = root / ".claude/skills"
    names = set()
    for skill in sorted(canonical.glob("*/SKILL.md")):
        content = skill.read_text(encoding="utf-8")
        name = re.search(r"^name:\s*([a-z0-9-]+)\s*$", content, re.M)
        check(content.startswith("---\n") and "\n---\n" in content[4:], f"Missing frontmatter: {skill}")
        check(bool(name) and name.group(1) == skill.parent.name, f"Invalid skill name: {skill}")
        check(bool(re.search(r"^description:\s*\S", content, re.M)), f"Missing description: {skill}")
        description = re.search(r"^description:\s*(.*(?:\n[ \t]+.*)*)", content, re.M)
        check(not description or len(description.group(1)) <= 1024, f"Description over Codex limit (1024): {skill}")
        check(len(content.splitlines()) < 500, f"Oversized skill entry point: {skill}")
        names.add(skill.parent.name)
        adapter = adapters / skill.parent.name / "SKILL.md"
        check(adapter.is_file(), f"Missing Claude adapter: {skill.parent.name}")
        if adapter.is_file():
            check(f"../../../.agents/skills/{skill.parent.name}/SKILL.md" in adapter.read_text(encoding="utf-8"), f"Wrong adapter target: {adapter}")
            check("docs/agents/rules.md" in adapter.read_text(encoding="utf-8"), f"Missing rule precedence: {adapter}")
        # Check relative Markdown links, outside fenced examples only.
        prose = re.sub(r"```.*?```", "", content, flags=re.S)
        for target in re.findall(r"\]\(([^)]+)\)", prose):
            if "://" in target or target.startswith(("#", "mailto:")):
                continue
            target = target.split("#", 1)[0]
            check((skill.parent / target).exists(), f"Broken skill reference: {skill.parent.name}: {target}")
    check(names == {p.parent.name for p in adapters.glob("*/SKILL.md")}, "Claude/Codex skill inventory differs")
    for name in ("setup-repo", "run-story-next", "run-story-auto", "regression-ios"):
        for path in (canonical / name / "SKILL.md", adapters / name / "SKILL.md"):
            check(path.is_file() and "disable-model-invocation: true" in path.read_text(encoding="utf-8"), f"Runner must be explicitly invoked: {path}")
        path = canonical / name / "agents/openai.yaml"
        check(path.is_file() and "allow_implicit_invocation: false" in path.read_text(encoding="utf-8"), f"Missing Codex explicit invocation policy: {name}")
    workflow = json.loads((root / "config/agents/workflow.json").read_text(encoding="utf-8"))
    check(workflow["repository"] == "votuandi/listening-studio" and workflow["base_branch"] == "main", "Unexpected workflow target")
    check(workflow["state_branch"] != workflow["base_branch"], "Workflow control state must not write main")
    check(workflow["lease_seconds"] >= 600 and workflow["snapshot_max_age_seconds"] <= 300, "Unsafe workflow timing")
    check(bool(workflow["required_ci_checks"]) and workflow["successful_ci_conclusions"] == ["success"], "Unsafe CI gate defaults")
    policy = workflow.get("evidence_policy", {})
    check(policy.get("version") == 2, "Missing version-2 evidence policy")
    profiles, evidence_checks = policy.get("scopes", {}), policy.get("checks", {})
    check(bool(profiles) and bool(evidence_checks) and bool(policy.get("paths")), "Missing scope policy")
    for scope, profile in profiles.items():
        check(bool(profile.get("checks")) and set(profile["checks"]).issubset(evidence_checks), f"Invalid policy profile: {scope}")
    for name, spec in evidence_checks.items():
        check(spec.get("gate") in ("development", "release"), f"Invalid evidence gate: {name}")
        check(spec.get("platform") in ("host", "android", "ios"), f"Invalid evidence platform: {name}")
        check(set(spec.get("defer_scopes", [])).issubset(profiles) and set(spec.get("na_scopes", [])).issubset(profiles), f"Invalid evidence exception scope: {name}")
        check(not spec.get("defer_scopes") or spec.get("gate") == "release", f"Development checks cannot be deferred: {name}")
    for rule in policy.get("paths", []):
        check(rule.get("scope") in profiles and bool(rule.get("patterns")), "Invalid diff classification rule")
    check(workflow.get("app_ci_checks") == ["app-checks"], "Missing real app CI job policy")
    lock = json.loads((root / ".agents/skills.lock.json").read_text(encoding="utf-8"))
    recorded = set()
    for source in lock["sources"]:
        check(bool(re.fullmatch(r"[0-9a-f]{40}", source["revision"])), f"Unpinned source: {source['id']}")
        check(source["repository"].startswith("https://github.com/"), "Unexpected skill source host")
        for relative, expected in source["files"].items():
            path = root / relative
            check(path.is_file(), f"Missing vendored file: {relative}")
            if path.is_file():
                check(hashlib.sha256(path.read_bytes()).hexdigest() == expected, f"Skill integrity mismatch: {relative}")
            recorded.add(relative)
        for name in source["skill_paths"]:
            check(name in names, f"Missing vendored skill: {name}")
            for path in (canonical / name).rglob("*"):
                if path.is_file():
                    check(str(path.relative_to(root)) in source["files"], f"Unrecorded vendored file: {path}")
    registry = json.loads((root / "config/agents/mcp.json").read_text(encoding="utf-8"))["servers"]
    codex = tomllib.loads((root / ".codex/config.toml").read_text(encoding="utf-8"))["mcp_servers"]
    claude = json.loads((root / ".mcp.json").read_text(encoding="utf-8"))["mcpServers"]
    disabled = json.loads((root / ".claude/settings.json").read_text(encoding="utf-8"))["disabledMcpjsonServers"]
    for name, server in registry.items():
        check(claude.get(name) == server["claude"], f"Claude config drift: {name}")
        check(codex.get(name) == {"enabled": server["default_enabled"], **server["codex"]}, f"Codex config drift: {name}")
        check((name in disabled) != server["default_enabled"], f"Claude enabled-state drift: {name}")
        for spec in (server["codex"], server["claude"]):
            check(not spec.get("args") or spec["args"] in (["mcp"], ["mcp-server"]), f"Unexpected MCP execution arguments: {name}")
            check(not spec.get("url") or spec["url"].startswith("https://"), f"MCP URL must use TLS: {name}")
        gravity = server.get("antigravity")
        if gravity:
            check(not gravity.get("args") or gravity["args"] in (["mcp"], ["mcp-server"]), f"Unexpected Antigravity MCP arguments: {name}")
            check(not gravity.get("serverUrl") or gravity["serverUrl"].startswith("https://"), f"MCP URL must use TLS: {name}")
            check("headers" not in gravity and "env" not in gravity, f"Antigravity MCP must not carry credentials: {name}")
    # Subagents and Antigravity MCP: one source, identical instructions for every client.
    spec = importlib.util.spec_from_file_location("ls_setup", root / "scripts/agents/setup.py")
    setup = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(setup)
    gravity_path = root / ".agents/mcp_config.json"
    registry_doc = json.loads((root / "config/agents/mcp.json").read_text(encoding="utf-8"))
    check(gravity_path.is_file() and gravity_path.read_text(encoding="utf-8") == setup.render_antigravity_mcp(registry_doc),
          "Antigravity MCP config drift, run setup.py")
    expected = setup.render_subagents(root)
    check(bool(expected), "Missing reviewer subagent source")
    for relative, text in expected.items():
        path = root / relative
        check(path.is_file() and path.read_text(encoding="utf-8") == text, f"Subagent drift, run setup.py: {relative}")
        if relative.endswith(".toml") and path.is_file():
            agent = tomllib.loads(path.read_text(encoding="utf-8"))
            check({"name", "description", "developer_instructions"} <= set(agent), f"Incomplete Codex agent: {relative}")
            if agent.get("name", "").endswith("-reviewer"):
                check(agent.get("sandbox_mode") == "read-only", f"Reviewer must be read-only in Codex: {relative}")
        if relative.startswith(".agents/agents/") and path.is_file():
            head = frontmatter_text(path.read_text(encoding="utf-8"))
            check(bool(re.search(r"^subagent: true$", head, re.M)), f"Antigravity agent must be a subagent: {relative}")
            if relative.endswith("-reviewer.md"):
                check(not re.search(r"^  - (edit_file|write_file)$", head, re.M), f"Reviewer must not edit in Antigravity: {relative}")
                check("commandExecutionPolicy: sandbox" in head, f"Reviewer commands must be sandboxed in Antigravity: {relative}")
    for folder, suffix in setup.SUBAGENT_FOLDERS:
        for path in (root / folder).glob(f"*{suffix}"):
            check(str(path.relative_to(root)) in expected, f"Unmanaged subagent, add a source: {path.relative_to(root)}")
    # Antigravity workspace rules: frontmatter with a valid trigger, or the client drops them silently.
    for rule in sorted((root / ".agents/rules").glob("*.md")):
        head = frontmatter_text(rule.read_text(encoding="utf-8"))
        trigger = re.search(r"^trigger:\s*(\S+)\s*$", head, re.M)
        check(bool(trigger) and trigger.group(1) in {"always_on", "model_decision", "glob", "manual"}, f"Invalid rule trigger: {rule.name}")
        if trigger and trigger.group(1) == "glob":
            check(bool(re.search(r"^globs?:\s*\S", head, re.M)), f"Glob rule without globs: {rule.name}")
        if trigger and trigger.group(1) == "model_decision":
            check(bool(re.search(r"^description:\s*\S", head, re.M)), f"model_decision rule without description: {rule.name}")
    check(any((root / ".agents/rules").glob("*.md")), "Missing Antigravity workspace rules")
    check(not set(codex) - set(registry), "Unregistered Codex server")
    check(not set(claude) - set(registry), "Unregistered Claude server")
    for doc in [root / "AGENTS.md", root / "docs/agents/README.md", root / "docs/agents/rules.md", root / "docs/agents/verification.md",
                *(root / "docs/agents/playbooks").glob("*.md"), *(root / ".agents/rules").glob("*.md")]:
        for target in re.findall(r"\]\(([^)]+)\)", doc.read_text(encoding="utf-8")):
            if "://" not in target and not target.startswith("#"):
                check((doc.parent / target.split("#", 1)[0]).exists(), f"Broken doc link: {doc}: {target}")
    if errors:
        raise ValueError("\n".join(errors))
    return len(names), len(recorded)


if __name__ == "__main__":
    try:
        skills, files = verify()
        print(f"PASS: {skills} skills discoverable by Codex, Claude Code and Antigravity; {files} pinned source/license files; rules, subagents and MCP configs consistent")
    except (ValueError, KeyError, OSError) as error:
        print(error, file=sys.stderr)
        raise SystemExit(1)
