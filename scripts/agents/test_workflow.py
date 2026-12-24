#!/usr/bin/env python3
"""Exercise recovery, cooperative ownership and merge guards without real merges."""
import base64
import copy
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from workflow import (ApiError, BridgePending, GitHub, Workflow, WorkflowError,
                      backlog_tasks, dump, merge_gate, release_gate, ios_regression_queue)
from evidence import evidence_gate

ROOT = Path(__file__).resolve().parents[2]
CONFIG = {**json.loads((ROOT / "config/agents/workflow.json").read_text(encoding="utf-8")), "release_scope": "MVP"}  # fixtures use a fixed scope
BACKLOG = "## MVP (177 giờ)\n### M1 · Spike rủi ro\n- [ ] [US-05](stories/US-05.md) phần 1\n- [ ] [US-05](stories/US-05.md) phần 2\n## Phase 2 · sau MVP (93 giờ)\n- [ ] Later\n"


class FakeGitHub:
    def __init__(self):
        self.state, self.sha, self.merged, self.force_conflict = None, None, False, False
        self.backlog, self.merge_calls = BACKLOG, []
        self.snapshot = good_snapshot()
        self.large = False

    def request(self, method, endpoint, body=None):
        if "/contents/" in endpoint:
            if method == "PUT":
                if body.get("sha") != self.sha or self.force_conflict:
                    raise ApiError(409, "conflict")
                self.state = json.loads(base64.b64decode(body["content"]))
                self.sha = str(int(self.sha or 0) + 1)
                return {"content": {"sha": self.sha}}
            if "backlog.md" in endpoint:
                return {"content": base64.b64encode(self.backlog.encode()).decode(), "encoding": "base64", "sha": "backlog"}
            if self.state is None:
                raise ApiError(404, "not found")
            if self.large:
                # GitHub's contents API returns no content for files over 1 MB.
                return {"content": "", "encoding": "none", "sha": self.sha}
            return {"content": base64.b64encode(dump(self.state).encode()).decode(), "encoding": "base64", "sha": self.sha}
        if "/git/blobs/" in endpoint:
            assert endpoint.endswith("/" + str(self.sha))
            return {"content": base64.b64encode(dump(self.state).encode()).decode(), "encoding": "base64"}
        if "/pulls/" in endpoint:
            if method == "PUT" and endpoint.endswith("/merge"):
                self.merge_calls.append(body)
                self.merged = True
                return {"merged": True, "sha": "merge"}
            return {"merged": self.merged, "state": "closed" if self.merged else "open", "merge_commit_sha": "merge", "head": {"sha": "head"}, "changed_files": 1}
        if "/git/ref/" in endpoint:
            return {"object": {"sha": "base"}}
        if endpoint == "repos/" + CONFIG["repository"]:
            return {"full_name": CONFIG["repository"]}
        raise AssertionError((method, endpoint, body))


def good_snapshot():
    return {"repository": CONFIG["repository"], "observed_at": 1000,
            "changed_files": ["lib/domain/project.dart"], "manifest_present": False,
            "base_sha": "base", "merge_base_sha": "base", "review_decision": "NO_REVIEW_REQUIRED",
            "review_blockers": [], "unresolved_threads": 0,
            "checks": [{"name": "verify", "head_sha": "head", "status": "completed", "conclusion": "success"}],
            "pr": {"number": 12, "state": "open", "draft": False, "merged": False, "base_branch": "main",
                   "head_repository": CONFIG["repository"], "head_branch": "agent/test", "head_sha": "head",
                   "mergeable": True, "mergeable_state": "clean"}}


def evidence(scope='logic', path='lib/domain/project.dart', deferred=False):
    policy = CONFIG['evidence_policy']
    ids = policy['scopes'][scope]['checks']
    mapping = [{'id': cid, 'type': cid, 'gate': policy['checks'][cid]['gate'],
                'platform': policy['checks'][cid]['platform'], 'ac_ids': ['AC1']} for cid in ids]
    checks = []
    for m in mapping:
        c = {'id': m['id'], 'status': 'passed', 'command': 'actual command/action',
             'summary': 'observed result', 'tested_head_sha': 'head', 'timestamp': 999,
             'platform': m['platform'], 'device': 'fixture-host', 'os': 'fixture-OS',
             'build': 'fixture-build', 'artifacts': ['https://example.test/artifact'],
             'build_kind': 'development', 'runtime': True, 'device_kind': 'physical'}
        if deferred and m['gate'] == 'release':
            c.update(status='deferred', reason='device unavailable', method='run mapped AC on physical device',
                     completion_condition='all mapped assertions pass', deadline='before_release')
        checks.append(c)
    return {'head_sha': 'head', 'pr_number': 12, 'evidence_version': 2, 'flatform': 'both',
            'plan': {'policy_version': policy['version'], 'changed_files': [path], 'scopes': [scope],
                     'ac_ids': ['AC1'], 'checks': mapping},
            'verification': {'head_sha': 'head', 'checks': checks},
            'review': {'head_sha': 'head', 'status': 'passed', 'kind': 'self', 'blocking_findings': []},
            'definition_of_done': False, 'pending': []}


