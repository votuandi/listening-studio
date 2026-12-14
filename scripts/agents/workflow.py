#!/usr/bin/env python3
"""Durable story checkpoints and fail-closed merge gates. No model calls."""
import argparse
import base64
import copy
import hashlib
import json
import re
import subprocess
import sys
import time
import uuid
from pathlib import Path
from urllib.parse import quote

from evidence import evidence_gate, scopes_for
import evidence_tools

ROOT = Path(__file__).resolve().parents[2]
PHASES = {"scope", "baseline", "plan", "tests", "implement", "verify", "review", "deliver", "ci", "ready", "blocked", "paused", "awaiting_merge"}
PATCH_FIELDS = {"flatform", "phase", "head_sha", "pr_number", "required_evidence", "verification", "review", "definition_of_done", "pending", "next_action", "summary", "session_ref", "artifacts", "evidence_version", "plan", "unresolved_failures"}


class WorkflowError(Exception):
    pass


class ApiError(WorkflowError):
    def __init__(self, status, message):
        self.status = status
        super().__init__(f"GitHub HTTP {status}: {message}")


class BridgePending(WorkflowError):
    pass


def dump(value):
    return json.dumps(value, ensure_ascii=False, indent=2) + "\n"


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


class GitHub:
    """REST/GraphQL through authenticated gh or a connector request/response bridge."""
    def __init__(self, bridge=None):
        self.bridge = Path(bridge) if bridge else None
        self.sequence = 0
        self.context = None
        if self.bridge:
            self.bridge.mkdir(parents=True, exist_ok=True)
            context_path = self.bridge / "operation.json"
            if not context_path.exists():
                context_path.write_text(dump({"started_at": time.time(), "run_id": str(uuid.uuid4()),
                                              "arguments": sys.argv[1:]}), encoding="utf-8", newline="\n")
            self.context = read_json(context_path)
            if self.context["arguments"] != sys.argv[1:]:
                raise WorkflowError("Use a fresh bridge directory for each operation")

    def check_bridge_age(self):
        if self.context and not 0 <= time.time() - self.context["started_at"] < 300:
            raise WorkflowError("Bridge operation expired after five minutes; inspect remote effects and start a fresh operation")

    def request(self, method, endpoint, body=None):
        if self.bridge:
            self.check_bridge_age()
            self.sequence += 1
            request = {"method": method, "endpoint": endpoint, "body": body}
            fingerprint = hashlib.sha256(dump(request).encode()).hexdigest()
            prefix = self.bridge / f"{self.sequence:04d}"
            request_path = prefix.with_name(prefix.name + "-request.json")
            response_path = prefix.with_name(prefix.name + "-response.json")
            if request_path.exists() and read_json(request_path) != request:
                raise WorkflowError("Bridge replay differs: start a fresh bridge directory for this operation")
            request_path.write_text(dump(request), encoding="utf-8", newline="\n")
            if not response_path.exists():
                raise BridgePending(dump({"status": "connector_request", "request": request,
                                          "request_sha256": fingerprint, "response_path": str(response_path)}))
            response = read_json(response_path)
            if response.get("request_sha256") != fingerprint:
                raise WorkflowError("Bridge response does not match request fingerprint")
            if response["status"] >= 400:
                raise ApiError(response["status"], response.get("body", {}).get("message", "request failed"))
            return response.get("body")
        command = ["gh", "api", "--method", method, endpoint]
        if body is not None:
            command += ["--input", "-"]
        try:
            result = subprocess.run(command, input=dump(body) if body is not None else None,
                                    text=True, capture_output=True, timeout=45)
        except subprocess.TimeoutExpired as error:
            raise WorkflowError("GitHub request timed out; inspect remote effects before retrying a mutation") from error
        if result.returncode:
            match = re.search(r"HTTP (\d+)", result.stderr)
            # Do not print credential-bearing command environments or raw headers.
            raise ApiError(int(match.group(1)) if match else 0, "request failed; check gh authentication/access")
        return json.loads(result.stdout) if result.stdout.strip() else None

    def pages(self, endpoint, key=None):
        result = []
        page = 1
        while True:
            value = self.request("GET", endpoint + ("&" if "?" in endpoint else "?") + f"per_page=100&page={page}")
            rows = value[key] if key else value
            result.extend(rows)
            if len(rows) < 100:
                return result
            page += 1


