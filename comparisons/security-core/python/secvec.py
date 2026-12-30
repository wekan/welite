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


AVATAR_ACTIONS = ('unknown', 'readAvatar', 'readLegacyAvatar')
AVATAR_FACTS = ('signedIn', 'knownOwner', 'namedPublicBoard', 'activeMember')
AVATAR_START = BOARD_START + len(BOARD_ACTIONS) * BOARD_COUNT
MIME_START = AVATAR_START + len(AVATAR_ACTIONS) * (1 << len(AVATAR_FACTS))
RASTER = ('image/png', 'image/jpeg', 'image/pjpeg', 'image/gif', 'image/webp', 'image/bmp')
MIMES = RASTER + ('', 'text/html', 'application/javascript', 'application/xml', 'image/svg+xml',
                  'image/avif', 'image/png; charset=utf-8', 'image/png ', 'IMAGE/PNG',
                  'image/pngx', 'application/octet-stream', 'text/plain')


def expected_avatar(op, mask):
    if op not in AVATAR_ACTIONS[1:]:
        return 'deny'
    if mask & 1:
        return 'allow'
    return 'allow' if op == 'readAvatar' and mask == 14 else 'deny'


MODELS = (
    ('board', BOARD_ACTIONS, BOARD_FACTS, BOARD_OUTCOMES, BOARD_START, expected_board),
    ('avatar', AVATAR_ACTIONS, AVATAR_FACTS, ('deny', 'allow'), AVATAR_START, expected_avatar),
)


def check_mime_cases(name, examples, vectors):
    seen = set()
    for example in examples:
        if not isinstance(example, list) or len(example) != 3 or example[0] != examples[0][0]:
            raise ValueError((name, example))
        _, mime, decision = example
        if mime not in MIMES or mime in seen:
            raise ValueError((name, mime))
        seen.add(mime)
        offset = MIME_START + MIMES.index(mime)
        inline = mime in RASTER
        if decision != ('inline' if inline else 'download') or any(
                v[offset] != ord('1' if inline else '0') for v in vectors):
            raise AssertionError((name, mime, decision))
    if not {'image/png', 'image/svg+xml', 'application/javascript', 'text/html', 'application/xml'} <= seen:
        raise ValueError((name, 'incomplete MIME cases'))


def check_decisions(name, examples, vectors, model):
    label, actions, flags, outcomes, start, reference_fn = model
    count = 1 << len(flags)
    operation = examples[0][0]
    decisions = {}
    for example in examples:
        if not isinstance(example, list) or len(example) != 3:
            raise ValueError((name, example))
        op, facts, decision = example
        if op != operation or not isinstance(facts, list) or len(set(facts)) != len(facts):
            raise ValueError((name, facts))
        mask = sum(1 << flags.index(key) for key in facts)
        if mask in decisions:
            raise ValueError((name, f'duplicate {label} case', facts))
        offset = start + actions.index(op) * count + mask
        result = ord('0') + outcomes.index(decision)
        if reference_fn(op, mask) != decision or any(v[offset] != result for v in vectors):
            raise AssertionError((name, op, facts, decision))
        decisions[mask] = decision

    # A refusal due to an unrelated fact cannot cover a missing permission.
    # Every fact that matters for this action must change a named outcome
    # when toggled alone. Derive the relevant facts from the full reference.
    reference = [reference_fn(operation, mask) for mask in range(count)]
    if set(decisions.values()) != set(reference):
        raise ValueError((name, f'incomplete {label} decisions'))
    missing = []
    for bit, field in enumerate(flags):
        flag = 1 << bit
        if any(value != reference[mask ^ flag] for mask, value in enumerate(reference)):
            if not any((mask ^ flag) in decisions and decisions[mask ^ flag] != value
                       for mask, value in decisions.items()):
                missing.append(field)
    if missing:
        raise ValueError((name, 'missing isolated decision pairs', missing))


def decision(vector, action, role, mask):
    if vector is None:
        return expected(action, role, mask)
    index = (ACTIONS.index(action)*len(ROLES) + ROLES.index(role))*1024 + mask
    return vector[index] == ord('1')


