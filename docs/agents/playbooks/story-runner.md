# Resumable story runner

Day-to-day flow lives in [orchestrator](orchestrator.md): the invoking session
orchestrates, `story-worker` implements, `story-reviewer` reviews. This file is
the reference for recovery, leases and gates; open it when a state, PR or gate
result is unexpected, not on every run.

`run-story-next` delivers one task for **development merge** by the user.
Explicit `run-story-auto` authorizes normal guarded development merges and the
next implementation task in configured release scope. Neither runner authorizes
release/store submission, spend, branch bypass or weakening functional AC.

Read the [two-gate evidence contract](evidence-contract.md) and machine policy in
`config/agents/workflow.json`. Development readiness and release verification are
separate computed decisions. Full DoD/physical-device evidence still controls
release. Missing mandatory development runtime or failed tests still block merge.

## Recover before selecting work

`AGENTS.md` is already in context; do not re-read it. Use `--brief` output.
Inspect status (including new files/unpushed commits), remotes, worktrees, feature
branches and open PRs. Preserve useful/unrelated work; one writer per branch.

1. `python3 scripts/agents/workflow.py status` reads remote control state on
   `automation/ls-state`; never merge that branch into main.
2. A new session uses `new-owner`. Reuse ignored `.agents/workflow-owner.local.json`
   only when its session/run matches. Do not copy another live owner's ID.
3. An unexpired lease blocks a competing session. Expiry is eligibility for
   recovery, not proof another Codex thread died. Inspect tracked PR, commits,
   checks and local diff; do not pretend to enumerate other sessions or recover
   lost unpushed files. Do not skip the active task.
4. `claim --mode next|auto --owner OWNER` uses conditional Contents updates with
   expected blob SHA. On conflict re-read/re-evaluate, never force/overwrite.
   First claim creates the separate control branch from main if needed.
5. Resume recorded branch/PR before selecting anything new. Closed unmerged PRs
   require investigation. A confirmed merged PR is reconciled into the durable
   task ledger before the next selection. If state is missing but a branch/PR
   exists, recover its actual task/branch/head rather than duplicate work. Legacy
   branch names require deliberate guarded reconciliation; competing ambiguous
   runs need a real ownership decision.

Select the first unchecked backlog task in scope **excluding ledger entries whose
implementation is confirmed merged**. Do not skip dependencies/manual milestones.
`[x]` remains full release DoD, not development merge. Missing configured section
is an error. The unbounded ledger retains outstanding release checks even when
activity history is trimmed. On implementation scope completion report release
blockers separately; never call that release-ready by inference.

A same-thread `continue` restores task, mode and scope. A fresh explicit runner
invocation selects next/auto mode; it does not steal a live lease. No duplicate
task, implicit scope expansion or background daemon. New-thread auto needs an
explicit invocation. Setup alone does not start backlog work.

## Nine steps

| Step | Phase | Evidence/result |
| --- | --- | --- |
| | | Steps 1 and 9: orchestrator. Steps 2–6 and 8: `story-worker`. Step 7: `story-reviewer`. |
| 1 | scope | Exact checkbox/AC subset, dependencies, full release DoD and live diff scope |
| 2 | baseline | Existing implementation/tests, failing baseline and relevant domain guidance |
| 3 | plan | Complete AC → check → platform → development/release mapping; policy classifies every path |
| 4 | tests | AC-derived tests; failing TextPrep/audio/regression examples first |
| 5 | implement | Small changes, useful WIP pushes and early Draft PR, recovery notes |
| 6 | verify | Real commands/results on final head; native build/runtime and assertion-bearing integration tests where required |
| 7 | review | Independent review when available/authorized; fix substantive findings and rerun affected checks |
| 8 | deliver | Accurate implementation/release notes, pushed commits, complete PR evidence |
| 9 | ci/ready | Fresh development gate, CI/reviews/mergeability/ownership; next hands off, auto merges only eligible head |

Follow [story delivery](story-delivery.md). No routine plan approval. At plan time
explicitly identify allowable release deferrals and development blockers. Never
convert a failed functional test to deferred. At verify time repair local ADB,
emulator, installed debug app/build and integration-test configuration where allowed;
run reusable repository flows with real AC assertions. Startup/screenshot smoke
is only startup evidence. Detailed metadata/status requirements and native/platform
rules are in the evidence contract. A host widget test or desktop run is not a native build/runtime.

