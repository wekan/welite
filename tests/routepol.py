"""Inventory explicit HTTP registrations. Dynamic dispatch needs its own review."""
import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
ROUTE = re.compile(
    r"HTTPRouter\.RegisterRoute\(\s*'([^']+)'\s*,\s*rm(\w+)\s*,\s*@(\w+)"
    r"(?:\s*,\s*True)?\s*\);", re.I)


def registrations(source):
    result = {}
    for number, line in enumerate(source.splitlines(), 1):
        if not re.search(r'\bRegisterRoute\b', line, re.I):
            continue
        match = ROUTE.fullmatch(line.strip())
        if not match:
            raise ValueError(f'Update HTTP inventory parser for line {number}')
        path, method, handler = match.groups()
        key = method.upper() + ' ' + path
        if key in result:
            raise ValueError('Duplicate HTTP registration ' + key)
        result[key] = handler
    if not result:
        raise ValueError('Empty HTTP inventory')
    return result


def unique(pairs):
    if len(dict(pairs)) != len(pairs):
        raise ValueError('Duplicate policy key')
    return dict(pairs)


def requirements():
    policies = {}
    for filename in ('routes.json', 'admin.json', 'accounts.json', 'board-api.json', 'browser.json'):
        entries = json.loads((ROOT/'security'/filename).read_text(), object_pairs_hook=unique)
        for key, policy in entries.items():
            if key in policies:
                raise ValueError('Duplicate route policy ' + key)
            policies[key] = policy
    for filename in ('exports.json', 'attachments.json', 'imports.json'):
        groups = json.loads((ROOT/'security'/filename).read_text(), object_pairs_hook=unique)
        for handler, group in groups.items():
            if not group['routes']:
                raise ValueError('Empty group ' + handler)
            for key in group['routes']:
                if key in policies:
                    raise ValueError('Duplicate route policy ' + key)
                policies[key] = dict(handler=handler, operation=group['operation'], checks=group['checks'])
    return policies


def audit(routes, policies):
    for key, policy in policies.items():
        if key not in routes or routes[key] != policy['handler']:
            raise ValueError('Missing or changed handler for ' + key)
        checks = policy['checks']
        if not policy['operation'] or not isinstance(checks, list) or not checks or not all(
                isinstance(check, str) and check.strip() for check in checks):
            raise ValueError('Incomplete policy for ' + key)
    return sorted(routes.keys() - policies.keys())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--strict', action='store_true')
    parser.add_argument('--pending', action='store_true')
    options = parser.parse_args()
    routes = registrations((ROOT/'src/wlhttp.lpr').read_text())
    policies = requirements()
    missing = audit(routes, policies)
    print(f'{len(routes)} HTTP registrations, {len(policies)} mapped, {len(missing)} pending')
    if options.pending:
        for key in missing:
            print(key, routes[key])
    if options.strict and missing:
        raise SystemExit('Unmapped routes remain. See tests/routepol.py --pending')
