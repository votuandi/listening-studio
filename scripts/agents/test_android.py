#!/usr/bin/env python3
"""Integration-test selection for the Flutter Android helper; no device needed."""
import json
import unittest
from pathlib import Path

import android

ROOT = Path(__file__).resolve().parents[2]
TEST_MAP = {
    "smoke_test.dart": ["lib/app/"],
    "dialogue_editor_test.dart": ["lib/features/dialogue_editor/", "lib/data/"],
    "export_audio_test.dart": ["lib/features/export/", "lib/core/audio/"],
}


class SelectionTests(unittest.TestCase):
    def test_feature_change_runs_its_test_plus_smoke(self):
        self.assertEqual(android.select_tests(TEST_MAP, ["lib/features/export/export_screen.dart"]),
                         ["export_audio_test.dart", "smoke_test.dart"])

    def test_unrelated_change_runs_smoke_only(self):
        self.assertEqual(android.select_tests(TEST_MAP, ["docs/backlog.md"]), ["smoke_test.dart"])

    def test_edited_integration_test_runs_itself(self):
        self.assertIn("dialogue_editor_test.dart", android.select_tests(TEST_MAP, ["integration_test/dialogue_editor_test.dart"]))

    def test_native_inputs_run_everything(self):
        for path in ("pubspec.yaml", "pubspec.lock", ".fvmrc", "android/app/build.gradle.kts", "integration_test/common/app.dart"):
            self.assertEqual(android.select_tests(TEST_MAP, [path]), sorted(TEST_MAP), path)

    def test_all_flag(self):
        self.assertEqual(android.select_tests(TEST_MAP, [], run_all=True), sorted(TEST_MAP))

    def test_test_name_normalizes(self):
        for arg in ("smoke", "smoke_test", "smoke_test.dart", "integration_test/smoke_test.dart"):
            self.assertEqual(android.test_name(arg), "smoke_test.dart")

    def test_repo_map_entries_point_to_files_once_the_app_exists(self):
        path = ROOT / "integration_test/tests.json"
        if not path.exists():
            self.skipTest("app not scaffolded yet (US-01 adds integration_test/tests.json)")
        test_map = json.loads(path.read_text(encoding="utf-8"))
        self.assertIn("smoke_test.dart", test_map)
        for test in test_map:
            self.assertTrue((ROOT / "integration_test" / test).is_file(), test)
        for file in (ROOT / "integration_test").glob("*_test.dart"):
            self.assertIn(file.name, test_map, f"{file.name} needs an entry in tests.json")


if __name__ == "__main__":
    unittest.main()