def backlog_tasks(text):
    """Stable per-checkbox identity: split US-05 items must never collapse together."""
    tasks = []
    section = ""
    release = ""
    for line_number, line in enumerate(text.splitlines(), 1):
        if line.startswith("## "):
            release = line[3:].split("(")[0].split(",")[0].strip()
        if line.startswith("#"):
            section = line.lstrip("# ")
        match = re.match(r"\s*- \[([ xX])\]\s+(.+)", line)
        if not match:
            continue
        title = re.sub(r"\s+", " ", match[2].strip())
        digest = hashlib.sha256(title.encode()).hexdigest()[:10]
        story = re.search(r"US-\d+", title)
        tasks.append({"id": f"{story[0].lower() if story else 'task'}-{digest}", "title": title,
                      "section": section, "release": release, "line": line_number, "done": match[1].lower() == "x"})
    return tasks


def assert_owner(active, owner, now):
    lease = active.get("lease") if active else None
    if not lease or lease["owner"] != owner or lease["expires_at"] <= now:
        raise WorkflowError("No current lease for this owner; inspect and claim before writing")


def merge_gate(active, snapshot, config, now=None):
    """Every unknown/missing mandatory fact blocks readiness; inputs are evidence, not proof of test execution."""
    now = time.time() if now is None else now
    active = active or {}
    reasons = []
    def require(condition, message):
        if not condition:
            reasons.append(message)
    pr = snapshot.get("pr", {})
    head = pr.get("head_sha")
    require(snapshot.get("repository") == config["repository"], "wrong repository")
    require(isinstance(snapshot.get("observed_at"), (int, float)) and 0 <= now - snapshot.get("observed_at", 0) <= config["snapshot_max_age_seconds"], "missing or stale GitHub snapshot")
    require(bool(active) and active.get("pr_number") == pr.get("number"), "wrong PR")
    require(pr.get("state") == "open" and pr.get("merged") is False and pr.get("draft") is False, "PR is not an open ready PR")
    require(pr.get("base_branch") == config["base_branch"], "wrong base branch")
    require(pr.get("head_repository") == config["repository"], "unexpected head repository")
    require(bool(head) and active.get("head_sha") == head and active.get("branch") == pr.get("head_branch"), "checkpoint does not match live PR head/branch")
    require(pr.get("mergeable") is True and pr.get("mergeable_state") == "clean", "GitHub mergeability is not clean")
    require(bool(snapshot.get("base_sha")) and snapshot.get("merge_base_sha") == snapshot.get("base_sha"), "branch must include latest main")
    require(snapshot.get("review_decision") in ("APPROVED", "NO_REVIEW_REQUIRED"), "required review is missing, unknown or requests changes")
    require(snapshot.get("review_blockers") == [], "review requests changes or review history is unknown")
    require(snapshot.get("unresolved_threads") == 0, "review threads unresolved or unknown")
    checks = snapshot.get("checks", [])
    require(bool(checks), "no CI checks observed")
    require(all(c.get("head_sha") == head and c.get("status") == "completed" and c.get("conclusion") in config["successful_ci_conclusions"] for c in checks), "CI is pending, failed, skipped, unknown or for another head")
    names = {c.get("name") for c in checks}
    require(set(config["required_ci_checks"]).issubset(names), "configured CI checks missing")
    review = active.get("review", {})
    require(review.get("head_sha") == head and review.get("status") == "passed" and review.get("kind") in ("independent", "self") and review.get("blocking_findings") == [], "agent review missing, stale or has blocking findings")
    require(isinstance(snapshot.get("manifest_present"), bool), "app CI applicability unknown")
    if snapshot.get("manifest_present"):
        require(set(config['app_ci_checks']).issubset(names), "app CI checks missing")
    paths = snapshot.get('changed_files')
    require(isinstance(paths, list) and bool(paths), 'live diff scope missing')
    development = evidence_gate(active, config, now, paths=paths or [])
    reasons.extend(development['reasons'])
    require(active.get('pending') == [], 'development blockers remain')

    return {"ready": not reasons, "reasons": reasons, "head_sha": head, "pr_number": pr.get("number")}


def update_evidence(active, patch, config, now):
    failures = set(active.get('unresolved_failures', []))
    incoming = patch.get('verification', {}).get('checks', [])
    for check in incoming:
        cid, status = check.get('id'), check.get('status')
        if cid in failures and status in ('deferred', 'not_applicable'):
            raise WorkflowError(f'{cid}: failed check needs a valid passing rerun, not deferral')
        if status == 'failed' and cid:
            failures.add(cid)
    result = {**copy.deepcopy(active), **copy.deepcopy(patch), 'unresolved_failures': []}
    # A bare status=passed is not a passing rerun. Validate the complete matrix,
    # including physical/native metadata, before clearing any remembered failure.
    if evidence_gate(result, config, now)['ready']:
        failures -= {c.get('id') for c in incoming if c.get('status') == 'passed'}
    result['unresolved_failures'] = sorted(failures)
    return result


