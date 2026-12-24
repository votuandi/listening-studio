"""Machine-readable scope policy and two evidence gates; no network or model calls."""
import fnmatch
import math

STATUSES = {'passed', 'failed', 'blocked', 'deferred', 'not_applicable'}


def scopes_for(paths, policy):
    scopes, unknown = set(), []
    for path in paths:
        matches = {rule['scope'] for rule in policy['paths']
                   if any(fnmatch.fnmatchcase(path, pattern) for pattern in rule['patterns'])}
        if not matches:
            unknown.append(path)
        scopes.update(matches)
    return scopes, unknown


def owner_debt(spec, result, plan):
    """A development check deferred by a recorded owner decision, only for the stories it names."""
    owner = spec.get('owner_deferral')
    ac_ids = plan.get('ac_ids') or []
    return (isinstance(owner, dict) and result.get('defer_reason') == 'owner_decision' and
            bool(owner.get('decision_ref')) and result.get('decision_ref') == owner['decision_ref'] and
            bool(ac_ids) and all(isinstance(ac, str) and any(ac.startswith(story + '-AC') for story in owner.get('stories', []))
                                 for ac in ac_ids))


def evidence_gate(active, config, now, release=False, paths=None):
    policy = config['evidence_policy']
    reasons = []
    flatform = active.get('flatform', config.get('default_flatform', 'both'))
    selected = {'android', 'ios'} if flatform == 'both' else {flatform}
    def require(ok, message):
        if not ok:
            reasons.append(message)
    require(flatform in {'android', 'ios', 'both'}, 'invalid flatform')
    plan = active.get('plan', {})
    head = active.get('head_sha')
    require(active.get('evidence_version') == 2, 'legacy evidence requires reassessment')
    require(plan.get('policy_version') == policy['version'], 'evidence policy changed; reassess plan')
    planned_paths = plan.get('changed_files', [])
    require(isinstance(planned_paths, list) and bool(planned_paths) and all(isinstance(p, str) for p in planned_paths), 'diff scope missing')
    planned_paths = planned_paths if isinstance(planned_paths, list) and all(isinstance(p, str) for p in planned_paths) else []
    if paths is not None:
        require(set(planned_paths) == set(paths), 'plan does not match live diff')
    scopes, unknown = scopes_for(planned_paths, policy)
    require(bool(scopes) and not unknown, 'unclassified diff paths: ' + ', '.join(unknown))
    require(set(plan.get('scopes', [])) == scopes, 'scope classification mismatch')
    required = set()
    for scope in scopes:
        required.update(policy['scopes'][scope]['checks'])
    mapping = plan.get('checks', [])
    require(isinstance(mapping, list) and bool(mapping), 'AC/check mapping missing')
    mapping = mapping if isinstance(mapping, list) else []
    ids = [m.get('id') for m in mapping if isinstance(m, dict)]
    require(len(ids) == len(mapping) and len(ids) == len(set(ids)), 'duplicate/invalid check mapping')
    require(required.issubset(set(ids)), 'mandatory policy checks missing')
    require(bool(plan.get('ac_ids')) and set(plan.get('ac_ids', [])).issubset(
        {ac for m in mapping for ac in m.get('ac_ids', [])}), 'AC coverage missing')
    verification = active.get('verification', {})
    require(bool(head) and verification.get('head_sha') == head, 'verification missing or stale')
    results = verification.get('checks', [])
    results = results if isinstance(results, list) else []
    result_ids = [c.get('id') for c in results if isinstance(c, dict)]
    require(len(result_ids) == len(results) and len(result_ids) == len(set(result_ids)), 'duplicate/invalid evidence')
    require(set(result_ids) == set(ids), 'evidence does not cover exact plan')
    for m in mapping:
        spec = policy['checks'].get(m.get('type'))
        cid = m.get('id', '?')
        require(bool(spec), f'{cid}: unknown check type')
        if not spec:
            continue
        require(m.get('gate') == spec['gate'] and m.get('platform') == spec['platform'], f'{cid}: gate/platform mismatch')
        if cid in required:
            require(m.get('type') == cid, f'{cid}: mandatory check type changed')
        require(bool(m.get('ac_ids')) and set(m.get('ac_ids', [])).issubset(set(plan.get('ac_ids', []))), f'{cid}: AC mapping missing')
        c = next((c for c in results if c.get('id') == cid), {})
        status = c.get('status')
        require(status in STATUSES, f'{cid}: unsupported status')
        require(c.get('tested_head_sha') == head, f'{cid}: stale tested head')
        require(c.get('platform') == m.get('platform'), f'{cid}: evidence platform mismatch')
        require(all(isinstance(c.get(k), str) and c[k].strip() for k in ['command', 'summary', 'os', 'device', 'build']), f'{cid}: evidence metadata missing')
        timestamp = c.get('timestamp')
        require(isinstance(timestamp, (int, float)) and not isinstance(timestamp, bool) and math.isfinite(timestamp) and 0 < timestamp <= now, f'{cid}: invalid evidence time')
        require(isinstance(c.get('artifacts'), list) and all(isinstance(a, str) and a for a in c.get('artifacts', [])), f'{cid}: artifact list missing')
        if status in ('failed', 'blocked'):
            reasons.append(f'{cid}: {status} blocks development/release')
        elif status == 'not_applicable':
            require(set(scopes).issubset(set(spec.get('na_scopes', []))), f'{cid}: not_applicable forbidden for scope')
            require(bool(c.get('ac_rationale')) and bool(c.get('diff_paths')) and set(c.get('diff_paths', [])).issubset(set(planned_paths)), f'{cid}: not_applicable needs AC/diff rationale')
        elif status == 'deferred':
            platform_debt = (spec['platform'] in {'android', 'ios'} and
                             ((spec['platform'] not in selected and c.get('defer_reason') == 'platform_not_selected') or
                              (spec['platform'] == 'ios' and c.get('defer_reason') == 'missing_ios_host')))
            normal_debt = spec['gate'] == 'release' and set(scopes).issubset(set(spec.get('defer_scopes', [])))
            require(platform_debt or normal_debt or owner_debt(spec, c, plan), f'{cid}: deferral forbidden')
            require(all(isinstance(c.get(k), str) and c[k].strip() for k in ['reason', 'method', 'completion_condition']), f'{cid}: incomplete deferral')
            require(c.get('deadline') == 'before_release', f'{cid}: deferral must expire before release')
            if release:
                reasons.append(f'{cid}: deferred release validation')
        elif status == 'passed':
            if spec.get('native'):
                require(c.get('build_kind') in (('development', 'release') if spec['gate'] == 'release' else ('development',)) and (not spec.get('runtime_required') or c.get('runtime') is True) and bool(c.get('artifacts')), f'{cid}: native build/runtime artifact required; JS bundle is insufficient')
            if spec.get('physical'):
                require(c.get('device_kind') == 'physical', f'{cid}: physical device required')
    require(not active.get('unresolved_failures'), 'unresolved failed checks cannot be deferred or omitted')
    return {'ready': not reasons, 'reasons': reasons}
