---
name: ls-audio-correctness
description: Implement, test or review Listening Studio text preparation (packages/text_prep: normalization, sentence splitting, inline tags, pronunciation dictionary), the audio cache key, the mixer (packages/audio_mix), timeline.json or encoders; use for any wrong reading, missing or duplicated sentence, wrong pause, loudness or timing bug.
---

# ls-audio-correctness

`AGENTS.md` and [project rules](../../../docs/agents/rules.md) apply.

Follow [the task playbook](../../../docs/agents/playbooks/audio-correctness.md). Read the one story file and the actual implementation before choosing tools or editing.

Load third-party skills (official `flutter-*` and `dart-*` included) only where the playbook or the skill table in `AGENTS.md` calls for them, and only the references the current step needs. Story AC and project rules override generic defaults. Report evidence and unavailable checks precisely; never claim an unrun device or store test passed.