def legacy_failures(record):
    return sorted(set(record.get('unresolved_failures', [])) | {
        str(c.get('id') or c.get('name')).lower()
        for c in record.get('verification', {}).get('checks', [])
        if c.get('status') == 'failed' and (c.get('id') or c.get('name'))})


def migrate_state(state):
    state = copy.deepcopy(state)
    if state.get('schema_version') == 1:
        state['schema_version'] = 2
        state['tasks'] = {}
        for record in state.get('history', []):
            record['unresolved_failures'] = legacy_failures(record)
            if record.get('phase') == 'merged':
                state['tasks'][record['task']['id']] = {
                    'implementation': 'merged', 'release_status': 'reassessment_required',
                    'checkpoint': record, 'merge_sha': record.get('merge_sha')}
        if state.get('active'):
            state['active']['unresolved_failures'] = legacy_failures(state['active'])
            state['active']['evidence_version'] = 1
            if state['active'].get('phase') in ('ready', 'awaiting_merge', 'ci'):
                state['active']['phase'] = 'verify'
            state['active']['definition_of_done'] = False
            state['active'].pop('review', None)
            state['active'].pop('verification', None)
    return state


def record_merge(state, active, pr):
    active = copy.deepcopy(active)
    live_head = pr.get('head', {}).get('sha')
    if not live_head or live_head != active.get('head_sha'):
        active['prior_head_sha'] = active.get('head_sha')
        active['head_sha'] = live_head
        active['evidence_version'] = 1
        for key in ['plan', 'verification', 'review']:
            active.pop(key, None)
        active['definition_of_done'] = False
    record = {**active, 'phase': 'merged', 'merge_sha': pr.get('merge_commit_sha'), 'lease': None}
    state['tasks'][active['task']['id']] = {
        'implementation': 'merged', 'release_status': 'unverified' if active.get('evidence_version') == 2 else 'reassessment_required',
        'checkpoint': record, 'merge_sha': pr.get('merge_commit_sha')}
    state['history'] = (state['history'] + [record])[-100:]
    state['active'] = None


def release_gate(state, config, now):
    reasons = []
    scope_ids = state.get('scope_tasks', {}).get(config['release_scope'])
    if not scope_ids:
        reasons.append('release scope inventory missing; reassess backlog')
    elif any(task_id not in state.get('tasks', {}) for task_id in scope_ids):
        reasons.append('release scope contains tasks without merged verification records')
    for task_id, record in state.get('tasks', {}).items():
        cp = record['checkpoint']
        if cp.get('task', {}).get('release') != config['release_scope']:
            continue
        result = evidence_gate(cp, config, now, release=True)
        reasons.extend(f'{task_id}: {reason}' for reason in result['reasons'])
    if state.get('active'):
        reasons.append('implementation task remains active')
    return {'ready': not reasons, 'reasons': reasons}