def check_rule_cases(name, examples, vectors, facts):
    # The administrator saving a rule and the actor running it can have
    # different roles. Neither phase borrows the other person's grant.
    required = set()
    for phase, source in [('save', 'manager'), ('run', 'editor')]:
        required.add((phase, source, 'editor', ''))
        required.update((phase, source, role, '') for role in ('reader', 'assignedEditor'))
        required.update((phase, source, 'editor', flag) for flag in ('liveBoard', 'activeGrant'))
    required.add(('save', 'editor', 'editor', ''))
    required.add(('run', 'reader', 'editor', ''))
    required.add(('run', 'assignedEditor', 'editor', ''))
    required.update(('run', 'editor', 'editor', flag) for flag in
                    ('sourceListPermission', 'destinationListPermission', 'cardPermission'))
    seen = set()
    for example in examples:
        op, phase, source, destination, missing, outcome = example
        key = (phase, source, destination, missing)
        if (op != 'runAutomation' or key in seen or key not in required or outcome not in ('allow', 'deny')):
            raise ValueError((name, example))
        seen.add(key)
        # liveBoard and activeGrant refer to the destination. The remaining
        # flags describe the card and the lists involved in its transfer.
        mask = 1023 if not missing else 1023 ^ (1 << facts.index(missing))
        target = missing in ('liveBoard', 'activeGrant')
        for vector in [None, *vectors]:
            allowed = decision(vector, 'writeBoard', destination, mask if target else 1023)
            if phase == 'save':
                allowed = allowed and source == 'manager'
            else:
                allowed = (allowed and decision(vector, 'writeBoard', source, 1023)
                           and decision(vector, 'moveCard', source, 1023 if target else mask))
            if allowed != (outcome == 'allow'):
                raise AssertionError((name, example))
    if required - seen:
        raise ValueError((name, 'missing rule cases', required - seen))


def check_link_cases(name, examples, vectors, facts):
    # A link reads one existing card and inserts a different card. Evaluate
    # the two roles independently, as CreateLinkedCard does.
    inputs = set()
    for example in examples:
        op, source, destination, missing, outcome = example
        if (op != 'linkCard' or outcome not in ('allow', 'deny') or
                source not in ROLES or destination not in ROLES or
                not isinstance(missing, list) or len(missing) > 1 or
                set(missing) - {'assigned', 'cardPermission', 'sourceListPermission', 'destinationListPermission'}):
            raise ValueError((name, example))
        key = (source, destination, tuple(missing))
        if key in inputs:
            raise ValueError((name, 'duplicate link case', example))
        inputs.add(key)
        mask = 1023 if not missing else 1023 ^ (1 << facts.index(missing[0]))
        for vector in [None, *vectors]:
            allowed = (decision(vector, 'editCard', source, mask)
                       and decision(vector, 'writeBoard', destination, mask)
                       and 'destinationListPermission' not in missing)
            if allowed != (outcome == 'allow'):
                raise AssertionError((name, example))
    required = {(role, 'editor', ()) for role in ('editor', 'assignedEditor', 'reader', 'assignedReader')}
    required.update(('editor', role, ()) for role in ('reader', 'assignedEditor'))
    required.add(('assignedEditor', 'editor', ('assigned',)))
    required.update(('editor', 'editor', (fact,)) for fact in
                    ('cardPermission', 'sourceListPermission', 'destinationListPermission'))
    if required - inputs:
        raise ValueError((name, 'missing link cases', required - inputs))


def check_cases(vectors, cases=None):
    facts = ('liveBoard', 'activeGrant', 'visibleBoard', 'assigned',
             'cardPermission', 'sourceListPermission', 'destinationListPermission',
             'allCardsAllowed', 'verifiedEmail', 'domainMatches')
    if cases is None:
        cases = json.loads((ROOT/'security/cases.json').read_text())
    for name, examples in cases.items():
        if not isinstance(examples, list) or not examples:
            raise ValueError(name)
        if not isinstance(examples[0], list) or not examples[0]:
            raise ValueError(name)
        action = examples[0][0]
        if action == 'runAutomation':
            check_rule_cases(name, examples, vectors, facts)
            continue
        if action == 'linkCard':
            check_link_cases(name, examples, vectors, facts)
            continue
        if action in ('serveAvatar', 'serveAttachment'):
            check_mime_cases(name, examples, vectors)
            continue
        model = next((m for m in MODELS if action in m[1][1:]), None)
        if model:
            check_decisions(name, examples, vectors, model)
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
        vectors = [subprocess.check_output([Path(work)/name, *MIMES]).strip()
                   for name in ('pasvec', 'adavec')]
        vectors.append(subprocess.check_output(
            [os.environ.get('NODE', 'node'), BASE/'javascript/secvec.cjs', *MIMES]))
        count = 0
        for op in ACTIONS:
            for role in ROLES:
                for mask in range(1024):
                    bit = ord('1' if expected(op, role, mask) else '0')
                    if any(v[count] != bit for v in vectors):
                        raise AssertionError((op, role, mask, bit, [v[count] for v in vectors]))
                    count += 1
        for label, actions, flags, outcomes, start, reference in MODELS:
            if count != start:
                raise AssertionError((label, count, start))
            for op in actions:
                for mask in range(1 << len(flags)):
                    outcome = reference(op, mask)
                    value = ord('0') + outcomes.index(outcome)
                    if any(v[count] != value for v in vectors):
                        raise AssertionError((op, mask, outcome, [v[count] for v in vectors]))
                    count += 1
        for mime in MIMES:
            value = ord('1' if mime in RASTER else '0')
            if any(v[count] != value for v in vectors):
                raise AssertionError((mime, value, [v[count] for v in vectors]))
            count += 1
        if any(len(v) != count for v in vectors):
            raise AssertionError('Unexpected vector length')
        check_cases(vectors)
        print(count, 'decisions agree with the reference policy')


if __name__ == '__main__':
    run()
