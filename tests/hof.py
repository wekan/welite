"""Audit policy records and optionally reconcile a local Hall of Fame checkout."""
from pathlib import Path
import argparse
import html
import json
import re
import sys

from hofhttp import check_catalog, CASES
from hofgroup import SHARED_CASES

HTTP_REPORTS = set(CASES) | set(SHARED_CASES)

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'security/hof.json'


def source_records(folder):
    source = (folder / 'index.html').read_text(encoding='utf-8')
    for row in re.findall(r'<tr\b[^>]*>(.*?)</tr>', source, re.I | re.S):
        cells = re.findall(r'<td\b[^>]*>(.*?)</td>', row, re.I | re.S)
        if not cells:
            continue
        if len(cells) != 8:
            raise ValueError('Review changed Hall of Fame table layout')
        name = html.unescape(re.sub('<[^>]+>', '', cells[2])).strip()
        yield identity(name, row)
    for page in folder.glob('cve-*/index.html'):
        yield identity(page.parent.name.upper(), page.read_text(encoding='utf-8'))


def identity(name, text):
    return dict(name=name, ghsa=sorted(set(re.findall(r'GHSA-(?:[a-z0-9]{4}-){2}[a-z0-9]{4}', text))),
                cve=sorted(set(re.findall(r'CVE-[0-9]{4}-[0-9]{4,}', text))))


def audit(data, source=None):
    records = data['records']
    names = [item['name'] for item in records]
    if not records or len(names) != len(set(names)):
        raise ValueError('Empty catalog or duplicate names')
    check_catalog(records)
    cases = json.loads((ROOT / 'security/cases.json').read_text())
    sys.path.insert(0, str(ROOT / 'comparisons/security-core/python'))
    try:
        from secvec import check_cases
    finally:
        sys.path.pop(0)
    check_cases([], cases)
    if set(cases) - set(names):
        raise ValueError('Unlinked policy case')
    for row in records:
        name = row['name']
        if not all(isinstance(row[k], str) and row[k] for k in ('name','category','operation')):
            raise ValueError(name)
        for key in ('ghsa','cve','requiredChecks'):
            values = row[key]
            if not isinstance(values, list) or not all(isinstance(v, str) and v for v in values):
                raise ValueError((name, key))
        if not row['requiredChecks'] or row['regressionTest'] is not (name in cases):
            raise ValueError('Invalid policy coverage for ' + name)
        if name in cases and (not cases[name] or any(c[0] != row['operation'] for c in cases[name])):
            raise ValueError('Case operation mismatch for ' + name)
    if source:
        if data['revision'] not in (ROOT/'.github/workflows/security.yml').read_text():
            raise ValueError('Workflow and Hall of Fame revision differ')
        expected = list(source_records(source))
        actual = [{k: row[k] for k in ('name', 'ghsa', 'cve')} for row in records]
        if sorted(expected, key=lambda x: x['name']) != sorted(actual, key=lambda x: x['name']):
            raise ValueError('Update catalog from Hall of Fame and review the policy mappings')
    ids = {ghsa for r in records for ghsa in r['ghsa']}
    gaps = [r['name'] for r in records if r['ghsa'] and not r['regressionTest']]
    uncovered = [name for name in gaps if name not in HTTP_REPORTS]
    def count(suite):
        return sum(len(test) if isinstance(test, dict) else 1 for test in suite.values())
    print(len(records), 'records,', len(ids), 'GHSA identifiers,', len(cases), 'policy regressions,',
          'HTTP checks (native', str(count(CASES))+', shared', str(count(SHARED_CASES))+') across',
          len(HTTP_REPORTS), 'reports,', len(uncovered), 'GHSA records without either test')
    return gaps


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', nargs='?', type=Path)
    parser.add_argument('--strict', action='store_true', help='require a portable policy test for every GHSA row')
    parser.add_argument('--pending', action='store_true', help='list GHSA rows missing both HTTP and policy tests')
    args = parser.parse_args()
    gaps = audit(json.loads(CATALOG.read_text()), args.source)
    if args.pending:
        for name in gaps:
            if name not in HTTP_REPORTS:
                print(name)
    if args.strict and gaps:
        sys.exit('GHSA records needing policy tests: ' + ', '.join(gaps))