class Workflow:
    def __init__(self, api, config, clock=time.time, run_id=None):
        self.api, self.config, self.clock = api, config, clock
        self.run_id = run_id or str(uuid.uuid4())
        self.repo = "repos/" + config["repository"]

    def get_file(self, path, branch):
        value = self.api.request("GET", f"{self.repo}/contents/{path}?ref={quote(branch, safe='')}")
        if value.get("encoding") != "base64":
            # The contents API omits files over 1 MB (encoding "none"); the blob API serves up to 100 MB.
            value = {**self.api.request("GET", f"{self.repo}/git/blobs/{value['sha']}"), "sha": value["sha"]}
        return base64.b64decode(value["content"]).decode("utf-8"), value["sha"]

    def read(self):
        try:
            text, sha = self.get_file(self.config["state_path"], self.config["state_branch"])
            state = json.loads(text)
            if state.get("schema_version") not in (1, 2) or state.get("repository") != self.config["repository"]:
                raise WorkflowError("Unknown workflow state schema/repository")
            state = migrate_state(state)
            if not isinstance(state.get('tasks'), dict) or any(r.get('implementation') != 'merged' for r in state['tasks'].values()):
                raise WorkflowError('Invalid task ledger; do not guess implementation progress')
            return state, sha
        except ApiError as error:
            if error.status != 404:
                raise
            # Confirm repo access separately; a private-repo 404 is not empty state.
            self.api.request("GET", self.repo)
            return {"schema_version": 2, "repository": self.config["repository"], "generation": 0, "active": None, "history": [], "tasks": {}}, None

    def save(self, state, sha):
        body = {"message": "chore: checkpoint Listening Studio story workflow", "branch": self.config["state_branch"],
                "content": base64.b64encode(dump(state).encode()).decode()}
        if sha:
            body["sha"] = sha
        try:
            self.api.request("PUT", f"{self.repo}/contents/{self.config['state_path']}", body)
        except ApiError as error:
            if error.status in (409, 422):
                raise WorkflowError("Concurrent state update: refetch and re-evaluate; never overwrite blindly") from error
            raise

    def ensure_state_branch(self):
        branch = quote(self.config["state_branch"], safe="/")
        try:
            self.api.request("GET", f"{self.repo}/git/ref/heads/{branch}")
        except ApiError as error:
            if error.status != 404:
                raise
            base = self.api.request("GET", f"{self.repo}/git/ref/heads/{self.config['base_branch']}")
            try:
                self.api.request("POST", f"{self.repo}/git/refs", {"ref": "refs/heads/" + self.config["state_branch"], "sha": base["object"]["sha"]})
            except ApiError as race:
                if race.status != 422:
                    raise
                self.api.request("GET", f"{self.repo}/git/ref/heads/{branch}")

    def inspect(self):
        state, _ = self.read()
        active = state.get("active")
        lease = active.get("lease") if active else None
        return {"state": state, "ownership": "leased" if lease and lease["expires_at"] > self.clock() else "unclaimed_or_expired",
                "release_gate": release_gate(state, self.config, self.clock()),
                "note": "Lease expiry is a recovery candidate, not proof that another cloud session stopped."}

    def claim(self, mode, owner, session_ref="", flatform=None):
        if flatform is not None and flatform not in {"android", "ios", "both"}:
            raise WorkflowError("Invalid flatform")
        self.ensure_state_branch()
        state, sha = self.read()
        active = state.get("active")
        now = self.clock()
        validation = state.get('validation_lease')
        if validation and validation['expires_at'] > now:
            raise WorkflowError('Release validation lease active; finish/release it before implementation')
        if active:
            lease = active.get("lease")
            if lease and lease["expires_at"] > now and lease["owner"] != owner:
                raise WorkflowError("Another owner still holds the lease; do not start duplicate work")
            if active.get("pr_number"):
                pr = self.api.request("GET", f"{self.repo}/pulls/{active['pr_number']}")
                if pr.get("merged"):
                    record_merge(state, active, pr)
                    active = None
                elif pr.get("state") != "open":
                    raise WorkflowError("Tracked PR closed without merge; inspect before choosing another story")
        if not active:
            text, _ = self.get_file(self.config["backlog_path"], self.config["base_branch"])
            tasks = backlog_tasks(text)
            scope = self.config["release_scope"]
            if not any(t["release"] == scope for t in tasks):
                raise WorkflowError("Configured release scope absent from backlog; inspect instead of skipping tasks")
            state.setdefault('scope_tasks', {})[scope] = [t['id'] for t in tasks if t['release'] == scope]
            task = next((t for t in tasks if t["release"] == scope and not t["done"] and t["id"] not in state["tasks"]), None)
            if task is None:
                state["active"] = None
                state["generation"] += 1
                self.save(state, sha)
                return {"status": "scope_complete", "release_scope": scope, "release_gate": release_gate(state, self.config, now)}
            base = self.api.request("GET", f"{self.repo}/git/ref/heads/{self.config['base_branch']}")["object"]["sha"]
            active = {"run_id": self.run_id, "task": task, "base_sha": base,
                      "branch": self.config["branch_prefix"] + task["id"], "phase": "scope", "pr_number": None,
                      "head_sha": None, "evidence_version": 2, "pending": [], "definition_of_done": False}
        active["flatform"] = flatform or active.get("flatform", self.config.get("default_flatform", "android"))
        active["mode"] = mode
        active["session_ref"] = session_ref
        active["lease"] = {"owner": owner, "expires_at": now + self.config["lease_seconds"]}
        active["updated_at"] = now
        state["generation"] += 1
        state["active"] = active
        self.save(state, sha)
        return active

    def checkpoint(self, owner, patch, release=False):
        if "flatform" in patch and patch["flatform"] not in {"android", "ios", "both"}:
            raise WorkflowError("Invalid flatform")
        unknown = set(patch) - PATCH_FIELDS
        if unknown or ("phase" in patch and patch["phase"] not in PHASES):
            raise WorkflowError("Invalid checkpoint fields/phase")
        state, sha = self.read()
        active = state["active"]
        assert_owner(active, owner, self.clock())
        if patch.get("head_sha") and patch["head_sha"] != active.get("head_sha"):
            active.pop("review", None)
            active.pop("verification", None)
            active["definition_of_done"] = False
            active.pop("plan", None)
        if 'unresolved_failures' in patch:
            raise WorkflowError('Failure ledger is derived from actual check transitions')
        updated = update_evidence(active, patch, self.config, self.clock())
        active.clear()
        active.update(updated)
        active["updated_at"] = self.clock()
        active["lease"] = None if release else {"owner": owner, "expires_at": self.clock() + self.config["lease_seconds"]}
        state["generation"] += 1
        self.save(state, sha)
        return active

    def guard(self, owner):
        active = self.read()[0]["active"]
        assert_owner(active, owner, self.clock())
        return active

    def snapshot(self, number):
        pr = self.api.request("GET", f"{self.repo}/pulls/{number}")
        head = pr["head"]["sha"]
        base = self.api.request("GET", f"{self.repo}/git/ref/heads/{self.config['base_branch']}")["object"]["sha"]
        comparison = self.api.request("GET", f"{self.repo}/compare/{base}...{head}")
        runs = self.api.pages(f"{self.repo}/commits/{head}/check-runs", "check_runs")
        latest = {}
        for check in sorted(runs, key=lambda c: c["id"]):
            latest[(check["name"], check.get("app", {}).get("id"), check.get("check_suite", {}).get("id"))] = check
        checks = [{"name": c["name"], "head_sha": c["head_sha"], "status": c["status"], "conclusion": c.get("conclusion")} for c in latest.values()]
        statuses = self.api.pages(f"{self.repo}/commits/{head}/statuses")
        seen = set()
        for status in statuses:  # GitHub returns newest first.
            if status["context"] not in seen:
                seen.add(status["context"])
                checks.append({"name": status["context"], "head_sha": head,
                               "status": "completed" if status["state"] != "pending" else "pending", "conclusion": status["state"]})
        reviews = self.api.pages(f"{self.repo}/pulls/{number}/reviews")
        latest_reviews = {}
        for review in sorted(reviews, key=lambda r: r["id"]):
            if review["state"] in ("APPROVED", "CHANGES_REQUESTED", "DISMISSED"):
                latest_reviews[review["user"]["login"]] = review["state"]
        owner, repo = self.config["repository"].split("/")
        query = """query($owner:String!,$repo:String!,$number:Int!,$cursor:String){repository(owner:$owner,name:$repo){pullRequest(number:$number){reviewDecision reviewThreads(first:100,after:$cursor){nodes{isResolved}pageInfo{hasNextPage endCursor}}}}}"""
        cursor, unresolved, decision = None, 0, "UNKNOWN"
        while True:
            value = self.api.request("POST", "graphql", {"query": query, "variables": {"owner": owner, "repo": repo, "number": number, "cursor": cursor}})
            if value.get("errors"):
                raise WorkflowError("Cannot establish review state from GitHub GraphQL")
            review = value["data"]["repository"]["pullRequest"]
            decision = review["reviewDecision"] or "NO_REVIEW_REQUIRED"
            unresolved += sum(not t["isResolved"] for t in review["reviewThreads"]["nodes"])
            page = review["reviewThreads"]["pageInfo"]
            if not page["hasNextPage"]:
                break
            cursor = page["endCursor"]
        files = self.api.pages(f"{self.repo}/pulls/{number}/files")
        if pr.get('changed_files') != len(files):
            raise WorkflowError('Incomplete live PR diff; scope cannot be determined')
        try:
            self.get_file('pubspec.yaml', head)
            manifest_present = True
        except ApiError as error:
            if error.status != 404:
                raise
            manifest_present = False
        return {"repository": self.config["repository"], "observed_at": self.clock(), "base_sha": base,
                'changed_files': sorted({p for f in files for p in [f['filename'], f.get('previous_filename')] if p}),
                'manifest_present': manifest_present,
                "merge_base_sha": comparison["merge_base_commit"]["sha"], "checks": checks,
                "review_decision": decision, "unresolved_threads": unresolved,
                "review_blockers": [login for login, state in latest_reviews.items() if state == "CHANGES_REQUESTED"],
                "pr": {"number": number, "state": pr["state"], "draft": pr.get("draft"), "merged": pr.get("merged"),
                       "base_branch": pr["base"]["ref"], "head_branch": pr["head"]["ref"], "head_sha": head,
                       "head_repository": (pr["head"].get("repo") or {}).get("full_name"),
                       "mergeable": pr.get("mergeable"), "mergeable_state": pr.get("mergeable_state")}}

    def gate(self):
        active = self.read()[0]["active"]
        if not active or not active.get("pr_number"):
            raise WorkflowError("No active PR")
        return merge_gate(active, self.snapshot(active["pr_number"]), self.config, self.clock())

    def merge(self, owner):
        active = self.guard(owner)
        if active["mode"] != "auto":
            raise WorkflowError("run-story-next never authorizes automatic merge")
        # Bridge replays reads. Keep its whole five-minute lifetime inside the lease
        # observed at entry, so it cannot merge after an expired lease was reclaimed.
        if getattr(self.api, "context", None) and active["lease"]["expires_at"] <= self.clock() + 300:
            raise WorkflowError("Renew lease in a separate heartbeat operation before bridge merge")
        # Renew before network checks, then revalidate ownership just before merging.
        self.checkpoint(owner, {})
        active = self.guard(owner)
        snapshot = self.snapshot(active["pr_number"])
        gate = merge_gate(active, snapshot, self.config, self.clock())
        if not gate["ready"]:
            return gate
        current = self.guard(owner)
        if current != active:
            raise WorkflowError("Checkpoint changed during merge checks; re-evaluate")
        result = self.api.request("PUT", f"{self.repo}/pulls/{active['pr_number']}/merge",
                                  {"sha": gate["head_sha"], "merge_method": self.config["merge_method"]})
        live = self.api.request("GET", f"{self.repo}/pulls/{active['pr_number']}")
        if result.get("merged") is not True or live.get("merged") is not True:
            return {"ready": False, "reasons": ["Merge not confirmed; do not advance backlog"], "result": result}
        return self.archive(owner)

    def archive(self, owner):
        state, sha = self.read()
        active = state["active"]
        assert_owner(active, owner, self.clock())
        pr = self.api.request("GET", f"{self.repo}/pulls/{active['pr_number']}")
        if pr.get("merged") is not True:
            raise WorkflowError("Cannot archive an unmerged PR")
        record_merge(state, active, pr)
        state["generation"] += 1
        self.save(state, sha)
        return {"status": "merged", "pr_number": active["pr_number"], "merge_sha": pr.get("merge_commit_sha")}


    def claim_validation(self, owner):
        state, sha = self.read()
        now = self.clock()
        leases = [state.get('validation_lease'), (state.get('active') or {}).get('lease')]
        if any(l and l['expires_at'] > now and l['owner'] != owner for l in leases):
            raise WorkflowError('Another owner holds an active lease')
        state['validation_lease'] = {'owner': owner, 'expires_at': now + self.config['lease_seconds']}
        state['generation'] += 1
        self.save(state, sha)
        return state['validation_lease']

    def release_checkpoint(self, owner, task_id, patch, release=False, reassess=False):
        state, sha = self.read()
        assert_owner({'lease': state.get('validation_lease')}, owner, self.clock())
        record = state['tasks'][task_id]
        cp = copy.deepcopy(record['checkpoint'])
        allowed = {'verification', 'summary', 'artifacts'}
        if reassess:
            if cp.get('evidence_version') == 2:
                raise WorkflowError('Only legacy records may be reassessed')
            pr = self.api.request('GET', f"{self.repo}/pulls/{cp['pr_number']}")
            if pr.get('merged') is not True or patch.get('head_sha') != pr.get('head', {}).get('sha'):
                raise WorkflowError('Legacy reassessment must match confirmed merged PR head')
            files = self.api.pages(f"{self.repo}/pulls/{cp['pr_number']}/files")
            paths = {p for f in files for p in [f['filename'], f.get('previous_filename')] if p}
            if pr.get('changed_files') != len(files) or set(patch.get('plan', {}).get('changed_files', [])) != paths:
                raise WorkflowError('Legacy reassessment requires complete live diff scope')
            if patch.get('evidence_version') != 2:
                raise WorkflowError('Legacy reassessment requires evidence version 2')
            cp['head_sha'] = pr['head']['sha']
            allowed |= {'head_sha', 'evidence_version', 'plan'}
        if set(patch) - allowed:
            raise WorkflowError('Release validation cannot rewrite immutable merged scope/head/plan')
        if patch.get('verification', {}).get('head_sha', cp.get('head_sha')) != cp.get('head_sha'):
            raise WorkflowError('Release evidence must target the recorded change head')
        cp = update_evidence(cp, patch, self.config, self.clock())
        result = evidence_gate(cp, self.config, self.clock(), release=True)
        record['checkpoint'] = cp
        record['release_status'] = 'verified' if result['ready'] else 'unverified'
        state['validation_lease'] = None if release else {'owner': owner, 'expires_at': self.clock() + self.config['lease_seconds']}
        state['generation'] += 1
        self.save(state, sha)
        return result


