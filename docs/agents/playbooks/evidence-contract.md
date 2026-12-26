# Development and release evidence contract (version 2)

The user approved separate development merge and release gates. Functional AC,
text-preparation/audio correctness, Gate 1/Gate 2, architecture and full release DoD are unchanged.
A development merge never means an unrun check passed or a product is ready to ship.

## Helpers

Agents do not build this JSON by hand. `workflow.py plan` classifies the real
`base...HEAD` diff and lists the required checks, seeding only policy-permitted
deferrals. `workflow.py run-check` runs one command on a clean committed head and
records its result with full metadata and the log as artifact. `workflow.py
evidence-patch` merges both and runs this gate locally. The rest of this file is
reference for reviewers and unusual cases.

`plan` options that matter:

- `--story US-16 --ac 1,2,4` takes AC IDs from `docs/stories/US-16.md`; omitting
  `--ac` takes every AC. AC numbers start at 1. Only an `S<sprint>-<n>` task may
  plan without a story file; any other missing story (`US-99`, `us-03`) fails closed.
- A backlog task with no story file (an ad-hoc `S<n>-<m>` task) passes its own ID and AC list, with
  no temporary story file: `--story S0-4 --ac S0-4-AC1,S0-4-AC2,S0-4-AC3` (bare
  numbers `--ac 1,2,3` give the same IDs). Without `--ac` it plans one AC, `S0-4-AC1`,
  meaning the checkbox title. List one AC per checkbox sub-requirement when a task
  has several, so review can check coverage.
- Re-running `plan` on the same head keeps recorded results for checks still in the
  new plan (a recorded failure is never replaced by a seeded deferral) and drops
  results for checks the plan no longer requires. On a different head only seeded
  deferrals remain. Its `run` output lists what still needs a passing result.

## Policy and scope

`config/agents/workflow.json:evidence_policy` is the machine policy. The helper
classifies **every live GitHub diff path**, including rename source paths, against
its patterns. Unknown paths or a mismatch with the plan block development merge.
Multiple classifications accumulate requirements; choosing a less demanding scope
cannot erase a native requirement. Extend policy with reviewed evidence when a new
source directory is introduced; never reclassify merely to clear a blocker.

| Scope | Development evidence | Release evidence |
| --- | --- | --- |
| logic | analyze, format, unit, invariants (TextPrep property tests) | physical Android/iOS validation may be deferred |
| audio | analyze, format, unit, audio-vectors (TextPrep vectors, cache key, mixer and timeline tests), Android debug build | physical Android/iOS validation may be deferred; TTS speed/RAM AC still need a real phone before release |
| shared_ui | analyze, format, unit (includes every widget test), Android debug build (android-integration is a release-gate check) | iOS runtime and physical Android/iOS may be deferred if no native iOS/sensitive scope also applies |
| android_native | analyze, format, unit, Android build (android-integration deferred to release) | physical Android/iOS may be deferred |
| ios_native | analyze, format, unit, iOS build and iOS native runtime | physical devices may be deferred after required native runtime |
| device_sensitive | throwaway benchmark apps in `spikes/`, on-device TTS engine, model download, native encoders, background rendering, purchases, sharing require Android and iOS build/runtime | physical-device checks cannot be deferred by this default policy |
| account_release | actual account/signing/store authorization/action evidence | no implicit purchase, signing or release authority |
| tooling | agent tests | no app/device claim |

`pubspec.yaml`, `pubspec.lock`, `.fvmrc` and package manifests still classify as both native scopes. The flatform selection below controls which native checks run before development merge; missing Mac/Xcode may be recorded as iOS debt. Pure logic does not require phone UI before merge. Approved deferrals do
not skip AC: they carry the obligation to the release gate. Account milestones
without executable authorized work remain blockers; do not skip them.

## Plan and results

A checkpoint opts in with `evidence_version: 2` and a `plan`:

```json
{
  "evidence_version": 2,
  "head_sha": "ACTUAL_PR_HEAD",
  "plan": {
    "policy_version": 2,
    "changed_files": ["packages/text_prep/lib/src/split.dart"],
    "scopes": ["logic"],
    "ac_ids": ["US-16-AC1", "US-16-AC2"],
    "checks": [
      {"id": "unit", "type": "unit", "gate": "development", "platform": "host", "ac_ids": ["US-16-AC1", "US-16-AC2"]}
    ]
  }
}
```

This illustrates a mapping entry, **not a complete ready matrix**: add every check
required by the policy, and additional AC checks as necessary. AC IDs must come from
the exact story subset, including all relevant acceptance criteria. Review verifies
coverage against the actual AC and diff; the helper cannot prove an agent ran a
command or that a declared AC list is complete.

`verification.head_sha` must equal the current PR head. Its `checks` has exactly
one result per plan ID. Each result contains `id`, `status`, `tested_head_sha`,
`platform`, `command` (or real action), `summary`, numeric UTC epoch `timestamp`,
`os`, `device`, `build`, and `artifacts` (a list, empty only when no artifact exists).
Use actual host/build descriptions, not sample values. Native checks additionally
need `build_kind: development` (physical/release checks also accept an actual release build), a durable build/runtime artifact, and runtime checks
need `runtime: true`. Physical checks need `device_kind: physical`.

Statuses are distinct:

- `passed`: action actually ran and established the stated check.
- `failed`: observed failure; blocks both gates until a complete valid rerun passes.
- `blocked`: required check cannot run; blocks development until resolved or a
  **policy-permitted release-only** check is explicitly assessed as deferred.
