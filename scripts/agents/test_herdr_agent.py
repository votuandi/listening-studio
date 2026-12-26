#!/usr/bin/env python3
"""Checks for the Herdr pane runner, with herdr itself faked."""
import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("herdr_agent", HERE / "herdr_agent.py")
herdr_agent = importlib.util.module_from_spec(spec)
spec.loader.exec_module(herdr_agent)

ENV = {"HERDR_ENV": "1", "HERDR_PANE_ID": "w2:p1"}


class FakeHerdr:
    """Records herdr calls and answers the JSON ones."""

    def __init__(self, statuses=("idle",), width=204, height=44):
        self.calls = []
        self.statuses = list(statuses)
        self.width, self.height = width, height

    def __call__(self, cmd, capture_output, text):
        self.calls.append(cmd[1:])
        args = cmd[1:]
        out = ""
        if args[:2] == ["pane", "layout"]:
            out = {"result": {"layout": {"area": {"width": self.width, "height": self.height}}}}
        elif args[:2] == ["pane", "split"]:
            out = {"result": {"pane": {"pane_id": "w2:p7"}}}
        elif args[:2] == ["agent", "get"]:
            status = self.statuses.pop(0) if len(self.statuses) > 1 else self.statuses[0]
            out = {"result": {"agent": {"agent_status": status, "pane_id": "w2:p7"}}}
        return mock.Mock(returncode=0, stdout=json.dumps(out) if out else "", stderr="")


class HerdrAgentTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.dir = Path(self.temp.name)
        self.result = self.dir / "cache/result.md"

    def run_cli(self, fake, *argv):
        with mock.patch.dict(os.environ, ENV), mock.patch.object(herdr_agent.subprocess, "run", fake), \
                mock.patch("builtins.print") as printed:
            code = herdr_agent.main(list(argv))
        return code, "\n".join(str(c.args[0]) for c in printed.call_args_list)

    def test_spawn_starts_claude_as_named_subagent_and_submits_brief(self):
        brief = self.dir / "brief.txt"
        brief.write_text("mode: implement\ntask: us-24\n", encoding="utf-8")
        self.result.parent.mkdir()
        self.result.write_text("stale", encoding="utf-8")
        fake = FakeHerdr()
        code, out = self.run_cli(fake, "spawn", "--name", "ls-worker-us-24", "--role", "worker",
                                 "--brief-file", str(brief), "--result-file", str(self.result))
        self.assertEqual(code, 0)
        self.assertFalse(self.result.exists(), "a stale result must not be read as the new one")
        split = next(c for c in fake.calls if c[:2] == ["pane", "split"])
        self.assertIn("right", split)
        self.assertIn("--no-focus", split)
        start = next(c for c in fake.calls if c[:2] == ["agent", "start"])
        self.assertEqual(start[start.index("--") + 1:], ["--agent", "story-worker", "--permission-mode", "auto"])
        prompt = next(c for c in fake.calls if c[:2] == ["agent", "prompt"])
        self.assertIn("task: us-24", prompt[3])
        self.assertTrue(prompt[3].endswith(f"result_file: {self.result}"))
        confirm = fake.calls[fake.calls.index(prompt) + 1]
        self.assertEqual(confirm[:2], ["agent", "wait"])
        self.assertIn("working", confirm)
        self.assertEqual(json.loads(out)["pane_id"], "w2:p7")

    def test_codex_prompt_points_at_its_agent_definition(self):
        text = herdr_agent.prompt_text("codex", "reviewer", "round: 1", "r.md")
        self.assertIn(".codex/agents/story-reviewer.toml", text)
        self.assertIn("không sửa tệp", text)

    def test_codex_stays_sandboxed_and_can_write_its_result(self):
        cache = self.dir / "cache"
        cache.mkdir()
        with mock.patch.object(herdr_agent, "CODEX_WRITABLE", [cache, self.dir / "missing"]):
            args = herdr_agent.agent_args("codex", "reviewer")
        self.assertEqual(args[args.index("--sandbox") + 1], "workspace-write")
        self.assertEqual(args[args.index("--ask-for-approval") + 1], "never")
        self.assertEqual([args[i + 1] for i, a in enumerate(args) if a == "--add-dir"], [str(cache)])

    def test_agy_reviewer_gets_its_role_file(self):
        self.assertIn(".agents/agents/story-reviewer.md", herdr_agent.prompt_text("agy", "reviewer", "round: 1", "r.md"))
        self.assertEqual(herdr_agent.agent_args("agy", "reviewer"), ["--mode", "auto"])

    def test_tall_pane_splits_down(self):
        self.assertEqual(herdr_agent.split_direction({"result": {"layout": {"area": {"width": 90, "height": 50}}}}), "down")

    def test_wait_prints_result_once_agent_settles(self):
        self.result.parent.mkdir()
        self.result.write_text("status: ready_for_review\n", encoding="utf-8")
        code, out = self.run_cli(FakeHerdr(["done"]), "wait", "--name", "ls-worker-us-24", "--result-file", str(self.result))
        self.assertEqual((code, out), (0, "status: ready_for_review"))

    def test_wait_reports_blocked_dialog_without_answering_it(self):
        fake = FakeHerdr(["blocked"])
        code, out = self.run_cli(fake, "wait", "--name", "ls-worker-us-24", "--result-file", str(self.result))
        self.assertEqual(code, 2)
        self.assertEqual(json.loads(out)["status"], "blocked_ui")
        self.assertFalse([c for c in fake.calls if c[:2] in (["agent", "send-keys"], ["agent", "prompt"])])

    def test_wait_flags_agent_that_stopped_without_result(self):
        code, out = self.run_cli(FakeHerdr(["idle"]), "wait", "--name", "ls-worker-us-24", "--result-file", str(self.result))
        self.assertEqual((code, json.loads(out)["status"]), (4, "no_result"))

    def test_close_refuses_panes_the_runner_did_not_name(self):
        with mock.patch.dict(os.environ, ENV), self.assertRaises(SystemExit):
            herdr_agent.main(["close", "--name", "reviewer"])

    def test_close_closes_the_agent_pane(self):
        fake = FakeHerdr()
        code, _ = self.run_cli(fake, "close", "--name", "ls-worker-us-24")
        self.assertEqual(code, 0)
        self.assertIn(["pane", "close", "w2:p7"], fake.calls)

    def test_outside_herdr_refuses(self):
        with mock.patch.dict(os.environ, {"HERDR_ENV": ""}), self.assertRaises(SystemExit):
            herdr_agent.main(["wait", "--name", "bd-x", "--result-file", "r.md"])


if __name__ == "__main__":
    unittest.main()