def ios_regression_queue(records, config, now):
    queue = []
    policy = config['evidence_policy']
    for cp in records:
        plan = cp.get('plan', {})
        scopes, unknown = scopes_for(plan.get('changed_files', []), policy)
        required = set().union(*(set(policy['scopes'][s]['checks']) for s in scopes))
        required_ios = {cid for cid in required if policy['checks'][cid]['platform'] == 'ios'}
        mapped = {m['id'] for m in plan.get('checks', []) if m.get('platform') == 'ios'}
        invalid = (cp.get('evidence_version') != 2 or plan.get('policy_version') != policy['version'] or
                   not plan.get('changed_files') or bool(unknown) or not required_ios.issubset(mapped) or
                   set(plan.get('scopes', [])) != scopes or not cp.get('head_sha'))
        results = {c['id']: c for c in cp.get('verification', {}).get('checks', [])}
        reasons = evidence_gate(cp, config, now, release=True)['reasons']
        missing = sorted(cid for cid in mapped | required_ios
                         if results.get(cid, {}).get('status') != 'passed' or
                         results.get(cid, {}).get('tested_head_sha') != cp.get('head_sha') or
                         cp.get('verification', {}).get('head_sha') != cp.get('head_sha') or
                         any(reason.startswith(cid + ':') for reason in reasons))
        if missing or invalid:
            queue.append({'task': cp['task'], 'head_sha': cp.get('head_sha'),
                          'pr_number': cp.get('pr_number'), 'checks': missing,
                          'reassessment_required': invalid})
    return queue


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", default=str(ROOT / "config/agents/workflow.json"))
    parser.add_argument("--bridge-dir", help="Fresh ignored directory for one connector-backed operation; replay only that exact operation")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("status")
    sub.add_parser("ios-regression-status")
    sub.add_parser("new-owner")
    task = sub.add_parser("tasks"); task.add_argument("--backlog", default=str(ROOT / "docs/backlog.md"))
    claim = sub.add_parser("claim"); claim.add_argument("--flatform", choices=["android", "ios", "both"], default=None); claim.add_argument("--mode", choices=["next", "auto"], required=True); claim.add_argument("--owner", required=True); claim.add_argument("--session-ref", default="")
    for name in ("heartbeat", "guard", "merge", "archive"):
        sub.add_parser(name).add_argument("--owner", required=True)
    checkpoint = sub.add_parser("checkpoint"); checkpoint.add_argument("--owner", required=True); checkpoint.add_argument("--patch", required=True); checkpoint.add_argument("--release", action="store_true")
    sub.add_parser("gate")
    sub.add_parser("release-status")
    sub.add_parser("claim-validation").add_argument("--owner", required=True)
    validation = sub.add_parser("release-checkpoint")
    validation.add_argument("--owner", required=True)
    validation.add_argument("--task", required=True)
    validation.add_argument("--patch", required=True)
    validation.add_argument("--release", action="store_true")
    validation.add_argument("--reassess-legacy", action="store_true")
    # Offline evidence helpers: no GitHub access, small output.
    plan = sub.add_parser("plan", help="Classify base...HEAD and write the policy-required plan and seeded deferrals")
    plan.add_argument("--base", required=True); plan.add_argument("--story", required=True, help="e.g. US-03, or S0-4 for a task without a story file")
    plan.add_argument("--ac", default="", help="AC in this task, e.g. 1,2,4,9 or S0-4-AC1,S0-4-AC2 (default: all; one AC without a story file)")
    plan.add_argument("--flatform", choices=["android", "ios", "both"], default=None)
    plan.add_argument("--missing-ios-host", action="store_true")
    plan.add_argument("--dir", required=True, help="Ignored folder, e.g. .agents/workflow-cache/TASK")
    run = sub.add_parser("run-check", help="Run one check, keep the full log on disk, record one result")
    run.add_argument("--id", required=True); run.add_argument("--cmd", required=True); run.add_argument("--dir", required=True)
    run.add_argument("--device", default="host"); run.add_argument("--build"); run.add_argument("--build-kind", choices=["development", "release"])
    run.add_argument("--runtime", action="store_true"); run.add_argument("--device-kind", choices=["emulator", "physical"])
    run.add_argument("--artifact", action="append", default=[])
    patch = sub.add_parser("evidence-patch", help="Merge plan + results, validate locally, write a checkpoint patch")
    patch.add_argument("--dir", required=True); patch.add_argument("--phase", choices=sorted(PHASES), default="verify")
    patch.add_argument("--pending", action="append", default=[], help="Development blocker; repeat for each")
    for name in ("status", "claim", "heartbeat", "checkpoint", "guard"):
        sub.choices[name].add_argument("--brief", action="store_true", help="Compact output for orchestrators")
    args = parser.parse_args()
    if args.command == "new-owner":
        print(str(uuid.uuid4())); return
    if args.command == "tasks":
        print(dump(backlog_tasks(Path(args.backlog).read_text(encoding="utf-8")))); return
    if args.command in ("plan", "run-check", "evidence-patch"):
        offline(args); return
    api = GitHub(args.bridge_dir)
    # A connector-backed command restarts several times. Clock/UUID must be stable
    # for conditional PUT bodies to replay exactly; each operation expires in 5m.
    clock = (lambda: api.context["started_at"]) if api.context else time.time
    workflow = Workflow(api, read_json(args.config), clock, api.context["run_id"] if api.context else None)
    if args.command == "status": result = workflow.inspect()
    elif args.command == "ios-regression-status":
        state = workflow.read()[0]
        records = [r['checkpoint'] for r in state['tasks'].values()]
        if state.get('active'):
            records.append(state['active'])
        result = ios_regression_queue(records, workflow.config, clock())
    elif args.command == "claim": result = workflow.claim(args.mode, args.owner, args.session_ref, args.flatform)
    elif args.command == "heartbeat": result = workflow.checkpoint(args.owner, {})
    elif args.command == "checkpoint": result = workflow.checkpoint(args.owner, read_json(args.patch), args.release)
    elif args.command == "guard": result = workflow.guard(args.owner)
    elif args.command == "gate": result = workflow.gate()
    elif args.command == "release-status":
        state = workflow.read()[0]
        result = {'tasks': state['tasks'], 'gate': release_gate(state, workflow.config, clock())}
    elif args.command == "claim-validation": result = workflow.claim_validation(args.owner)
    elif args.command == "release-checkpoint": result = workflow.release_checkpoint(args.owner, args.task, read_json(args.patch), args.release, args.reassess_legacy)
    elif args.command == "merge": result = workflow.merge(args.owner)
    else: result = workflow.archive(args.owner)
    print(dump(evidence_tools.brief(result, clock()) if getattr(args, "brief", False) else result))


