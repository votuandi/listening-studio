#!/usr/bin/env python3
"""Offline evidence helpers: plan skeleton, run-check and compact output."""
import json
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

import evidence_tools
from evidence import evidence_gate, scopes_for

ROOT = Path(__file__).resolve().parents[2]
CONFIG = json.loads((ROOT / "config/agents/workflow.json").read_text(encoding="utf-8"))
STORY = "# US-77 Test\n\n**Acceptance criteria**\n\n- [ ] Một.\n- [ ] Hai.\n- [x] Ba.\n"


def sh(cwd, *args):
    subprocess.run(args, cwd=cwd, check=True, capture_output=True)


class EvidenceToolsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name)
        sh(self.repo, "git", "init", "-q", "-b", "main")
        sh(self.repo, "git", "config", "user.email", "t@example.com")
        sh(self.repo, "git", "config", "user.name", "t")
        (self.repo / "docs/stories").mkdir(parents=True)
        (self.repo / "docs/stories/US-77.md").write_text(STORY, encoding="utf-8")
        (self.repo / ".gitignore").write_text(".agents/\n", encoding="utf-8")
        sh(self.repo, "git", "add", "-A")
        sh(self.repo, "git", "commit", "-qm", "base")
        self.base = evidence_tools.git(self.repo, "rev-parse", "HEAD")

    def commit(self, path, text="x\n"):
        target = self.repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")
        sh(self.repo, "git", "add", "-A")
        sh(self.repo, "git", "commit", "-qm", path)

    def plan(self, **kw):
        return evidence_tools.plan_skeleton(self.repo, CONFIG, self.base, "US-77", kw.pop("flatform", "android"), **kw)

    def test_logic_plan_lists_policy_checks_and_defers_only_device_checks(self):
        self.commit("lib/domain/demo.dart")
        result = self.plan()
        plan = result["patch"]["plan"]
        self.assertEqual(plan["scopes"], ["logic"])
        self.assertEqual(plan["ac_ids"], ["US-77-AC1", "US-77-AC2", "US-77-AC3"])
        self.assertEqual({c["id"] for c in plan["checks"]}, set(CONFIG["evidence_policy"]["scopes"]["logic"]["checks"]))
        self.assertEqual({c["id"] for c in result["verification"]["checks"]}, {"android-device", "ios-device"})
        self.assertEqual(set(result["map_ac_by_hand"]), {"unit", "invariants"})
        self.assertNotIn("android-device", result["run"])

    def test_completed_plan_passes_the_real_gate(self):
        self.commit("lib/domain/demo.dart")
        result = self.plan()
        for check in result["patch"]["plan"]["checks"]:
            check["ac_ids"] = check["ac_ids"] or ["US-77-AC1"]
        folder = self.repo / ".agents/cache"
        out = folder / "verification.json"
        out.parent.mkdir(parents=True)
        out.write_text(json.dumps(result["verification"]), encoding="utf-8")
        for cid in result["run"]:
            status, _ = evidence_tools.run_check(self.repo, CONFIG, out, cid, "true", folder / "logs")
            self.assertEqual(status, "passed")
        patch = evidence_tools.evidence_patch(result["patch"], json.loads(out.read_text(encoding="utf-8")))
        gate = evidence_gate({**patch, "pending": []}, CONFIG, time.time(), paths=["lib/domain/demo.dart"])
        self.assertTrue(gate["ready"], gate["reasons"])

    def test_unselected_ios_native_check_is_deferred_with_platform_reason(self):
        self.commit("pubspec.yaml")
        result = self.plan()
        deferred = {c["id"]: c for c in result["verification"]["checks"]}
        self.assertEqual(deferred["ios-build"]["defer_reason"], "platform_not_selected")
        self.assertIn("android-build", result["run"])

    def test_missing_mac_defers_ios_even_when_selected(self):
        self.commit("pubspec.yaml")
        result = self.plan(flatform="both", missing_ios_host=True)
        self.assertEqual({c["id"]: c.get("defer_reason") for c in result["verification"]["checks"]}["ios-build"], "missing_ios_host")

    def test_unclassified_path_fails_closed(self):
        self.commit("weird/place.txt")
        with self.assertRaisesRegex(ValueError, "Unclassified"):
            self.plan()

    def test_unknown_ac_number_is_rejected(self):
        self.commit("lib/domain/demo.dart")
        with self.assertRaisesRegex(ValueError, "not in story"):
            self.plan(ac_numbers=[1, 9])

    def test_failed_check_keeps_only_a_short_tail_and_full_log(self):
        self.commit("lib/domain/demo.dart")
        out = self.repo / ".agents/cache/verification.json"
        cmd = f"{sys.executable} -c \"[print(i) for i in range(500)]; raise SystemExit(3)\""
        status, summary = evidence_tools.run_check(self.repo, CONFIG, out, "unit", cmd, self.repo / ".agents/logs")
        self.assertEqual(status, "failed")
        self.assertLess(len(summary.splitlines()), evidence_tools.TAIL_LINES + 5)
        self.assertIn("499", summary)
        entry = json.loads(out.read_text(encoding="utf-8"))["checks"][0]
        log = self.repo / entry["artifacts"][0]
        self.assertEqual(len(log.read_text(encoding="utf-8").splitlines()), 500)

    def test_dirty_tree_is_refused(self):
        self.commit("lib/domain/demo.dart")
        (self.repo / "lib/domain/demo.dart").write_text("changed\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "uncommitted"):
            evidence_tools.run_check(self.repo, CONFIG, self.repo / ".agents/v.json", "unit", "true", self.repo / ".agents/logs")

    def test_new_head_clears_stale_results_but_keeps_deferrals(self):
        self.commit("lib/domain/demo.dart")
        out = self.repo / ".agents/cache/verification.json"
        out.parent.mkdir(parents=True)
        out.write_text(json.dumps(self.plan()["verification"]), encoding="utf-8")
        evidence_tools.run_check(self.repo, CONFIG, out, "unit", "true", self.repo / ".agents/logs")
        self.commit("lib/domain/demo.dart", "y\n")
        _, summary = evidence_tools.run_check(self.repo, CONFIG, out, "analyze", "true", self.repo / ".agents/logs")
        data = json.loads(out.read_text(encoding="utf-8"))
        self.assertIn("cleared 1 stale", summary)
        self.assertEqual({c["id"] for c in data["checks"]}, {"android-device", "ios-device", "analyze"})
        self.assertTrue(all(c["tested_head_sha"] == data["head_sha"] for c in data["checks"]))

    def test_native_check_requires_build_metadata(self):
        self.commit("lib/features/demo/demo_screen.dart")
        with self.assertRaisesRegex(ValueError, "native"):
            evidence_tools.run_check(self.repo, CONFIG, self.repo / ".agents/v.json", "android-integration", "true", self.repo / ".agents/logs")

    def test_flutter_paths_are_classified(self):
        policy = CONFIG["evidence_policy"]
        for path, scopes in [("lib/domain/project.dart", {"logic"}),
                             ("packages/text_prep/lib/src/split.dart", {"logic", "audio"}),
                             ("test/fixtures/text_prep/vectors.json", {"audio", "logic"}),
                             ("lib/core/render/pipeline.dart", {"logic", "audio"}),
                             ("lib/core/audio/encoder.dart", {"logic", "audio", "device_sensitive"}),
                             ("lib/features/library/library_screen.dart", {"shared_ui"}),
                             ("lib/l10n/app_vi.arb", {"shared_ui"}), ("integration_test/smoke_test.dart", {"shared_ui"}),
                             ("lib/core/tts/tts_engine.dart", {"logic", "device_sensitive"}),
                             ("pubspec.yaml", {"android_native", "ios_native"}),
                             ("ios/Runner/Info.plist", {"ios_native"}), ("android/app/build.gradle.kts", {"android_native"})]:
            found, unknown = scopes_for([path], policy)
            self.assertEqual((found, unknown), (scopes, []), path)

    def test_task_without_story_file_plans_from_explicit_or_single_ac(self):
        self.commit("test/helpers/vectors.dart")
        plan = evidence_tools.plan_skeleton(self.repo, CONFIG, self.base, "S0-4", "android",
                                            evidence_tools.parse_ac("S0-4", "S0-4-AC1,S0-4-AC2,3"))["patch"]["plan"]
        self.assertEqual(plan["ac_ids"], ["S0-4-AC1", "S0-4-AC2", "S0-4-AC3"])
        single = evidence_tools.plan_skeleton(self.repo, CONFIG, self.base, "S0-4", "android")["patch"]["plan"]
        self.assertEqual(single["ac_ids"], ["S0-4-AC1"])
        self.assertFalse((self.repo / "docs/stories/S0-4.md").exists())

    def test_missing_story_file_fails_closed_unless_sprint_task(self):
        self.commit("test/helpers/vectors.dart")
        for story in ("US-99", "us-03", "US-03 ", "S0", "s0-4", "S0-4-x"):
            with self.assertRaisesRegex(ValueError, "story file missing", msg=story):
                evidence_tools.plan_skeleton(self.repo, CONFIG, self.base, story, "android")

    def test_parse_ac_rejects_ids_of_another_task(self):
        self.assertEqual(evidence_tools.parse_ac("US-03", "1, 2,4"), [1, 2, 4])
        self.assertIsNone(evidence_tools.parse_ac("S0-4", ""))
        for bad in ("S0-3-AC1", "0", "-1", "S0-4-AC0", "01"):
            with self.assertRaisesRegex(ValueError, "expected a number", msg=bad):
                evidence_tools.parse_ac("S0-4", bad)

    def test_replan_same_head_keeps_results_still_in_plan(self):
        self.commit("lib/domain/demo.dart")
        out = self.repo / ".agents/cache/verification.json"
        out.parent.mkdir(parents=True)
        first = self.plan()
        out.write_text(json.dumps(first["verification"]), encoding="utf-8")
        evidence_tools.run_check(self.repo, CONFIG, out, "unit", "true", self.repo / ".agents/logs")
        evidence_tools.run_check(self.repo, CONFIG, out, "analyze", "false", self.repo / ".agents/logs")
        recorded = json.loads(out.read_text(encoding="utf-8"))
        recorded["checks"].append({"id": "widget", "status": "passed", "tested_head_sha": recorded["head_sha"]})
        again = self.plan()
        merged, kept = evidence_tools.replan_verification(
            recorded, again["verification"], {c["id"] for c in again["patch"]["plan"]["checks"]})
        status = {c["id"]: c["status"] for c in merged["checks"]}
        self.assertEqual(kept, 2)
        self.assertEqual(status, {"unit": "passed", "analyze": "failed", "android-device": "deferred", "ios-device": "deferred"})

    def test_replan_never_turns_a_recorded_failure_into_a_deferral(self):
        self.commit("lib/domain/demo.dart")
        seeded = self.plan()["verification"]
        head = seeded["head_sha"]
        previous = {"head_sha": head, "checks": [{"id": "ios-device", "status": "failed", "tested_head_sha": head}]}
        merged, _ = evidence_tools.replan_verification(previous, seeded, {"ios-device", "android-device"})
        self.assertEqual({c["id"]: c["status"] for c in merged["checks"]}, {"ios-device": "failed", "android-device": "deferred"})

    def test_replan_keeps_owner_deferral_but_plan_never_seeds_it(self):
        self.commit("packages/audio_mix/lib/src/demo.dart")
        seeded = self.plan()["verification"]
        self.assertNotIn("audio-vectors", {c["id"] for c in seeded["checks"]})
        head = seeded["head_sha"]
        owner = {"id": "audio-vectors", "status": "deferred", "defer_reason": "owner_decision", "tested_head_sha": head}
        stale = {"id": "unit", "status": "deferred", "tested_head_sha": head}
        merged, _ = evidence_tools.replan_verification({"head_sha": head, "checks": [owner, stale]}, seeded,
                                                       {"audio-vectors", "unit", "android-device", "ios-device"})
        status = {c["id"]: c["status"] for c in merged["checks"]}
        self.assertEqual(status, {"audio-vectors": "deferred", "android-device": "deferred", "ios-device": "deferred"})

    def test_replan_other_head_drops_old_results(self):
        self.commit("lib/domain/demo.dart")
        seeded = self.plan()["verification"]
        previous = {"head_sha": "0" * 40, "checks": [{"id": "unit", "status": "passed", "tested_head_sha": "0" * 40}]}
        merged, kept = evidence_tools.replan_verification(previous, seeded, {"unit", "android-device", "ios-device"})
        self.assertEqual((merged, kept), (seeded, 0))

    def test_cli_replan_same_head_keeps_passed_results_out_of_run(self):
        # workflow.py resolves the repo from its own path, so run a copy inside the temp repo.
        scripts = self.repo / "scripts/agents"
        scripts.mkdir(parents=True)
        for name in ("workflow.py", "evidence.py", "evidence_tools.py"):
            shutil.copy(ROOT / "scripts/agents" / name, scripts / name)
        (self.repo / "config/agents").mkdir(parents=True)
        shutil.copy(ROOT / "config/agents/workflow.json", self.repo / "config/agents/workflow.json")
        sh(self.repo, "git", "add", "-A")
        sh(self.repo, "git", "commit", "-qm", "tooling")
        folder = self.repo / ".agents/cache"

        def cli(*args):
            proc = subprocess.run([sys.executable, "-B", str(scripts / "workflow.py"), *args, "--dir", str(folder)],
                                  cwd=self.repo, capture_output=True, text=True)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            return proc.stdout

        plan = ("plan", "--base", self.base, "--story", "S0-9", "--ac", "S0-9-AC1,2")
        first = json.loads(cli(*plan))
        self.assertEqual((first["ac_ids"], first["run"], first["kept_results"]), (["S0-9-AC1", "S0-9-AC2"], ["agent-tests"], 0))
        cli("run-check", "--id", "agent-tests", "--cmd", "true")
        again = json.loads(cli(*plan))
        self.assertEqual((again["run"], again["kept_results"]), ([], 1))
        checks = json.loads((folder / "verification.json").read_text(encoding="utf-8"))["checks"]
        self.assertEqual([(c["id"], c["status"]) for c in checks], [("agent-tests", "passed")])

    def test_brief_drops_plans_and_evidence(self):
        active = {"task": {"id": "us-03-abc", "title": "T"}, "phase": "verify", "lease": {"owner": "o", "expires_at": 1060},
                  "plan": {"checks": ["big"] * 50}, "verification": {"checks": ["big"] * 50}, "pending": []}
        small = evidence_tools.brief(active, now=1000)
        self.assertEqual(small["lease_seconds_left"], 60)
        self.assertNotIn("plan", small)
        self.assertNotIn("verification", small)


if __name__ == "__main__":
    unittest.main(verbosity=1)
