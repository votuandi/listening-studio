#!/usr/bin/env python3
"""Integration-test selection for the Flutter Android helper; no device needed."""
import json
import tempfile
import unittest
import unittest.mock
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
            self.skipTest("app not scaffolded yet (US-03 adds integration_test/tests.json)")
        test_map = json.loads(path.read_text(encoding="utf-8"))
        self.assertIn("smoke_test.dart", test_map)
        for test in test_map:
            self.assertTrue((ROOT / "integration_test" / test).is_file(), test)
        for file in (ROOT / "integration_test").glob("*_test.dart"):
            self.assertIn(file.name, test_map, f"{file.name} needs an entry in tests.json")


class RunOrderTests(unittest.TestCase):
    def test_last_failures_then_edited_then_rest(self):
        self.assertEqual(
            android.order_tests(["a_test.dart", "b_test.dart", "c_test.dart", "d_test.dart"],
                                ["integration_test/c_test.dart"], {"d_test.dart"}),
            ["d_test.dart", "c_test.dart", "a_test.dart", "b_test.dart"])

    def run_with_failure(self, **kw):
        ran = []

        def run_one(test):
            ran.append(test)
            return {"test": test, "passed": test != "b"}

        results, not_run = android.run_tests(["a", "b", "c"], run_one, **kw)
        return ran, results, not_run

    def test_first_failure_stops_and_lists_what_did_not_run(self):
        ran, results, not_run = self.run_with_failure()
        self.assertEqual((ran, not_run), (["a", "b"], ["c"]))
        self.assertFalse(results[-1]["passed"])

    def test_keep_going_runs_everything(self):
        ran, results, not_run = self.run_with_failure(keep_going=True)
        self.assertEqual((ran, not_run, len(results)), (["a", "b", "c"], [], 3))

    def test_previous_failures_reads_report_and_tolerates_bad_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            report = Path(tmp) / "report.json"
            self.assertEqual(android.previous_failures(report), set())
            report.write_text("{broken", encoding="utf-8")
            self.assertEqual(android.previous_failures(report), set())
            report.write_text(json.dumps({"results": [{"test": "a", "passed": True}, {"test": "b", "passed": False}]}),
                              encoding="utf-8")
            self.assertEqual(android.previous_failures(report), {"b"})


class BundleTests(unittest.TestCase):
    TESTS = ["a_test.dart", "b_test.dart", "c_test.dart"]

    def results(self, events, code):
        lines = []
        for number, (file, result) in enumerate(events):
            lines.append(json.dumps({"type": "testStart", "test": {"id": number, "name": f"[{file}] does it"}}))
            if result:
                lines.append(json.dumps({"type": "testDone", "testID": number, "result": result, "hidden": False}))
        results, not_run = android.bundle_results(self.TESTS, lines, code, "log")
        return {r["test"]: r["passed"] for r in results}, not_run

    def test_source_groups_each_file_under_its_name(self):
        source = android.bundle_source(self.TESTS)
        self.assertIn("import 'b_test.dart' as t1;", source)
        self.assertIn("group('[b_test.dart]', t1.main);", source)

    def test_all_pass(self):
        done, not_run = self.results([(t, "success") for t in self.TESTS], 0)
        self.assertEqual((done, not_run), ({t: True for t in self.TESTS}, []))

    def test_failure_is_pinned_to_its_file_and_the_rest_not_run(self):
        done, not_run = self.results([("a_test.dart", "success"), ("b_test.dart", "error")], 1)
        self.assertEqual((done, not_run), ({"a_test.dart": True, "b_test.dart": False}, ["c_test.dart"]))

    def test_one_failure_among_passes_fails_the_file(self):
        done, _ = self.results([("a_test.dart", "failure"), ("a_test.dart", "success")], 1)
        self.assertFalse(done["a_test.dart"])

    def test_crash_fails_the_running_file(self):
        done, not_run = self.results([("a_test.dart", "success"), ("b_test.dart", None)], 1)
        self.assertEqual((done, not_run), ({"a_test.dart": True, "b_test.dart": False}, ["c_test.dart"]))

    def test_crash_after_an_earlier_failure_still_fails_the_running_file(self):
        done, _ = self.results([("a_test.dart", "error"), ("b_test.dart", "success"), ("c_test.dart", None)], 1)
        self.assertEqual(done, {"a_test.dart": False, "b_test.dart": True, "c_test.dart": False})

    def test_build_failure_passes_nothing(self):
        done, not_run = self.results([], 1)
        self.assertEqual((done, not_run), ({"a_test.dart": False}, ["b_test.dart", "c_test.dart"]))

    def test_file_that_never_ran_is_reported_even_with_exit_0(self):
        _, not_run = self.results([("a_test.dart", "success"), ("b_test.dart", "success")], 0)
        self.assertEqual(not_run, ["c_test.dart"])


GRADLE = """
android { defaultConfig { applicationId = "com.x.app" }
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
        }
        create("prod") {
            dimension = "environment"
        }
    }
}
"""


class FlavorTests(unittest.TestCase):
    def test_default_flavor_comes_from_pubspec(self):
        self.assertEqual(android.default_flavor("flutter:\n  default-flavor: dev\n"), "dev")
        self.assertIsNone(android.default_flavor("flutter:\n  # default-flavor: dev\n  generate: true\n"))

    def test_apk_name_follows_the_flavor(self):
        self.assertTrue(android.apk_path("dev").endswith("/app-dev-debug.apk"))
        self.assertTrue(android.apk_path(None).endswith("/app-debug.apk"))

    def test_app_id_gets_only_its_own_flavor_suffix(self):
        self.assertEqual(android.flavored_id(GRADLE, "dev"), "com.x.app.dev")
        self.assertEqual(android.flavored_id(GRADLE, "prod"), "com.x.app")
        self.assertEqual(android.flavored_id(GRADLE, None), "com.x.app")
        self.assertIsNone(android.flavored_id("android {}", "dev"))

    def test_installed_needs_the_exact_package(self):
        with unittest.mock.patch.object(android, "sh") as sh:
            sh.return_value.stdout = "package:com.x.app.dev\n"
            self.assertTrue(android.installed("com.x.app.dev"))
            self.assertFalse(android.installed("com.x.app"))


class BuildTargetTests(unittest.TestCase):
    def test_device_abi_maps_to_flutter_target_platform(self):
        self.assertEqual(android.target_platform("x86_64\n"), "android-x64")
        self.assertEqual(android.target_platform("arm64-v8a"), "android-arm64")
        self.assertEqual(android.target_platform("armeabi-v7a"), "android-arm")

    def test_unknown_abi_builds_every_abi(self):
        for abi in ("", None, "mips"):
            self.assertIsNone(android.target_platform(abi))
            self.assertNotIn("--target-platform", android.build_command(None))

    def test_build_command_limits_to_one_platform(self):
        cmd = android.build_command("android-x64")
        self.assertEqual(cmd[-2:], ["--target-platform", "android-x64"])
        self.assertIn("--debug", cmd)


if __name__ == "__main__":
    unittest.main()
