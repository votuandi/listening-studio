---
name: ls-purchase-validation
description: Implement, test or review Listening Studio in-app purchase, the entitlement layer, free-tier limits and restore flow, once the owner has chosen the pricing model (US-42).
---

# ls-purchase-validation

`AGENTS.md` and [project rules](../../../docs/agents/rules.md) apply.

Follow [the task playbook](../../../docs/agents/playbooks/purchases.md). Read the one story file and the actual implementation before choosing tools or editing.

Load third-party skills (official `flutter-*` and `dart-*` included) only where the playbook or the skill table in `AGENTS.md` calls for them, and only the references the current step needs. Story AC and project rules override generic defaults. Report evidence and unavailable checks precisely; never claim an unrun device or store test passed.
