"""Compare FreePascal, SPARK Ada and JavaScript with the Python reference."""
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


BOARD_ACTIONS = ('unknown', 'createBoard', 'cloneBoard', 'changeVisibility', 'saveTemplate')
BOARD_FACTS = ('enabled', 'siteAdmin', 'creationOpen', 'visibilityOpen', 'privateRequest',
               'liveBoard', 'boardAdmin', 'ordersClear', 'templateContainer', 'profileMatches',
               'laneBelongs', 'liveTemplateLane')
BOARD_OUTCOMES = ('deny', 'allow', 'forcePrivate')
BOARD_COUNT = 1 << len(BOARD_FACTS)
BOARD_START = len(ACTIONS) * len(ROLES) * 1024


def expected_board(op, mask):
    facts = {key for bit, key in enumerate(BOARD_FACTS) if mask & (1 << bit)}
    if 'enabled' not in facts:
        return 'deny'
    if op == 'saveTemplate':
        required = {'liveBoard', 'boardAdmin', 'templateContainer', 'profileMatches',
                    'laneBelongs', 'liveTemplateLane'}
        return 'allow' if required <= facts else 'deny'
    if op in ('cloneBoard', 'changeVisibility'):
        if 'liveBoard' not in facts or facts.isdisjoint({'boardAdmin', 'siteAdmin'}):
            return 'deny'
    if op == 'changeVisibility':
        if 'privateRequest' in facts or {'visibilityOpen', 'ordersClear'} <= facts:
            return 'allow'
    if op in ('cloneBoard', 'createBoard') and not facts.isdisjoint({'siteAdmin', 'creationOpen'}):
        if facts.isdisjoint({'visibilityOpen', 'privateRequest'}):
            return 'forcePrivate'
        return 'allow'
    return 'deny'


def check_board_cases(name, examples, vectors):
    operation = examples[0][0]
    decisions = {}
    for example in examples:
        if not isinstance(example, list) or len(example) != 3:
            raise ValueError((name, example))
        op, facts, decision = example
        if op != operation or not isinstance(facts, list) or len(set(facts)) != len(facts):
            raise ValueError((name, facts))
        mask = sum(1 << BOARD_FACTS.index(key) for key in facts)
        if mask in decisions:
            raise ValueError((name, 'duplicate board case', facts))
        offset = BOARD_START + BOARD_ACTIONS.index(op) * BOARD_COUNT + mask
        result = ord('0') + BOARD_OUTCOMES.index(decision)
        if expected_board(op, mask) != decision or any(v[offset] != result for v in vectors):
            raise AssertionError((name, op, facts, decision))
        decisions[mask] = decision

    # A refusal due to an unrelated fact cannot cover a missing permission.
    # Every fact that matters for this action must change a named outcome
    # when toggled alone. Derive the relevant facts from the full reference.
    reference = [expected_board(operation, mask) for mask in range(BOARD_COUNT)]
    if set(decisions.values()) != set(reference):
        raise ValueError((name, 'incomplete board decisions'))
    missing = []
    for bit, field in enumerate(BOARD_FACTS):
        flag = 1 << bit
        if any(value != reference[mask ^ flag] for mask, value in enumerate(reference)):
            if not any((mask ^ flag) in decisions and decisions[mask ^ flag] != value
                       for mask, value in decisions.items()):
                missing.append(field)
    if missing:
        raise ValueError((name, 'missing isolated decision pairs', missing))


def check_cases(vectors, cases=None):
    facts = ('liveBoard', 'activeGrant', 'visibleBoard', 'assigned',
             'cardPermission', 'sourceListPermission', 'destinationListPermission',
             'allCardsAllowed', 'verifiedEmail', 'domainMatches')
    if cases is None:
        cases = json.loads((ROOT/'security/cases.json').read_text())
    for name, examples in cases.items():
        if not isinstance(examples, list) or not examples:
            raise ValueError(name)
        if isinstance(examples[0], list) and examples[0] and examples[0][0] in BOARD_ACTIONS[1:]:
            check_board_cases(name, examples, vectors)
            continue
        for example in examples:
            if not isinstance(example, list) or len(example) not in (3, 4):
                raise ValueError((name, example))
            op, role, missing = example[:3]
            refused_role = example[3] if len(example) == 4 else role
            if not isinstance(missing, list):
                raise ValueError((name, example))
            offset = (ACTIONS.index(op)*len(ROLES) + ROLES.index(role))*1024
            refused = (ACTIONS.index(op)*len(ROLES) + ROLES.index(refused_role))*1024
            denied = 1023
            for field in missing:
                denied &= ~(1 << facts.index(field))
            if not expected(op, role, 1023) or expected(op, refused_role, denied):
                raise AssertionError((name, example))
            for vector in vectors:
                if vector[offset+1023] != ord('1') or vector[refused+denied] != ord('0'):
                    raise AssertionError((name, example))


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
        for op in BOARD_ACTIONS:
            for mask in range(BOARD_COUNT):
                outcome = expected_board(op, mask)
                value = ord('0') + BOARD_OUTCOMES.index(outcome)
                if any(v[count] != value for v in vectors):
                    raise AssertionError((op, mask, outcome, [v[count] for v in vectors]))
                count += 1
        if any(len(v) != count for v in vectors):
            raise AssertionError('Unexpected vector length')
        check_cases(vectors)
        print(count, 'decisions agree with the reference policy')


if __name__ == '__main__':
    run()
