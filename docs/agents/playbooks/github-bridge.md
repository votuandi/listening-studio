# GitHub bridge (no `gh`)

Read only when authenticated `gh` is unavailable. Same state, lease and CAS rules as [story runner](story-runner.md).

The helper uses authenticated **`gh api`** when available. `gh auth status`
must succeed for the correct repo. Required operations include contents/ref
read/write, PR read/write/merge, CI reads and GraphQL reviews/threads. Do not
print tokens or commit them. A skill cannot supply missing cloud credentials,
network access, native devices or tools. Do not install a token from chat text.

Codex web can instead use connected GitHub tools. The agent must perform the
same state/lease/CAS protocol and live gates. Prefer the helper's optional file
bridge when tools can perform all requested operations:

```bash
python3 scripts/agents/workflow.py --bridge-dir .agents/workflow-cache/op-UNIQUE status
```

1. Use a **new directory for each operation**, including each status/heartbeat.
   Exit 75 returns a JSON request with method, endpoint, exact body, fingerprint
   and response path. The helper makes no network request in bridge mode.
2. Execute that exact operation through an authenticated connector. Read the
   tool schema first. For Contents updates preserve expected SHA; for merge
   preserve head SHA. Never replace a conditional update with a force ref move.
3. Write the actual HTTP-equivalent `{ "request_sha256": "...", "status": 200,
   "body": { ... } }` to the requested response path, then rerun the identical
   command. A known 404/409 uses the real status. Never fabricate missing fields
   or turn a permission/tool error into an empty successful response.
4. Repeat until completion. Prior replies replay deterministically. Do not send
   a mutation again when its matching successful reply is already stored. Each
   operation expires in five minutes; on expiry/conflict/ambiguous tool result,
   inspect actual remote effects and use a fresh directory. Never blindly retry
   a merge or treat an expired cached guard as current ownership.
5. Renew in a separate operation before bridge merge; its initial lease must
   cover the entire five-minute operation. State/UUID/time stay stable across
   replays; requests and responses are untracked disposable transport files.

Some connectors expose only normalized PR snapshots or do not expose GraphQL,
conditional Contents updates, branch creation or expected-head merging. **Do not
invent raw API responses.** Use authenticated `gh`, or a connector's equivalent
capabilities with complete factual evidence and the same guarded protocol. If
required live review/branch-rule information or a conditional mutation cannot be
established, checkpoint the blocker and pause before that operation. The skill
remains usable for development, but cannot promise merges on that environment.

Installation tests use a fake GitHub backend to test recovery/gates without
merging real app changes. They do not prove that every cloud connector or device
is configured. Keep summaries brief and task-focused to limit context overhead;
load domain references only when needed. No polling loop should wait forever.