def offline(args):
    config = read_json(args.config)
    folder = Path(args.dir)
    if args.command == "plan":
        numbers = evidence_tools.parse_ac(args.story, args.ac)
        result = evidence_tools.plan_skeleton(ROOT, config, args.base, args.story,
                                              args.flatform or config.get("default_flatform", "android"),
                                              numbers, args.missing_ios_host)
        folder.mkdir(parents=True, exist_ok=True)
        previous = folder / "verification.json"
        verification, kept = evidence_tools.replan_verification(
            read_json(previous) if previous.exists() else None, result["verification"],
            {c["id"] for c in result["patch"]["plan"]["checks"]})
        (folder / "plan.json").write_text(dump(result["patch"]), encoding="utf-8")
        previous.write_text(dump(verification), encoding="utf-8")
        print(dump({"plan": str(folder / "plan.json"), "scopes": result["patch"]["plan"]["scopes"],
                    "ac_ids": result["patch"]["plan"]["ac_ids"],
                    "run": [cid for cid in result["run"] if cid not in
                            {c["id"] for c in verification["checks"] if c["status"] == "passed"}],
                    "kept_results": kept,
                    "deferred": [c["id"] for c in verification["checks"] if c["status"] == "deferred"],
                    "map_ac_by_hand": result["map_ac_by_hand"]}))
    elif args.command == "run-check":
        status, summary = evidence_tools.run_check(ROOT, config, folder / "verification.json", args.id, args.cmd,
                                                   ROOT / ".agents/evidence/logs", args.device, args.build,
                                                   args.build_kind, args.runtime, args.device_kind, args.artifact)
        print(summary)
        if status != "passed":
            raise SystemExit(2)
    else:
        plan_patch = read_json(folder / "plan.json")
        verification = read_json(folder / "verification.json")
        patch = evidence_tools.evidence_patch(plan_patch, verification, {"phase": args.phase, "pending": args.pending})
        result = evidence_gate(patch, config, time.time())
        if args.pending:
            result["reasons"].append("development blockers recorded in pending")
            result["ready"] = False
        (folder / "patch.json").write_text(dump(patch), encoding="utf-8")
        print(dump({"patch": str(folder / "patch.json"), "locally_ready": result["ready"], "reasons": result["reasons"]}))


if __name__ == "__main__":
    try:
        main()
    except BridgePending as error:
        print(str(error)); raise SystemExit(75)
    except (WorkflowError, OSError, ValueError, KeyError, TypeError) as error:
        print(str(error), file=sys.stderr); raise SystemExit(1)
