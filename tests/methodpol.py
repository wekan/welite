"""Audit the session boundary of the HTML5 /_methods/ dispatcher."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'security/methods.json'


def inventory(html, rules):
    dispatch = html.split('procedure ServeMethod(', 1)[1].split('\nend;', 1)[0]
    dispatch = dispatch.split('\nbegin\n', 1)[1]
    public, private = dispatch.split('if not Html5User(T.Db, Request, S) then')
    if 'ResolveTenant(' not in public or 'TenantOpen(' not in public:
        raise ValueError('Missing tenant resolution')
    if "SendJsonAnswer(Response, 401," not in private.split('end;', 1)[0]:
        raise ValueError('Missing session refusal')

    def literals(code):
        names = set(re.findall(r"\bName\s*=\s*'([^']+)'", code))
        for group in re.findall(r'MatchStr\(Name,\s*\[([^]]+)\]', code):
            names.update(re.findall(r"'([^']+)'", group))
        return names

    anonymous = literals(public)
    if anonymous != {'getPasswordPolicy'}:
        raise ValueError('Review changes to the public method allowlist')
    names = literals(private)
    preferences = html.split('function IsPreferenceMethod(', 1)[1].split('\nend;', 1)[0]
    toggles = html.split('SETTING_TOGGLES: array', 1)[1].split(');', 1)[0]
    if 'IsPreferenceMethod(Name)' not in private or 'SETTING_TOGGLES' not in preferences:
        raise ValueError('Review preference dispatch')
    names.update(literals(preferences))
    names.update(re.findall(r"\('([^']+)',", toggles))
    prefixes = set(re.findall(r"Copy\(Name,\s*1,\s*\d+\)\s*=\s*'([^']+)'", private))
    if prefixes != {'changeHistory.', 'rules.'}:
        raise ValueError('Review delegated method prefixes')
    names.update(re.findall(r"\bName\s*(?:=|<>)\s*'((?:changeHistory|rules)\.[^']+)'", rules))
    if names & anonymous:
        raise ValueError('Conflicting session requirements')
    return {'public': sorted(anonymous), 'session': sorted(names)}


def current():
    return inventory((ROOT/'src/wlh5.pas').read_text(), (ROOT/'src/wlrules.pas').read_text())


def audit():
    actual = current()
    expected = json.loads(CATALOG.read_text())
    if actual != expected:
        raise ValueError('Review HTML5 method session requirements in security/methods.json')
    return actual


if __name__ == '__main__':
    methods = audit()
    print(len(methods['public']), 'public methods,', len(methods['session']), 'session methods')
