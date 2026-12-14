---
name: regression-ios
description: Run iOS regression on Mac for Listening Studio tasks whose iOS validation was deferred during Android development; recover GitHub evidence and persist actual results.
disable-model-invocation: true
---

# Regression iOS

Read AGENTS.md, docs/agents/rules.md, docs/agents/playbooks/evidence-contract.md and docs/agents/ios-regression.md. This invocation authorizes regression and evidence/notes updates, not store submission, spending or automatic story merges.

1. Read actual git status/worktrees, remote workflow state and `python3 scripts/agents/workflow.py ios-regression-status`. The queue contains active/merged tasks with missing iOS checks; future unimplemented backlog tasks are not regression work. Preserve unrelated edits and live leases.
2. On Mac verify Xcode/SDK/simulator, CocoaPods, the `.fvmrc` Flutter pin (`fvm install`), `pubspec.lock` dependencies (`fvm flutter pub get`), signing availability. Prefer simulator for native runtime; physical iPhone evidence requires an actual device/authorized signing. No Mac: leave pending, save exact blocker, do not report PASS or start paid builds.
3. For each queued task read its original AC, full diff, plan and recorded head/build. Checkout that head in an isolated worktree; compare current integrated main as a separate integration run. Never label an old build as covering new source. If historical head cannot build with available tooling, record blocked and the actual failure; do not replace the recorded SHA.
4. Build a real debug app (`fvm flutter build ios --debug --no-codesign` for build checks, `fvm flutter test integration_test/<file> -d <simulator or device>` for runtime), install and exercise AC with assertion-bearing integration tests, including text scale, accessibility, background audio, audio session interruptions and lifecycle as applicable. A host widget test or desktop run is not native runtime; TTS speed, memory and background-rendering AC need a physical iPhone. Reuse relevant Listening Studio domain skills (`ls-audio-correctness` for rendering, caching and encoders). Run host regressions for changes; code defects need a separate reviewed fix PR, not a rewrite of the immutable merged evidence scope.
5. For merged tasks acquire `claim-validation --owner OWNER`; renew every five minutes. Use `release-checkpoint --owner OWNER --task TASK_ID --patch PATCH --release` to update verification with complete per-check metadata and durable artifacts. Preserve all Android checks and original plan/head. For an active task acquire its implementation lease, resume its recorded mode/flatform and use checkpoint, not release-checkpoint. Do not steal a live lease or start the next story.
6. Replace each iOS deferral only with actual passed/failed/blocked results. Keep physical iPhone pending until tested. Never drop an obligation to clear a gate. Save GitHub state and update docs/agents/ios-regression.md through a reviewed branch/PR; report original tested SHAs, check outcomes, artifacts and remaining debt. Full release readiness still uses release-status and the complete integrated release checks.
