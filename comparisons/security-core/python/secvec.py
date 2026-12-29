"""Enumerate the complete normalized input space in the three implementations."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

BASE = Path(__file__).resolve().parents[1]
ROOT = BASE.parents[1]
ACTIONS = ('unknown', 'readBoard', 'writeBoard', 'readCard', 'editCard',
           'moveCard', 'deleteCard', 'deleteList', 'exportBoard',
           'manageMembers', 'grantDomain')
ROLES = ('none', 'reader', 'assignedReader', 'assignedEditor', 'editor', 'manager')


def expected(op, role, mask):
    live, active, visible, assigned, card, src, dst, all_cards, verified, domain = (
        bool(mask & (1 << n)) for n in range(10))
    if not live:
        return False
    if op == 'readBoard' and role == 'none':
        return visible
    if not active:
        return False
    if op == 'grantDomain':
        return verified and domain
    if role == 'none':
        return False
    if role in ('assignedReader', 'assignedEditor'):
        if not assigned or op not in ('readCard', 'editCard', 'moveCard', 'deleteCard'):
            return False
    if op == 'readBoard':
        return True
    if op == 'exportBoard':
        return all_cards
    if op == 'readCard':
        return card
    if role in ('reader', 'assignedReader'):
        return False
    if op == 'manageMembers':
        return role == 'manager'
    if op == 'deleteList':
        return src and all_cards
    if op in ('editCard', 'deleteCard', 'moveCard'):
        return card and src and (op != 'moveCard' or dst)
    return op == 'writeBoard'


def run():
    with tempfile.TemporaryDirectory(dir=os.environ['TMPDIR']) as work:
        subprocess.run([os.environ.get('FPC', 'fpc'), '-B', '-Cr', '-Co', '-O2',
                        '-Fu'+str(ROOT/'src'), '-FU'+work, '-FE'+work,
                        '-opasvec', BASE/'freepascal/secvec.lpr'], cwd=work, check=True)
        subprocess.run(['gnatmake', '-q', '-gnat2022', '-gnata', '-O2',
                        '-I'+str(BASE/'spark-ada'), BASE/'spark-ada/secvec.adb',
                        '-o', 'adavec'], cwd=work, check=True)
        vectors = [subprocess.check_output([Path(work)/name]).strip()
                   for name in ('pasvec', 'adavec')]
        vectors.append(subprocess.check_output(
            [os.environ.get('NODE', 'node'), BASE/'javascript/secvec.cjs']))
        count = 0
        for op in ACTIONS:
            for role in ROLES:
                for mask in range(1024):
                    bit = ord('1' if expected(op, role, mask) else '0')
                    if any(v[count] != bit for v in vectors):
                        raise AssertionError((op, role, mask, bit, [v[count] for v in vectors]))
                    count += 1
        if any(len(v) != count for v in vectors):
            raise AssertionError('Unexpected vector length')
        facts = ('liveBoard', 'activeGrant', 'visibleBoard', 'assigned',
                 'cardPermission', 'sourceListPermission', 'destinationListPermission',
                 'allCardsAllowed', 'verifiedEmail', 'domainMatches')
        cases = json.loads((ROOT/'security/cases.json').read_text())
        for name, examples in cases.items():
            for op, role, missing in examples:
                offset = (ACTIONS.index(op)*len(ROLES) + ROLES.index(role))*1024
                denied = 1023
                for field in missing:
                    denied &= ~(1 << facts.index(field))
                for vector in vectors:
                    if vector[offset+1023] != ord('1') or vector[offset+denied] != ord('0'):
                        raise AssertionError((name, op, role, missing))
        print(count, 'decisions agree with the reference policy')


if __name__ == '__main__':
    run()