App scaffolding belongs to the first checkbox. Preserve docs/design/agent files;
development merge requires the applicable native build/runtime (including iOS
when native iOS/config/dependencies change). Physical-device checks can wait only
where the policy permits. Full story/release DoD remains pending in that case.

## Checkpoints and leases

Lease is 30 minutes. Every checkpoint renews it; run `heartbeat` before any command that may take over five minutes and when a subagent hands back.
`guard --owner OWNER` immediately precedes feature pushes, PR mutations and merge;
check again after long tests. An expired/replaced owner stops writing and reads
state before reclaiming. These cooperative guards do not replace GitHub access
controls or authorize changing another owner's work.

Use `checkpoint --owner OWNER --patch PATH` after meaningful changes, with patches
under ignored `.agents/workflow-cache/`. Record task, branch, base/head, PR, phase,
plan, actual results, next action, development blockers and structured release
validation. Do not save secrets or chain-of-thought. Push useful WIP; local dirty
changes are recoverable only if the checkout remains. Store durable evidence on
control state/PR/CI; label local-only artifacts accurately.

Final evidence uses `evidence_version: 2`, `plan`, `verification`, `review` and an
empty development `pending` list. Review carries head_sha, passed status, kind
self/independent and blocking_findings. The helper rejects legacy/missing/incomplete
metadata, unclassified paths, unsupported deferrals and stale head/review. Examples
and release update/migration commands: [evidence contract](evidence-contract.md).
`definition_of_done` is compatibility metadata, never the sole merge/release gate.

Run checks/review after the last source/docs commit. Subsequent source changes
invalidate plan/results/review. Evidence belongs on control state/PR, avoiding a
self-referential SHA commit loop. Never tick backlog DoD while release checks wait.
Planned stops checkpoint `paused`, `blocked` or `awaiting_merge` with `--release`;
keep the task active until GitHub confirms merge.

## Review and development merge gate

Independent review means the `story-reviewer` subagent of the current client
(Claude Code `.claude/agents/`, Codex `.codex/agents/`, Antigravity `.agents/agents/`; same instructions,
read-only) or a separate session; record review `kind: independent`. When
neither ran, record `kind: self`.

Review actual AC and complete base-to-head diff. Findings identify file/line,
trigger and impact. Fix and rerun affected checks, at most configured review-fix
rounds (default three); unresolved substantive findings block development merge.
Label self-review honestly and never manufacture the author's GitHub approval.

`workflow.py gate` fetches live repo/base/branch/head, complete PR file list,
manifest presence, mergeability, current main, CI/statuses, required reviews and
all unresolved threads. Snapshot older than five minutes is invalid. Unknown
facts fail closed. Every observed CI result must pass; required `verify` and,
when a manifest exists at head, real app `app-checks` remain mandatory. Native
runtime requirements come from policy, not the smallest evidence list that passes.
GitHub approvals/protections remain required; agent review is not a substitute.

- Next: after development gate passes, report **ready for development merge**,
  head/checks/review and remaining release deferrals. Ready transition is allowed
  only after local development evidence passes; fresh live gate still applies.
  Save `awaiting_merge --release`. Never merge, enable deferred auto-merge or start
  a second task, even if CI later passes.
- Auto: `merge --owner OWNER` renews lease, fetches live facts, rechecks ownership,
  pins expected head SHA and requests a normal squash merge. Never admin bypass,
  force merge, suppress failed checks or enable unverified delayed auto-merge.
  Confirm PR `merged: true`; uncertain/time-out mutations require inspecting actual
  effects before retrying. Persist full task/release ledger, then refresh main and
  remote backlog and claim next eligible implementation task.
- Stop for mandatory development runtime, unknown scope, account/permission/product
  decisions, unresolved CI/review or competing leases. Report what blocks merge,
  what is legitimately deferred to release, remedies attempted and exact next action.
  Do not busy-loop for a human. No release while release gate fails.

## GitHub access

The helper uses authenticated `gh api`; `gh auth status` must succeed for the
repo. Without `gh` (for example Codex web), follow [GitHub bridge](github-bridge.md).
Never print or commit tokens.

## Platform selection

`flatform` and its deferral rules are defined once, in the
[evidence contract](evidence-contract.md#platform-development-policy-user-update-12112026).