AUDIO_PATH = 'packages/audio_mix/lib/src/mixer.dart'
OWNER_DEFERRAL = {'decision_ref': 'docs/gates.md', 'stories': ['US-30']}


def allow_owner_deferral():
    """No shipped check has owner_deferral; tests switch it on for audio-vectors."""
    return mock.patch.dict(CONFIG['evidence_policy']['checks']['audio-vectors'], owner_deferral=OWNER_DEFERRAL)


def owner_deferred(story='US-30', **override):
    value = evidence('audio', AUDIO_PATH, deferred=True)
    # packages/audio_mix is also logic scope.
    value['plan']['scopes'] = ['logic', 'audio']
    value['plan']['ac_ids'] = [f'{story}-AC1']
    for m in value['plan']['checks']:
        m['ac_ids'] = [f'{story}-AC1']
    check = next(c for c in value['verification']['checks'] if c['id'] == 'audio-vectors')
    check.update(status='deferred', defer_reason='owner_decision', decision_ref='docs/gates.md',
                 reason='Owner deferred this gate to before release', method='Run the vectors',
                 completion_condition='audio-vectors passed', deadline='before_release')
    check.update(override)
    return value


class WorkflowTests(unittest.TestCase):

    def test_owner_deferral_is_refused_unless_configured(self):
        self.assertFalse([c for c, spec in CONFIG['evidence_policy']['checks'].items() if 'owner_deferral' in spec])
        self.assertIn('audio-vectors: deferral forbidden', evidence_gate(owner_deferred(), CONFIG, self.now)['reasons'])

    def test_owner_decision_defers_for_development_only(self):
        with allow_owner_deferral():
            self.assertEqual(evidence_gate(owner_deferred(), CONFIG, self.now)['reasons'], [])
            release = evidence_gate(owner_deferred(), CONFIG, self.now, release=True)
        self.assertIn('audio-vectors: deferred release validation', release['reasons'])

    def test_owner_deferral_needs_reason_decision_and_named_story(self):
        refused = [owner_deferred(defer_reason=None), owner_deferred(defer_reason='release_validation'),
                   owner_deferred(decision_ref=None), owner_deferred(decision_ref='docs/backlog.md'),
                   owner_deferred(story='US-16'), owner_deferred(reason=''), owner_deferred(method=' '),
                   owner_deferred(completion_condition=None), owner_deferred(deadline='later')]
        value = owner_deferred()
        value['plan']['ac_ids'].append('US-16-AC1')
        value['plan']['checks'][0]['ac_ids'].append('US-16-AC1')
        with allow_owner_deferral():
            for value in [*refused, value]:
                self.assertFalse(evidence_gate(value, CONFIG, self.now)['ready'])

    def test_failed_check_cannot_become_owner_deferral(self):
        self.claim_ready()
        with allow_owner_deferral():
            self.flow.checkpoint('owner1', owner_deferred(status='failed'))
            self.assertIn('audio-vectors', self.api.state['active']['unresolved_failures'])
            with self.assertRaisesRegex(WorkflowError, 'passing rerun'):
                self.flow.checkpoint('owner1', owner_deferred())

    def test_owner_deferred_check_merges_but_stays_release_debt(self):
        self.claim_ready()
        self.api.snapshot['changed_files'] = [AUDIO_PATH]
        with allow_owner_deferral():
            self.flow.checkpoint('owner1', owner_deferred())
            self.assertTrue(self.flow.gate()['ready'])
            self.assertEqual(self.flow.merge('owner1')['status'], 'merged')
            task_id = next(iter(self.api.state['tasks']))
            self.api.state['scope_tasks'] = {'MVP': [task_id]}
            reasons = release_gate(self.api.state, CONFIG, self.now)['reasons']
        self.assertIn(f'{task_id}: audio-vectors: deferred release validation', reasons)

    def test_platform_selection_and_missing_ios_host(self):
        for target, other in [('android', 'ios'), ('ios', 'android'), ('both', 'ios')]:
            active = evidence('ios_native', 'ios/App.swift')
            active['flatform'] = target
            for check in active['verification']['checks']:
                if check['platform'] == other:
                    check.update(status='deferred', defer_reason='missing_ios_host' if target == 'both' else 'platform_not_selected', reason='host unavailable or platform outside this run', method='run actual native check on target host', completion_condition='mapped AC pass with artifacts', deadline='before_release')
            self.assertTrue(evidence_gate(active, CONFIG, self.now)['ready'])
            self.assertFalse(evidence_gate(active, CONFIG, self.now, release=True)['ready'])

    def test_selected_android_cannot_be_deferred_as_unselected(self):
        active = evidence('android_native', 'android/App.kt')
        active['flatform'] = 'android'
        check = next(c for c in active['verification']['checks'] if c['id'] == 'android-build')
        check.update(status='deferred', defer_reason='platform_not_selected', reason='no host', method='build later', completion_condition='native build passes', deadline='before_release')
        self.assertFalse(evidence_gate(active, CONFIG, self.now)['ready'])

    def test_state_over_contents_api_limit_is_read_through_blob(self):
        active = self.flow.claim('next', 'owner')
        self.api.large = True
        self.assertEqual(self.flow.checkpoint('owner', {})['task'], active['task'])

    def test_claim_records_default_and_explicit_flatform(self):
        active = self.flow.claim('next', 'owner')
        self.assertEqual(active['flatform'], 'android')
        active = self.flow.claim('next', 'owner', flatform='ios')
        self.assertEqual(active['flatform'], 'ios')
        self.assertEqual(self.flow.claim('next', 'owner')['flatform'], 'ios')
        with self.assertRaises(WorkflowError):
            self.flow.claim('auto', 'owner', flatform='wrong')

    def test_android_native_platform_debt_only_when_ios_selected(self):
        active = evidence('android_native', 'android/App.kt')
        active['flatform'] = 'ios'
        for check in active['verification']['checks']:
            if check['platform'] == 'android':
                check.update(status='deferred', defer_reason='platform_not_selected', reason='iOS-only run', method='run Android on WSL emulator', completion_condition='native Android checks pass', deadline='before_release')
        self.assertTrue(evidence_gate(active, CONFIG, self.now)['ready'])
        self.assertFalse(evidence_gate(active, CONFIG, self.now, release=True)['ready'])
        active['flatform'] = 'both'
        self.assertFalse(evidence_gate(active, CONFIG, self.now)['ready'])

    def test_ios_queue_rejects_invalid_pass_and_incomplete_plan(self):
        active = evidence('ios_native', 'ios/App.swift')
        active['task'] = {'id': 'ios-task'}
        self.assertEqual(ios_regression_queue([active], CONFIG, self.now), [])
        check = next(c for c in active['verification']['checks'] if c['id'] == 'ios-native-runtime')
        check['artifacts'] = []
        self.assertIn('ios-native-runtime', ios_regression_queue([active], CONFIG, self.now)[0]['checks'])
        active['plan']['checks'] = [m for m in active['plan']['checks'] if m['platform'] != 'ios']
        self.assertTrue(ios_regression_queue([active], CONFIG, self.now)[0]['reassessment_required'])

    def setUp(self):
        self.api, self.now = FakeGitHub(), 1000
        self.flow = Workflow(self.api, CONFIG, lambda: self.now)

    def claim_ready(self, mode="auto"):
        active = self.flow.claim(mode, "owner1")
        self.api.snapshot["pr"]["head_branch"] = active["branch"]
        self.flow.checkpoint("owner1", evidence())
        self.flow.snapshot = lambda number: copy.deepcopy(self.api.snapshot)

    def test_split_stories_and_release_scope(self):
        tasks = backlog_tasks(BACKLOG)
        self.assertNotEqual(tasks[0]["id"], tasks[1]["id"])
        self.assertEqual(tasks[0]["release"], "MVP")
        self.api.backlog = BACKLOG.replace("[ ] [US", "[x] [US")
        self.assertEqual(self.flow.claim("auto", "owner1")["status"], "scope_complete")
        self.assertIsNone(self.api.state["active"])

    def test_resume_does_not_select_second_task(self):
        original = self.flow.claim("auto", "owner1")
        self.flow.checkpoint("owner1", {"phase": "implement", "head_sha": "wip", "next_action": "finish AC2"})
        self.now += CONFIG["lease_seconds"] + 1
        resumed = self.flow.claim("auto", "owner2")
        self.assertEqual(resumed["run_id"], original["run_id"])
        self.assertEqual(resumed["head_sha"], "wip")
        self.assertEqual(resumed["next_action"], "finish AC2")
        with self.assertRaises(WorkflowError):
            self.flow.guard("owner1")

    def test_live_other_owner_and_conflicting_updates_block(self):
        self.flow.claim("auto", "owner1")
        with self.assertRaisesRegex(WorkflowError, "Another owner"):
            self.flow.claim("auto", "owner2")
        self.api.force_conflict = True
        with self.assertRaisesRegex(WorkflowError, "Concurrent state"):
            self.flow.checkpoint("owner1", {"phase": "plan"})
        self.assertEqual(self.api.state["active"]["phase"], "scope")

    def test_new_head_invalidates_review_and_verification(self):
        self.claim_ready()
        active = self.flow.checkpoint("owner1", {"head_sha": "new-head"})
        self.assertNotIn("review", active)
        self.assertNotIn("verification", active)
        self.assertFalse(active["definition_of_done"])

    def test_next_cannot_merge_even_when_ready(self):
        self.claim_ready("next")
        self.assertTrue(self.flow.gate()["ready"])
        with self.assertRaisesRegex(WorkflowError, "never authorizes"):
            self.flow.merge("owner1")
        self.assertEqual(self.api.merge_calls, [])

    def test_merge_pins_head_and_archives_only_confirmed_merge(self):
        self.claim_ready()
        self.assertEqual(self.flow.merge("owner1")["status"], "merged")
        self.assertEqual(self.api.merge_calls, [{"sha": "head", "merge_method": "squash"}])
        self.assertIsNone(self.api.state["active"])
        self.assertEqual(self.api.state["history"][0]["phase"], "merged")

    def test_merged_pr_recovers_after_crash_and_reconciles_backlog(self):
        self.claim_ready()
        self.api.merged = True  # Crash after GitHub merged, before archive.
        self.api.backlog = BACKLOG.replace("- [ ]", "- [x]")
        self.assertEqual(self.flow.claim("auto", "owner1")["status"], "scope_complete")
        self.assertEqual(len(self.api.state["history"]), 1)

    def test_merged_unchecked_task_advances_without_duplicate_implementation(self):
        self.claim_ready()
        self.api.merged = True
        resumed = self.flow.claim("auto", "owner1")
        self.assertNotEqual(resumed["task"]["id"], self.api.state["history"][0]["task"]["id"])
        self.assertEqual(len(self.api.state["tasks"]), 1)

    def test_release_and_reclaim_preserves_work_and_mode(self):
        self.flow.claim("auto", "owner1")
        self.flow.checkpoint("owner1", {"phase": "awaiting_merge"}, release=True)
        active = self.flow.claim("next", "owner2")
        self.assertEqual(active["phase"], "awaiting_merge")
        self.assertEqual(active["mode"], "next")

    def test_gate_rejects_each_unknown_failed_or_stale_fact(self):
        self.claim_ready()
        active = self.api.state["active"]
        mutations = [
            lambda s: s.update(observed_at=0),
            lambda s: s.update(checks=[]),
            lambda s: s["checks"][0].update(conclusion="skipped"),
            lambda s: s["checks"][0].update(head_sha="old"),
            lambda s: s["checks"][0].update(status="in_progress"),
            lambda s: s.update(review_decision="REVIEW_REQUIRED"),
            lambda s: s.update(review_blockers=["reviewer"]),
            lambda s: s.update(unresolved_threads=1),
            lambda s: s.update(merge_base_sha="old-main"),
            lambda s: s["pr"].update(head_sha="new"),
            lambda s: s["pr"].update(draft=True),
            lambda s: s["pr"].update(mergeable=None),
            lambda s: s["pr"].update(base_branch="other"),
        ]
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                snapshot = good_snapshot()
                snapshot["pr"]["head_branch"] = active["branch"]
                mutate(snapshot)
                self.assertFalse(merge_gate(active, snapshot, CONFIG, self.now)["ready"])
        for name in ["verification", "review", "plan", "evidence_version", "pending"]:
            broken = copy.deepcopy(active)
            broken.pop(name)
            self.assertFalse(merge_gate(broken, self.api.snapshot, CONFIG, self.now)["ready"])

    def test_failed_gate_never_calls_merge(self):
        self.claim_ready()
        self.api.snapshot["checks"][0]["conclusion"] = "failure"
        self.assertFalse(self.flow.merge("owner1")["ready"])
        self.assertEqual(self.api.merge_calls, [])

    def test_pending_device_evidence_blocks_even_with_green_ci(self):
        self.claim_ready()
        verification = copy.deepcopy(self.api.state["active"]["verification"])
        verification["checks"][1]["status"] = "pending"
        self.flow.checkpoint("owner1", {"verification": verification})
        self.assertFalse(self.flow.merge("owner1")["ready"])
        self.assertEqual(self.api.merge_calls, [])

    def test_unconfirmed_merge_keeps_active_task(self):
        self.claim_ready()
        request = self.api.request
        def unconfirmed(method, endpoint, body=None):
            if endpoint.endswith("/merge"):
                return {"merged": False, "message": "not merged"}
            return request(method, endpoint, body)
        self.api.request = unconfirmed
        self.assertFalse(self.flow.merge("owner1")["ready"])
        self.assertIsNotNone(self.api.state["active"])
        self.assertEqual(self.api.state["history"], [])

    def test_live_snapshot_reads_all_threads_and_preserves_separate_ci_suites(self):
        api = mock.Mock()
        def request(method, endpoint, body=None):
            if endpoint == "graphql":
                cursor = body["variables"]["cursor"]
                return {"data": {"repository": {"pullRequest": {"reviewDecision": None,
                    "reviewThreads": {"nodes": [{"isResolved": cursor is None}],
                    "pageInfo": {"hasNextPage": cursor is None, "endCursor": "next"}}}}}}
            if "/contents/pubspec.yaml" in endpoint:
                raise ApiError(404, "no manifest")
            if "/pulls/" in endpoint:
                return {"state": "open", "draft": False, "merged": False, "mergeable": True, "mergeable_state": "clean",
                        "changed_files": 1, "base": {"ref": "main"}, "head": {"ref": "agent/test", "sha": "head", "repo": {"full_name": CONFIG["repository"]}}}
            if "/compare/" in endpoint:
                return {"merge_base_commit": {"sha": "base"}}
            return {"object": {"sha": "base"}}
        def pages(endpoint, key=None):
            if endpoint.endswith("/files"):
                return [{"filename": "lib/domain/project.dart"}]
            if endpoint.endswith("/check-runs"):
                return [{"id": index, "name": "verify", "head_sha": "head", "status": "completed", "conclusion": conclusion,
                         "app": {"id": 1}, "check_suite": {"id": suite}}
                        for index, suite, conclusion in [(1, 1, "failure"), (2, 1, "success"), (3, 2, "failure")]]
            if endpoint.endswith("/reviews"):
                return [{"id": index, "user": {"login": login}, "state": state}
                        for index, login, state in [(1, "resolved", "CHANGES_REQUESTED"), (2, "resolved", "APPROVED"),
                                                    (3, "blocker", "CHANGES_REQUESTED"), (4, "blocker", "COMMENTED")]]
            return []
        api.request.side_effect, api.pages.side_effect = request, pages
        snapshot = Workflow(api, CONFIG, lambda: self.now).snapshot(12)
        self.assertEqual(snapshot["unresolved_threads"], 1)
        self.assertEqual(snapshot["review_blockers"], ["blocker"])
        self.assertEqual([c["conclusion"] for c in snapshot["checks"]], ["success", "failure"])

    def test_logic_can_merge_with_devices_deferred_but_release_is_blocked(self):
        self.claim_ready()
        self.flow.checkpoint('owner1', evidence(deferred=True))
        self.assertTrue(self.flow.gate()['ready'])
        self.assertEqual(self.flow.merge('owner1')['status'], 'merged')
        self.assertFalse(release_gate(self.api.state, CONFIG, self.now)['ready'])
        record = next(iter(self.api.state['tasks'].values()))
        self.assertEqual(record['release_status'], 'unverified')
        self.assertFalse(record['checkpoint']['definition_of_done'])

    def test_android_maestro_pass_ios_deferred_and_required_runtime_missing(self):
        self.claim_ready()
        self.api.snapshot['changed_files'] = ['lib/features/exam_list/exam_list_screen.dart']
        value = evidence('shared_ui', 'lib/features/exam_list/exam_list_screen.dart', deferred=True)
        self.flow.checkpoint('owner1', value)
        self.assertTrue(self.flow.gate()['ready'])
        for status in ['failed', 'blocked', 'not_applicable']:
            bad = copy.deepcopy(value)
            next(c for c in bad['verification']['checks'] if c['id'] == 'android-integration')['status'] = status
            self.assertFalse(evidence_gate(bad, CONFIG, self.now)['ready'])

    def test_android_maestro_is_release_gate_and_may_be_deferred_for_merge(self):
        # Owner tests UI by hand (2026-12-10): Maestro no longer blocks merge, still blocks release.
        self.assertEqual(CONFIG['evidence_policy']['checks']['android-integration']['gate'], 'release')
        value = evidence('shared_ui', 'lib/features/exam_list/exam_list_screen.dart', deferred=True)
        check = next(c for c in value['verification']['checks'] if c['id'] == 'android-integration')
        check.update(next(c for c in value['verification']['checks'] if c['id'] == 'android-device'))
        check['id'] = 'android-integration'
        self.assertEqual(check['status'], 'deferred')
        self.assertTrue(evidence_gate(value, CONFIG, self.now)['ready'])
        self.assertFalse(evidence_gate(value, CONFIG, self.now, release=True)['ready'])
        bad = copy.deepcopy(value)
        bad['verification']['checks'] = [c for c in bad['verification']['checks'] if c['id'] != 'android-integration']
        self.assertFalse(evidence_gate(bad, CONFIG, self.now)['ready'])
        self.assertFalse(evidence_gate(value, CONFIG, self.now, release=True)['ready'])

    def test_native_ios_and_sensitive_device_checks_cannot_be_deferred(self):
        for scope, path in [('ios_native', 'ios/Widget.swift'), ('device_sensitive', 'lib/core/tts/tts_engine.dart')]:
            value = evidence(scope, path, deferred=True)
            for c in value['verification']['checks']:
                if c['id'] in ['ios-build', 'ios-native-runtime']:
                    c['status'] = 'blocked'
            self.assertFalse(evidence_gate(value, CONFIG, self.now)['ready'])

    def test_deferral_schema_policy_unknown_scope_and_app_ci_fail_closed(self):
        good = evidence(deferred=True)
        for key in ['reason', 'method', 'completion_condition', 'deadline', 'timestamp', 'platform', 'build', 'tested_head_sha']:
            bad = copy.deepcopy(good)
            next(c for c in bad['verification']['checks'] if c['status'] == 'deferred').pop(key)
            self.assertFalse(evidence_gate(bad, CONFIG, self.now)['ready'], key)
        bad = copy.deepcopy(good)
        bad['plan']['changed_files'] = ['mystery/file.xyz']
        self.assertFalse(evidence_gate(bad, CONFIG, self.now)['ready'])
        self.claim_ready()
        self.api.snapshot['manifest_present'] = True
        self.assertFalse(self.flow.gate()['ready'])
        self.api.snapshot['checks'].append({'name': 'app-checks', 'head_sha': 'head', 'status': 'completed', 'conclusion': 'success'})
        self.assertTrue(self.flow.gate()['ready'])
        self.api.snapshot['checks'][-1]['conclusion'] = 'failure'
        self.assertFalse(self.flow.gate()['ready'])

    def test_failed_check_cannot_be_laundered_with_bare_pass_then_deferral(self):
        self.claim_ready()
        value = evidence()
        check = next(c for c in value['verification']['checks'] if c['id'] == 'ios-device')
        check['status'] = 'failed'
        self.flow.checkpoint('owner1', value)
        self.flow.checkpoint('owner1', {'verification': {'head_sha': 'head', 'checks': [
            {'id': 'ios-device', 'status': 'passed', 'tested_head_sha': 'head'}]}})
        self.assertIn('ios-device', self.api.state['active']['unresolved_failures'])
        with self.assertRaisesRegex(WorkflowError, 'passing rerun'):
            self.flow.checkpoint('owner1', evidence(deferred=True))
        self.flow.checkpoint('owner1', evidence())
        self.assertEqual(self.api.state['active']['unresolved_failures'], [])

    def test_release_ledger_survives_history_truncation_and_validation_uses_cas(self):
        self.claim_ready()
        self.flow.checkpoint('owner1', evidence(deferred=True))
        self.flow.merge('owner1')
        task_id = next(iter(self.api.state['tasks']))
        self.api.state['history'] = []
        self.api.state['scope_tasks'] = {'MVP': [task_id]}
        self.assertFalse(release_gate(self.api.state, CONFIG, self.now)['ready'])
        self.flow.claim_validation('reviewer')
        with self.assertRaisesRegex(WorkflowError, 'validation lease'):
            self.flow.claim('auto', 'other')
        with self.assertRaises(WorkflowError):
            self.flow.release_checkpoint('other', task_id, {})
        self.api.force_conflict = True
        with self.assertRaisesRegex(WorkflowError, 'Concurrent state'):
            self.flow.release_checkpoint('reviewer', task_id, {'verification': evidence()['verification']})
        self.api.force_conflict = False
        self.assertTrue(self.flow.release_checkpoint('reviewer', task_id, {'verification': evidence()['verification']}, release=True)['ready'])
        self.assertTrue(release_gate(self.api.state, CONFIG, self.now)['ready'])
        self.assertEqual(self.api.state['tasks'][task_id]['release_status'], 'verified')

    def test_schema_one_migrates_without_inventing_readiness(self):
        self.claim_ready()
        self.api.state['schema_version'] = 1
        self.api.state.pop('tasks')
        self.api.state['active']['definition_of_done'] = True
        migrated = self.flow.read()[0]
        self.assertEqual(migrated['schema_version'], 2)
        self.assertEqual(migrated['active']['evidence_version'], 1)
        self.assertNotIn('review', migrated['active'])
        self.assertFalse(self.flow.gate()['ready'])
        original = migrated['active']['task']['id']
        self.now += CONFIG['lease_seconds'] + 1
        self.assertEqual(self.flow.claim('auto', 'owner2')['task']['id'], original)

    def test_scope_completion_reports_release_debt_and_new_head_drops_plan(self):
        self.claim_ready()
        self.flow.checkpoint('owner1', evidence(deferred=True))
        task = copy.deepcopy(self.api.state['active']['task'])
        self.flow.merge('owner1')
        self.api.backlog = '## MVP\n- [ ] ' + task['title'] + '\n'
        completed = self.flow.claim('auto', 'owner1')
        self.assertEqual(completed['status'], 'scope_complete')
        self.assertFalse(completed['release_gate']['ready'])
        self.assertIsNone(self.api.state['active'])
        self.api.backlog = BACKLOG
        self.api.merged = False
        self.flow.claim('auto', 'owner1')
        self.flow.checkpoint('owner1', evidence())
        updated = self.flow.checkpoint('owner1', {'head_sha': 'new'})
        self.assertNotIn('plan', updated)
        self.assertNotIn('verification', updated)
        self.assertNotIn('review', updated)

    def test_external_merge_with_different_head_requires_reassessment(self):
        self.claim_ready()
        original = self.api.request
        self.api.merged = True
        def changed(method, endpoint, body=None):
            r = original(method, endpoint, body)
            if '/pulls/' in endpoint:
                r['head']['sha'] = 'external-new-head'
            return r
        self.api.request = changed
        self.flow.claim('auto', 'owner1')
        record = next(iter(self.api.state['tasks'].values()))
        self.assertEqual(record['release_status'], 'reassessment_required')
        self.assertNotIn('verification', record['checkpoint'])

    def test_legacy_merged_release_reassessment_checks_live_head_and_diff(self):
        self.claim_ready()
        self.flow.merge('owner1')
        task_id = next(iter(self.api.state['tasks']))
        record = self.api.state['tasks'][task_id]
        record['checkpoint']['evidence_version'] = 1
        record['checkpoint'].pop('plan')
        self.api.state['scope_tasks'] = {'MVP': [task_id]}
        self.flow.claim_validation('owner1')
        self.api.pages = lambda endpoint: [{'filename': 'lib/domain/project.dart'}]
        value = evidence()
        patch = {k: value[k] for k in ['head_sha', 'evidence_version', 'plan', 'verification']}
        bad = copy.deepcopy(patch)
        bad['head_sha'] = 'invented'
        with self.assertRaisesRegex(WorkflowError, 'merged PR head'):
            self.flow.release_checkpoint('owner1', task_id, bad, reassess=True)
        self.assertTrue(self.flow.release_checkpoint('owner1', task_id, patch, release=True, reassess=True)['ready'])
        self.assertTrue(release_gate(self.api.state, CONFIG, self.now)['ready'])

    def test_shared_native_inputs_require_both_platforms(self):
        from evidence import scopes_for
        for path in ['pubspec.yaml', 'pubspec.lock', '.fvmrc', 'packages/text_prep/pubspec.yaml']:
            scopes, unknown = scopes_for([path], CONFIG['evidence_policy'])
            self.assertFalse(unknown)
            self.assertTrue({'android_native', 'ios_native'}.issubset(scopes))
            required = {cid for scope in scopes for cid in CONFIG['evidence_policy']['scopes'][scope]['checks']}
            self.assertTrue({'android-build', 'android-integration', 'ios-build', 'ios-native-runtime'}.issubset(required))

    def test_spike_apps_are_classified_and_need_device_evidence(self):
        from evidence import scopes_for
        for path in ['spikes/tts_benchmark/lib/main.dart', 'spikes/tts_benchmark/pubspec.yaml',
                     'spikes/tts_benchmark/android/app/build.gradle.kts']:
            scopes, unknown = scopes_for([path], CONFIG['evidence_policy'])
            self.assertFalse(unknown)
            self.assertEqual(scopes, {'device_sensitive'})
            required = set(CONFIG['evidence_policy']['scopes']['device_sensitive']['checks'])
            self.assertTrue({'unit', 'android-build', 'android-device', 'ios-device'}.issubset(required))

    def test_migration_preserves_failed_checks_before_invalidating_evidence(self):
        self.claim_ready()
        self.api.state['schema_version'] = 1
        self.api.state.pop('tasks')
        self.api.state['active']['verification']['checks'] = [{'name': 'Android-device', 'status': 'failed'}]
        migrated = self.flow.claim('auto', 'owner1')
        self.assertIn('android-device', migrated['unresolved_failures'])
        with self.assertRaisesRegex(WorkflowError, 'passing rerun'):
            self.flow.checkpoint('owner1', evidence(deferred=True))
        self.flow.checkpoint('owner1', evidence())
        self.assertEqual(self.api.state['active']['unresolved_failures'], [])

    def test_physical_release_checks_need_real_native_runtime(self):
        value = evidence()
        for c in value['verification']['checks']:
            if c['id'].endswith('-device'):
                c.update(build_kind='web', runtime=False, artifacts=[])
        self.assertFalse(evidence_gate(value, CONFIG, self.now, release=True)['ready'])
        self.assertTrue(evidence_gate(evidence(), CONFIG, self.now, release=True)['ready'])

    def test_bridge_merge_requires_enough_remaining_lease(self):
        self.claim_ready()
        self.api.context = {"started_at": self.now}
        self.api.state["active"]["lease"]["expires_at"] = self.now + 100
        with self.assertRaisesRegex(WorkflowError, "Renew lease"):
            self.flow.merge("owner1")
        self.assertEqual(self.api.merge_calls, [])

    def test_bridge_replays_claim_with_stable_clock_and_identity(self):
        with tempfile.TemporaryDirectory() as directory:
            for attempt in range(15):
                api = GitHub(directory)
                flow = Workflow(api, CONFIG, lambda: api.context["started_at"], api.context["run_id"])
                try:
                    active = flow.claim("auto", "owner1")
                    self.assertEqual(active["run_id"], api.context["run_id"])
                    self.assertEqual(active["run_id"], self.api.state["active"]["run_id"])
                    break
                except BridgePending as error:
                    pending = json.loads(str(error))
                    request = pending["request"]
                    try:
                        body = self.api.request(request["method"], request["endpoint"], request["body"])
                        status = 200
                    except ApiError as failure:
                        body, status = {"message": "not found"}, failure.status
                    Path(pending["response_path"]).write_text(dump({"request_sha256": pending["request_sha256"],
                                                                  "status": status, "body": body}), encoding="utf-8")
            else:
                self.fail("bridge never completed")

    def test_expired_bridge_and_mismatched_response_are_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            api = GitHub(directory)
            with self.assertRaises(BridgePending) as raised:
                api.request("GET", "repos/test")
            pending = json.loads(str(raised.exception))
            Path(pending["response_path"]).write_text(dump({"request_sha256": "wrong", "status": 200, "body": {}}), encoding="utf-8")
            with self.assertRaisesRegex(WorkflowError, "fingerprint"):
                GitHub(directory).request("GET", "repos/test")
            with mock.patch("workflow.time.time", return_value=api.context["started_at"] + 301):
                with self.assertRaisesRegex(WorkflowError, "expired"):
                    GitHub(directory).request("GET", "repos/test")


if __name__ == "__main__":
    unittest.main(verbosity=2)
