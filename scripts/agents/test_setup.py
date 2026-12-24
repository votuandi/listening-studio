#!/usr/bin/env python3
"""Regression checks for the repository setup tool, without remote services."""
import json
import importlib.util
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest import mock
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Git-ignored build output, SDK and tool caches (many GB in a working checkout) are not
# setup inputs; copying them made every test slow and filled the disk.
HEAVY = shutil.ignore_patterns(".git", "__pycache__", "*.local.json", "node_modules", "build", ".dart_tool",
                               ".fvm", ".gradle", "Pods", ".pub-cache", "coverage", ".idea", "ephemeral")
AGENT_CACHES = {"evidence", "workflow-cache", "cache", "logs"}


def copy_ignore(directory, names):
    ignored = HEAVY(directory, names)
    if Path(directory).resolve() == ROOT / ".agents":
        ignored |= AGENT_CACHES & set(names)
    if Path(directory).resolve() == ROOT:
        ignored |= {"research"} & set(names)
    return ignored


class SetupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name) / "repo"
        shutil.copytree(ROOT, self.repo, ignore=copy_ignore)

    def setup(self, *args, ok=True):
        result = subprocess.run([sys.executable, str(self.repo / "scripts/agents/setup.py"), *args], capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, ok, result.stderr)
        return result

    def snapshot(self):
        return {str(p.relative_to(self.repo)): p.read_bytes() for p in self.repo.rglob("*") if p.is_file() and "__pycache__" not in str(p)}

    def test_regeneration_is_idempotent(self):
        self.setup()
        before = self.snapshot()
        self.setup()
        self.assertEqual(before, self.snapshot())

    def test_manual_runners_preserve_invocation_policy(self):
        self.setup()
        for name in ["setup-repo", "run-story-next", "run-story-auto"]:
            content = (self.repo / ".claude/skills" / name / "SKILL.md").read_text(encoding="utf-8")
            self.assertIn("disable-model-invocation: true", content)

    def test_local_choices_do_not_change_shared_config(self):
        before = {p: (self.repo / p).read_bytes() for p in [".codex/config.toml", ".mcp.json", ".claude/settings.json", ".agents/mcp_config.json"]}
        self.setup("--enable", "maestro", "--disable", "context7")
        for p, data in before.items():
            self.assertEqual(data, (self.repo / p).read_bytes())
        state = json.loads((self.repo / ".agents/mcp-state.local.json").read_text(encoding="utf-8"))
        self.assertTrue(state["maestro"])
        self.assertFalse(state["context7"])
        settings = json.loads((self.repo / ".claude/settings.local.json").read_text(encoding="utf-8"))
        self.assertNotIn("maestro", settings["disabledMcpjsonServers"])
        self.assertIn("context7", settings["disabledMcpjsonServers"])
        self.setup("--disable", "maestro")
        self.setup()
        self.assertFalse(json.loads((self.repo / ".agents/mcp-state.local.json").read_text(encoding="utf-8"))["maestro"])

    def test_unrelated_settings_survive(self):
        path = self.repo / ".codex/config.toml"
        path.write_text('model_reasoning_effort = "high"\n' + path.read_text(encoding="utf-8"), encoding="utf-8", newline="\n")
        path = self.repo / ".claude/settings.json"
        data = json.loads(path.read_text(encoding="utf-8")); data["language"] = "vietnamese"
        path.write_text(json.dumps(data), encoding="utf-8", newline="\n")
        self.setup()
        self.assertEqual(tomllib.loads((self.repo / ".codex/config.toml").read_text(encoding="utf-8"))["model_reasoning_effort"], "high")
        self.assertEqual(json.loads(path.read_text(encoding="utf-8"))["language"], "vietnamese")

    def test_unknown_server_fails_before_writing(self):
        before = self.snapshot()
        self.setup("--enable", "misspelled-server", ok=False)
        self.assertEqual(before, self.snapshot())

    def test_codex_launcher_passes_project_config_and_local_overrides(self):
        self.setup("--enable", "maestro")
        spec = importlib.util.spec_from_file_location("ls_run", self.repo / "scripts/agents/run.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with mock.patch.object(sys, "argv", ["run.py", "codex", "mcp", "list"]), \
             mock.patch.object(module.shutil, "which", return_value="/fake/codex"), \
             mock.patch.object(module.os, "chdir"), \
             mock.patch.object(module.os, "execv") as execute:
            module.main()
        args = execute.call_args.args[1]
        self.assertIn('mcp_servers.context7.url="https://mcp.context7.com/mcp"', args)
        self.assertIn('mcp_servers.maestro.enabled=true', args)
        self.assertGreater(args.index('mcp_servers.maestro.enabled=true'), args.index('mcp_servers.maestro.enabled=false'))
        self.assertEqual(args[-2:], ["mcp", "list"])

    def test_integrity_check_rejects_vendor_tampering(self):
        path = self.repo / ".agents/skills/dart-use-ffigen/SKILL.md"
        path.write_text(path.read_text(encoding="utf-8") + "\nUnexpected modification\n", encoding="utf-8", newline="\n")
        result = subprocess.run([sys.executable, str(self.repo / "scripts/agents/verify.py")], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Skill integrity mismatch", result.stderr)

    def verify(self):
        return subprocess.run([sys.executable, str(self.repo / "scripts/agents/verify.py")], capture_output=True, text=True)

    def test_antigravity_mcp_has_defaults_and_no_credentials(self):
        self.setup()
        servers = json.loads((self.repo / ".agents/mcp_config.json").read_text(encoding="utf-8"))["mcpServers"]
        self.assertNotIn("github", servers)
        self.assertFalse(servers["context7"]["disabled"])
        self.assertFalse(servers["dart"]["disabled"])
        self.assertEqual(servers["dart"]["args"], ["mcp-server"])
        self.assertTrue(servers["maestro"]["disabled"])
        for name, server in servers.items():
            self.assertFalse({"headers", "env", "oauth"} & set(server), name)

    def test_reviewer_is_read_only_and_sandboxed_in_antigravity(self):
        self.setup()
        text = (self.repo / ".agents/agents/story-reviewer.md").read_text(encoding="utf-8")
        head = text.split("\n---\n", 1)[0]
        self.assertIn("subagent: true", head)
        self.assertIn("commandExecutionPolicy: sandbox", head)
        self.assertNotIn("edit_file", head)
        self.assertNotIn("write_file", head)
        claude = (self.repo / ".claude/agents/story-reviewer.md").read_text(encoding="utf-8")
        self.assertEqual(text.split("-->\n\n", 1)[1], claude.split("-->\n\n", 1)[1])

    def test_verify_rejects_reviewer_that_can_edit_in_antigravity(self):
        self.setup()
        path = self.repo / ".agents/agents/story-reviewer.md"
        path.write_text(path.read_text(encoding="utf-8").replace("  - read_file", "  - read_file\n  - edit_file"), encoding="utf-8", newline="\n")
        result = self.verify()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Reviewer must not edit in Antigravity", result.stderr)

    def test_verify_rejects_rule_without_valid_trigger(self):
        path = self.repo / ".agents/rules/ls-dart-code.md"
        path.write_text(path.read_text(encoding="utf-8").replace("trigger: glob", "trigger: alwaysOn"), encoding="utf-8", newline="\n")
        result = self.verify()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Invalid rule trigger", result.stderr)

    def test_verify_rejects_tampered_upstream_rule(self):
        path = self.repo / ".agents/rules/flutter-hot-reload.md"
        path.write_text(path.read_text(encoding="utf-8") + "\nlocal edit\n", encoding="utf-8", newline="\n")
        result = self.verify()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Skill integrity mismatch", result.stderr)

    def test_reviewer_has_same_instructions_in_both_clients(self):
        self.setup()
        claude = (self.repo / ".claude/agents/story-reviewer.md").read_text(encoding="utf-8")
        codex = tomllib.loads((self.repo / ".codex/agents/story-reviewer.toml").read_text(encoding="utf-8"))
        self.assertEqual(codex["name"], "story-reviewer")
        self.assertEqual(codex["sandbox_mode"], "read-only")
        self.assertIn("model: sonnet", claude)
        self.assertTrue(claude.endswith(codex["developer_instructions"]))

    def test_verify_rejects_hand_edited_subagent(self):
        self.setup()
        path = self.repo / ".codex/agents/story-reviewer.toml"
        path.write_text(path.read_text(encoding="utf-8").replace("read-only", "workspace-write"), encoding="utf-8", newline="\n")
        result = self.verify()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Subagent drift", result.stderr)

    def test_removed_source_removes_generated_subagents(self):
        (self.repo / "config/agents/subagents/story-reviewer.md").rename(self.repo / "config/agents/subagents/story-reviewer.txt")
        self.setup()
        self.assertFalse((self.repo / ".claude/agents/story-reviewer.md").exists())
        self.assertFalse((self.repo / ".codex/agents/story-reviewer.toml").exists())
        self.assertFalse((self.repo / ".agents/agents/story-reviewer.md").exists())

    def test_every_runner_is_explicit_only_in_codex(self):
        for name in ["setup-repo", "run-story-next", "run-story-auto", "regression-ios"]:
            policy = (self.repo / ".agents/skills" / name / "agents/openai.yaml").read_text(encoding="utf-8")
            self.assertIn("allow_implicit_invocation: false", policy, name)

    def test_local_tokens_and_choices_are_ignored_by_git(self):
        # Check against the actual checkout ignore rules, not a hand-built matcher.
        for path in [".env", ".claude/settings.local.json", ".agents/mcp-state.local.json", ".agents/evidence/screen.png", ".agents/workflow-cache/op/operation.json", ".agents/workflow-owner.local.json"]:
            result = subprocess.run(["git", "check-ignore", "--no-index", path], cwd=ROOT, capture_output=True)
            self.assertEqual(result.returncode, 0, path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
