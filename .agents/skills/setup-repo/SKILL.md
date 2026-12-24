---
name: setup-repo
description: Prepare or repair the Listening Studio (Flutter) development environment in a local checkout, Codex web or Antigravity workspace. Use only when explicitly asked to set up this repository, check prerequisites, or prepare it before implementing stories.
disable-model-invocation: true
---

# Set up Listening Studio

Read `AGENTS.md`, `docs/agents/rules.md` and
`docs/agents/README.md`. Work from the repository root. Complete the setup,
report actual results, and leave the checkout ready for a story runner.

1. Inspect OS, `git status`, remotes and branch. Preserve unrelated edits and
   credentials. Check Python, git, `gh`, fvm, Flutter, Dart, Java and the
   Android SDK.
2. Require Python 3.11+. Flutter comes from the repository pin: `.fvmrc`
   (created by US-03). With a pin, run `fvm install` and use `fvm flutter` /
   `fvm dart`; check the pinned version against the `sherpa_onnx` requirements in
   `docs/01-ke-hoach-san-pham.md`; the Android NDK and CMake must be installed for its native build. Without
   a pin, report it and use the installed stable Flutter only for agent setup; do
   not blindly install the newest SDK. Prefer user-level installs; no machine-wide
   privilege changes. `dart` on PATH must be 3.9+ for the Dart MCP server.
3. If `pubspec.yaml` exists, run `fvm flutter pub get` (and `dart pub get` in
   `packages/*`) with the committed `pubspec.lock`; do not upgrade dependencies
   during setup. Inspect build scripts before running unfamiliar code. If there
   is no `pubspec.yaml`, report **app not scaffolded** and continue agent setup.
   Scaffolding belongs to US-03; do not silently create it.
4. Run, resolve setup defects, and rerun affected checks:

   ```bash
   python3 scripts/agents/setup.py
   python3 scripts/agents/verify.py
   python3 scripts/agents/test_setup.py
   python3 scripts/agents/test_workflow.py
   python3 scripts/agents/test_evidence_tools.py
   python3 scripts/agents/test_android.py
   python3 scripts/agents/test_device_lock.py
   ```

   On Windows, `py -3` is an alternative after verifying its version. Generate
   adapters from canonical sources; do not edit generated adapters directly.
5. Inspect available GitHub access: authenticated `gh` or connected GitHub tools
   with repository read/write, PR, review and CI capabilities. Read
   `docs/agents/playbooks/story-runner.md` for state access. Verify access without
   exposing tokens. Missing credentials are a concrete blocker for PR automation;
   do not invent authorization or save secrets in git. Setup does not claim a
   story, create the control branch, implement a story or merge anything.
6. Inspect configured MCPs (`context7`, `dart` on by default). Use working
   existing connections first. Enable only requested/needed services after their
   prerequisites are available. Account OAuth, paid jobs, signing and store
   actions follow the user's actual scope. Never enable permission bypass as a
   side effect of setup.
   - Codex: confirm the checkout is a trusted project; otherwise
     `.codex/config.toml` and `.codex/agents/` are not loaded. Report it as a
     blocker with the fix from `docs/agents/README.md`.
   - Antigravity: confirm the workspace root is this repository so
     `.agents/rules/`, `.agents/agents/` and `.agents/mcp_config.json` load.
   - Confirm both subagents (`story-worker`, `story-reviewer`) are discoverable in
     the current client; the runners depend on them.
7. If the app exists, run `analyze`, `format` and `unit` as listed in
   `docs/agents/verification.md`. Run `python3 scripts/agents/android.py doctor`
   and check Xcode/iOS tooling only where applicable. Codex web/Linux cannot
   supply a real iPhone, a physical Android phone for TTS speed checks or Xcode by assumption. Record missing
   native/device capabilities as pending; they do not prevent offline code work,
   but can prevent a story meeting its Definition of Done.
8. Report versions, checks run and their outcomes, available GitHub/device
   capabilities, tracked changes and remaining blockers. If files needed fixing,
   validate and describe them. Do not push setup changes without authorization in
   the active task. Suggest the exact invocation for the current client when the
   environment is ready: `$run-story-next` / `$run-story-auto` in Codex,
   `/run-story-next` / `/run-story-auto` in Claude Code, "Chạy skill
   run-story-next" in Antigravity.

Load only task-relevant skills. Do not clone upstream skill packs or reread all
skills during every setup. A missing dependency is not a reason to modify AC,
disable tests or declare device validation complete.
