"""Named Hall of Fame checks against a disposable native WeLite server."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def comment_boundary(api, board, lane, lists, card, users):
    # The actor owns both boards. Only the parent relationship differs.
    second = api('owner', 'POST', '/api/boards', title='Second', owner=users['owner'])
    other = '/api/boards/' + second['_id']
    local = board + '/cards/' + card + '/comments'
    before = api('owner', 'GET', local)
    api('owner', 'POST', other + '/cards/' + card + '/comments', 404, comment='Wrong board')
    assert api('owner', 'GET', local) == before
    api('owner', 'POST', local, comment='Right board')
    assert len(api('owner', 'GET', local)) == len(before) + 1


def comment_write(api, board, lane, lists, card, users):
    comments = board + '/cards/' + card + '/comments'
    own = api('commenter', 'POST', comments, comment='Hello')['_id']
    cards = lists + '/cards'
    checks = board + '/cards/' + card + '/checklists'
    for path, values in [(cards, dict(title='Card', swimlaneId=lane)), (checks, dict(title='Checklist'))]:
        before = api('owner', 'GET', path)
        api('commenter', 'POST', path, 403, **values)
        assert api('owner', 'GET', path) == before
    api('commenter', 'DELETE', comments + '/' + own)


def comment_moderation(api, board, lane, lists, card, users):
    comments = board + '/cards/' + card + '/comments'
    settings = board + '/cardSettings'
    identity = api('commenter', 'POST', comments, comment='Original')['_id']
    item = comments + '/' + identity
    def denied(name):
        api(name, 'PUT', item, 403, comment='Rejected')
        api(name, 'DELETE', item, 403)
        assert api('owner', 'GET', item)['comment'] == 'Original'
    denied('worker')
    api('owner', 'PUT', settings, restrictCommentEditing=True)
    denied('owner')
    api('commenter', 'PUT', item, comment='Revised')
    assert api('owner', 'GET', item)['comment'] == 'Revised'
    api('owner', 'PUT', settings, restrictCommentEditing=False)
    api('owner', 'DELETE', item)
    api('owner', 'GET', item, 404)


def board_owner(api, board, lane, lists, card, users):
    created = api('worker', 'POST', '/api/boards', title='New private board', owner=users['stranger'],
                  members=[dict(userId=users['stranger'], isAdmin=True)])
    url = '/api/boards/' + created['_id'] + '/members'
    members = api('worker', 'GET', url)
    assert [(m['userId'], m['role']) for m in members] == [(users['worker'], 'board-admin')], members
    api('stranger', 'GET', url, 403)


def board_move(api, board, lane, lists, card, users):
    destination = api('owner', 'POST', '/api/boards', title='Destination')
    target = '/api/boards/' + destination['_id']
    identity = api('worker', 'POST', board+'/lists', title='Moving')['_id']
    path = board+'/lists/'+identity+'/move'
    args = dict(toBoardId=destination['_id'], toSwimlaneId=destination['defaultSwimlaneId'])
    def present(url):
        return identity in {row['_id'] for row in api('owner', 'GET', url+'/lists')}
    api('worker', 'POST', path, 403, **args)
    assert present(board) and not present(target)
    api('owner', 'POST', target+'/members/'+users['worker']+'/add', action='add', isAdmin=False)
    api('worker', 'POST', path, **args)
    assert not present(board) and present(target)


def card_people(api, board, lane, lists, card, users):
    cards = lists + '/cards'
    current = cards + '/' + card
    for relation in ('members', 'assignees'):
        before = api('owner', 'GET', cards)
        invalid = {relation: [users['stranger']], 'title': 'Invalid'}
        api('worker', 'POST', cards, 400, swimlaneId=lane, **invalid)
        api('worker', 'PUT', current, 400, match=True, **invalid)
        assert api('owner', 'GET', cards) == before
        api('worker', 'PUT', current, match=True, **{relation: [users['worker']]})
        assert api('owner', 'GET', current)[relation] == [users['worker']]
        api('worker', 'PUT', current, match=True, **{relation: []})


def attribution(api, board, lane, lists, card, users):
    for path, values in [(lists+'/cards', dict(title='Attributed', swimlaneId=lane)),
                         (board+'/cards/'+card+'/comments', dict(comment='Attributed'))]:
        before = api('owner', 'GET', path)
        api('worker', 'POST', path, 403, authorId=users['commenter'], **values)
        assert api('owner', 'GET', path) == before
        api('worker', 'POST', path, authorId=users['worker'], **values)
        assert len(api('owner', 'GET', path)) == len(before) + 1


def protected_values(api, board, lane, lists, card, users):
    field = api('owner', 'POST', board+'/custom-fields', name='Admin note', type='text',
                adminOnly=True, automaticallyOnCard=True)['_id']
    card = api('owner', 'POST', lists+'/cards', title='Protected', swimlaneId=lane)['_id']
    current = lists + '/cards/' + card
    value_path = current + '/customFields/' + field
    def read(name):
        data = api(name, 'GET', current)
        return next(v['value'] for v in data['customFields'] if v['_id'] == field)
    api('owner', 'POST', value_path, match=True, value='Admin value')
    assert read('owner') == 'Admin value'
    assert read('worker') is None
    api('worker', 'POST', value_path, 403, match=True, value='Refused')
    assert read('owner') == 'Admin value'
    api('worker', 'POST', board+'/custom-fields', 403, name='Refused', type='text', adminOnly=True)


def assigned_access(api, board, lane, lists, card, users):
    target = users['silent']
    api('owner', 'POST', board+'/members/'+target+'/add', action='add',
        isAdmin=False, isCommentAssignedOnly=True)
    comments = board + '/cards/' + card + '/comments'
    assignment = lists + '/cards/' + card + '/assignees/' + target
    api('silent', 'GET', comments, 403)
    api('silent', 'POST', comments, 403, comment='Refused')
    api('owner', 'POST', assignment)
    identity = api('silent', 'POST', comments, comment='Assigned')['_id']
    item = comments + '/' + identity
    assert api('silent', 'GET', item)['comment'] == 'Assigned'
    api('owner', 'DELETE', assignment)
    api('silent', 'GET', item, 403)
    api('silent', 'DELETE', item, 403)
    assert api('owner', 'GET', item)['comment'] == 'Assigned'


CASES = {
    'CommentBoundaryBleed': comment_boundary,
    'CommentWriteBleed': comment_write,
    'CommentBleed': comment_moderation,
    'OwnerBleed': board_owner,
    'BoardBleed': board_move,
    'GuestBleed': card_people,
    'AuthorBleed': attribution,
    'AdminFieldBleed': protected_values,
    'AssignedBleed': assigned_access,
}


def check_catalog(records):
    linked = {entry['name'] for entry in records if entry.get('httpRegressionTest') is True}
    if linked != set(CASES) or not linked:
        raise ValueError(f'HTTP case links differ: {sorted(linked ^ set(CASES))}')
    if any(type(entry.get('httpRegressionTest', False)) is not bool for entry in records):
        raise ValueError('Expected boolean httpRegressionTest')


def run(request, auth, board_id, lane, list_id, card_id):
    check_catalog(json.loads((ROOT/'security/hof.json').read_text())['records'])
    board = '/api/boards/' + board_id
    users = {u['username']: u['_id'] for u in json.loads(request('GET', '/api/users', headers=auth)[2])}
    headers = {'owner': auth}

    def api(name, method, url, expected=200, /, *, match=False, **values):
        h = headers[name]
        if match:
            status, meta, _, _ = request('GET', url.split('/customFields/')[0], headers=h)
            assert status == 200 and 'ETag' in meta, (status, url)
            h = dict(h, **{'If-Match': meta['ETag']})
        status, _, body, _ = request(method, url, values or None, headers=h, as_json=True)
        assert status == expected, (name, method, url, status, body[:300])
        return json.loads(body) if body else None

    for name in ('stranger', 'silent', 'commenter', 'worker'):
        login = json.loads(request('POST', '/users/login', {'username': name, 'password': 'test-password'})[2])
        headers[name] = {'Authorization': 'Bearer ' + login['token']}
        if name in ('stranger', 'silent'):
            continue
        # The account called worker gets ordinary board membership here.
        api('owner', 'POST', board+'/members/'+users[name]+'/add', action='add',
            isAdmin=False, isCommentOnly=name == 'commenter')
    for name, case in CASES.items():
        case(api, board, lane, board+'/lists/'+list_id, card_id, users)
        print('PASS:', name)


if __name__ == '__main__':
    import view
    if not __debug__:
        raise SystemExit('Run HTTP checks without Python optimization')
    view.main(run)