- `deferred`: only for policy-allowed release checks. Retain AC mapping/platform,
  plus `reason`, `method`, `completion_condition`, and `deadline: before_release`.
  It permits development merge only, never release. No failed check may become a
  deferral; the helper retains failure memory even across head changes.
  A development check may be deferred only where its spec has `owner_deferral`
  (`{"decision_ref": "<file recording the owner's decision>", "stories": ["US-XX"]}`; none
  today): `defer_reason: owner_decision`, `decision_ref` equal to the spec's and every
  plan AC from a named story. It stays release debt. Only the owner's explicit decision
  adds an `owner_deferral`; a runner or worker never does.
- `not_applicable`: only when the configured check explicitly permits the scopes;
  requires `ac_rationale` and nonempty `diff_paths` from this diff. The default
  policy intentionally grants no blanket N/A exemption. Missing environment is
  never evidence of non-applicability. Add a narrowly reviewed policy allowance
  when actual AC/diff justify one.

`pending` contains **development blockers only**; deferred release work lives in
results, not a vague pending string. `definition_of_done` is retained for legacy
readers but is not a gate. Development and release results are computed separately.
A policy version change, missing classification or missing metadata fails closed.

## Runtime checks in the nine steps

Plan maps AC → assertion → check type → platform → mandatory gate. UI verification
first runs `scripts/agents/android.py doctor`: fvm/Flutter, ADB, attached
emulator/device and a scaffolded app. Repair missing local setup within
authorization before declaring a blocker. Do not buy cloud builds or invent device
evidence.

Store assertion-bearing integration tests in `integration_test/` with an entry in
`integration_test/tests.json`. Pin the serial and actual app build, then run them
through `android.py integration` (or `flutter test integration_test/<file> -d SERIAL`).
Capture real exit status, timestamp, OS/device/build/head and artifact path.
An open-app smoke verifies startup only, not every AC. Test text scale, keyboard
and Back behavior when required by the AC/diff. On failure inspect the relevant
log, fix the cause and rerun only affected checks. Maximum review-fix rounds remain
configured; do not hide flakiness with excessive retries or retry forever.

Host widget tests, `flutter run` on desktop/web and screenshots alone do not
establish a native build/install/runtime. Android runtime does not establish iOS
background audio modes, Info.plist usage strings, StoreKit sandbox or iOS OS behavior.
An emulator never establishes TTS speed, memory or background rendering; that needs
a physical phone and the AC thresholds set from Gate 1.

## Durable progress, release checklist and migration

The authoritative progress/checklist is `.automation/state.json` on
`automation/ls-state`, never merged to main. Schema 2 adds an **unbounded `tasks`
ledger keyed by backlog task ID**, independent of the last-100 activity `history`.
Each confirmed development merge stores implementation status, PR, original head,
merge SHA and the full immutable plan/results. `release_status` is informative;
`release-status` recomputes the gate from evidence. Scope inventory is recorded
from the remote backlog; absent/unmerged task records block release readiness.

`docs/backlog.md` remains the ordered AC/scope inventory; `[x]` still means full
release DoD. Do not tick a deferred story. Runner selection excludes tasks already
recorded merged in the ledger, so unchecked release DoD does not cause duplicate
implementation. Earlier tasks must be implementation-merged or full DoD complete
before later tasks are selected. Manual/account milestones are never silently
skipped. Task titles define stable IDs: preserve titles when adding notes.

After a confirmed merge, even on crash recovery, recording the ledger and selecting
the next task happen in the same conditional state update. No PR is archived until
GitHub confirms merged. If confirmation/save fails, resume the same PR and reconcile.
Review, CI, expected-head squash merge, branch freshness and ownership remain mandatory.

Schema 1 is migrated on read without mutating GitHub; the next owner/CAS write
persists schema 2. Active legacy verification/review is invalidated, same task/mode/
lease retained. Old merged records seed the ledger as `reassessment_required`;
no fabricated evidence or automatic readiness. Do not run an old runner after
migration: schema 2 is rejected by the old client. Keep runners from main current.

For release validation after implementation, run:

```sh
python3 scripts/agents/workflow.py release-status
python3 scripts/agents/workflow.py claim-validation --owner OWNER
python3 scripts/agents/workflow.py release-checkpoint --owner OWNER --task TASK_ID --patch PATCH --release
```

Validation owns a 30-minute cooperative lease with CAS; refresh `claim-validation`
at least every five minutes and release at a planned stop. Other owners cannot
claim implementation/validation during it. A validation patch updates verification,
summary/artifacts only; it cannot rewrite the merged scope/head. Test the recorded
original PR commit/build (and scope), keeping its SHA in results. Later release builds
must also validate their full integrated changes under their own release task; do
not relabel old evidence as covering a new build. A new feature head invalidates
review, plan and results. Store final evidence on control state/PR after committing
source; never commit evidence containing its own future head SHA.

For a merged schema-1 record only, `release-checkpoint --reassess-legacy` accepts an
explicit v2 plan/head/evidence after re-fetching the confirmed merged PR head and
complete live diff. It rejects rewriting an already assessed v2 record. Deferred
results remain unverified. No local-only checklist and no history truncation can
silently erase release debt. Actual release always requires all mandatory results.

## Platform development policy (user update 12/11/2026)

This policy supersedes earlier requirements that missing iOS native evidence always blocks development merge. Default flatform is android; ios and both are explicit options. All host checks/CI/review remain mandatory. Keep unselected-platform checks deferred with defer_reason=platform_not_selected; missing Mac/Xcode permits iOS deferral with defer_reason=missing_ios_host even for ios/both. Preserve reason, method, completion_condition and deadline before_release; never defer a failed check. Physical-device release debt may wait during emulator-first development. Release readiness still requires all original AC and both platforms. Track every outstanding iOS check on GitHub and use regression-ios on Mac. See docs/agents/ios-regression.md (from repo root).
