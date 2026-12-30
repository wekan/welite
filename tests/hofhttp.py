"""Named Hall of Fame checks against a disposable native WeLite server."""
import base64
import json
import os
import sqlite3
from pathlib import Path

from layout import Forms
from hofgroup import SHARED_CASES
from hofuser import inactive
from hofboard import creation, visibility, clone
from hoftmpl import template_pointers
from hofcard import (linked_write, checklist_roles, comment_roles, import_placement, bulk_parent, checklist_readonly, checklist_scope,
                     checklist_transaction, parent_access, parent_transaction)
from hofexp import revoked_export, card_export, checklist_export, delimited_export, subtask_export

ROOT = Path(__file__).resolve().parents[1]


def dependency_style(api, board, lane, lists, card, users):
    target = api('owner', 'POST', lists+'/cards', title='Dependency target', swimlaneId=lane)['_id']
    url = board+'/cards/'+card+'/dependencies'
    edge = url+'/'+target
    route = '/b/'+board.split('/')[-1]+'/view-board'
    defaults = dict(cardId=target, type='blocks', color='#eb144c', icon='link')
    result = api('owner', 'POST', url, cardId=target, type='blocks', color='#123', icon='unknown-icon')
    assert result == dict(defaults, _id=card), result
    def stored():
        with sqlite3.connect(api.db) as db:
            return db.execute('SELECT color,icon FROM card_dependencies WHERE cardId=? AND targetCardId=?',
                              (card,target)).fetchone()
    assert stored() == ('#eb144c','link')
    api('owner', 'PUT', edge, color='#44Aa11', icon='code-fork')
    assert stored() == ('#44aa11','code-fork')
    page = api.page('owner', route, 200)
    assert b'style="color:#44aa11"><i class="fa fa-code-fork"' in page
    # Simulate values from a legacy client and verify both REST and HTML reads.
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE card_dependencies SET color=?,icon=? WHERE cardId=? AND targetCardId=?',
                   ('#123456;--invalid:1','unlisted-icon',card,target))
    assert api('owner','GET',url) == [defaults]
    page = api.page('owner', route, 200)
    assert b'unlisted-icon' not in page and b'--invalid' not in page
    assert b'style="color:#eb144c"><i class="fa fa-link"' in page
    api('owner','PUT',edge,type='fixes')
    assert stored() == ('#eb144c','link')
    api('owner','DELETE',edge)


def board_style(api, board, lane, lists, card, users):
    bid = board.split('/')[-1]
    route = '/b/'+bid+'/view-board'
    prefix = '/cdn/storage/attachments/'
    def render(url):
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE boards SET backgroundImageURL=? WHERE id=?',(url,bid))
        return api.page('owner',route,200)
    with sqlite3.connect(api.db) as db:
        previous = db.execute('SELECT backgroundImageURL FROM boards WHERE id=?',(bid,)).fetchone()[0]
        db.execute("INSERT INTO attachments(id,boardId,cardId,type,createdAt) VALUES('style-image',?,?,'image/png',datetime('now'))",
                   (bid,card))
    try:
        valid = prefix+'style-image'
        assert ('background-image: url('+valid+')').encode() in render(valid)
        for url in (valid+';invalid', valid+'")', valid+'\\', prefix+'missing', 'https://example.invalid/style'):
            assert b'background-image: url(' not in render(url)
        with sqlite3.connect(api.db) as db:
            db.execute("UPDATE attachments SET boardId='elsewhere' WHERE id='style-image'")
        assert b'background-image: url(' not in render(valid)
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE boards SET backgroundImageURL=? WHERE id=?',(previous,bid))
            db.execute("DELETE FROM attachments WHERE id='style-image'")


def reaction_markup(api, board, lane, lists, card, users):
    comments = board + '/cards/' + card + '/comments'
    cid = api('commenter', 'POST', comments, comment='Reaction validation')['_id']
    url = comments.replace('/api/boards/', '/b/') + '/' + cid + '/reaction'
    marker = '<b>untrusted-reaction</b>'
    assert api.form('worker', url, dict(reaction='add:'+marker)) == 400
    assert api.form('worker', url, dict(reaction='add:10084')) == 200
    # Invalid legacy values must never reach markup, even alongside a valid count.
    with sqlite3.connect(api.db) as db:
        db.execute('INSERT INTO _wl_comment_reactions(commentId,code,userId) VALUES(?,?,?)',
                   (cid, marker, users['worker']))
    status, _, page, _ = api.request('POST', url, dict(reaction='add:10084'), cookie=api.session('worker'))
    assert status == 200 and b'value="remove:10084"' in page and b'untrusted-reaction' not in page
    api('commenter', 'DELETE', comments + '/' + cid)


def list_reaction(api, board, lane, lists, card, users):
    comments = board + '/cards/' + card + '/comments'
    cid = api('commenter', 'POST', comments, comment='React')['_id']
    url = comments.replace('/api/boards/', '/b/') + '/' + cid + '/reaction'
    def submit(actor, choice, expected):
        status, _, page, _ = api.request('POST', url, dict(reaction=choice, userId=users['owner']),
                                          cookie=api.session(actor))
        if expected == status == 200:
            assert (b'value="remove:128077"' in page) == (choice == 'add:128077')
        assert status == expected, (actor, choice, status)
    def members():
        with sqlite3.connect(api.db) as db:
            return sorted(db.execute('SELECT userId,code FROM _wl_comment_reactions WHERE commentId=?', (cid,)))
    add, remove = 'add:128077', 'remove:128077'
    submit('silent', add, 403)
    submit('worker', 'add:<script>', 400)
    submit('worker', 'add:55296', 400)
    assert api.form('worker', url.replace(cid, 'missing'), dict(reaction=add)) == 404
    for actor in ('worker', 'worker', 'commenter'):
        submit(actor, add, 200)
    assert members() == sorted((users[a], '&#128077;') for a in ('commenter', 'worker'))
    submit('commenter', remove, 200)
    submit('commenter', remove, 200)
    assert members() == [(users['worker'], '&#128077;')]
    assignment = lists + '/cards/' + card + '/assignees/' + users['silent']
    api('owner', 'POST', assignment)
    submit('silent', add, 200)
    api('owner', 'DELETE', assignment)
    submit('silent', remove, 403)
    other = api('owner', 'POST', board+'/lists', title='Moved')['_id']
    for operation, choice in [('INSERT', 'add:10084'), ('DELETE', remove)]:
        before = members()
        with sqlite3.connect(api.db) as db:
            db.execute(f"CREATE TRIGGER move_reaction AFTER {operation} ON _wl_comment_reactions "
                       f"BEGIN UPDATE cards SET listId='{other}' WHERE id='{card}'; END")
        try:
            submit('worker', choice, 409)
            assert members() == before
            with sqlite3.connect(api.db) as db:
                assert db.execute('SELECT listId FROM cards WHERE id=?', (card,)).fetchone()[0] == lists.split('/')[-1]
        finally:
            with sqlite3.connect(api.db) as db:
                db.execute('DROP TRIGGER move_reaction')
    api('commenter', 'DELETE', comments + '/' + cid)
    assert members() == []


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


def list_delete(api, board, lane, lists, card, users):
    # The editor owns one assignment, but not every card in the list.
    board_id = board.rsplit('/', 1)[1]
    column = api('owner', 'POST', board+'/lists', title='Restore scope')['_id']
    url = board+'/lists/'+column
    path = '/board?id='+board_id+'&view=all&sessionId='+api.session('worker').split('=', 1)[1]
    children = [api('owner', 'POST', url+'/cards', title=title, swimlaneId=lane)['_id']
                for title in ('Assigned', 'Unassigned')]
    api('owner', 'POST', url+'/cards/'+children[0]+'/assignees/'+users['worker'])

    def restrict(value):
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE board_members SET isNormalAssignedOnly=? WHERE boardId=? AND userId=?',
                       (value, board_id, users['worker']))

    def markers():
        with sqlite3.connect(api.db) as db:
            parent = db.execute('SELECT deleteBatchId FROM lists WHERE id=?', (column,)).fetchone()
            rows = db.execute('SELECT deleteBatchId FROM cards WHERE listId=?', (column,)).fetchall()
            assert rows == [parent, parent], rows
            return parent[0]

    def forms(expected=200):
        code, _, body, _ = api.request('GET', path)
        assert code == expected, (code, body[:100])
        page = Forms()
        page.feed(body.decode())
        return [fields for action, fields in page.forms
                if action == '/board/restore-list' and fields.get('listId') == column]

    restrict(True)
    try:
        api('worker', 'DELETE', url, 403)
        assert markers() is None
        restrict(False)
        api('worker', 'DELETE', url)
        batch = markers()
        assert batch
        [fields] = forms()
        restrict(True)
        assert not forms(404)
        assert api.form('worker', '/board/restore-list', fields) == 403
        assert markers() == batch
        restrict(False)
        [fields] = forms()
        assert api.form('worker', '/board/restore-list', fields) == 302
        assert markers() is None
    finally:
        restrict(False)


def assigned_access(api, board, lane, lists, card, users):
    target = users['silent']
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


def shared_field(api, board, lane, lists, card, users):
    field = api('owner', 'POST', board+'/custom-fields', name='Shared', type='text',
                automaticallyOnCard=True)['_id']
    path = board+'/custom-fields/'+field
    second = api('owner', 'POST', '/api/boards', title='Other field owner')
    other = '/api/boards/'+second['_id']
    with sqlite3.connect(api.db) as db:
        db.execute('INSERT INTO custom_field_boards(customFieldId,boardId) VALUES (?,?)', (field, second['_id']))
    other_list = api('owner', 'POST', other+'/lists', title='Second list')['_id']
    cards = other+'/lists/'+other_list+'/cards'
    target = api('owner', 'POST', cards, title='Retained', swimlaneId=second['defaultSwimlaneId'])['_id']
    api('owner', 'POST', cards+'/'+target+'/customFields/'+field, match=True, value='Keep')
    api('worker', 'PUT', path, 403, name='Refused')
    api('commenter', 'DELETE', path, 403)
    assert api('owner', 'GET', path)['name'] == 'Shared'
    api('owner', 'PUT', path, name='Renamed')
    api('worker', 'DELETE', path)
    api('owner', 'GET', path, 404)
    assert api('owner', 'GET', other+'/custom-fields/'+field)['name'] == 'Renamed'
    data = api('owner', 'GET', cards+'/'+target)
    assert next(f['value'] for f in data['customFields'] if f['_id'] == field) == 'Keep'


def ballot_scope(api, board, lane, lists, card, users):
    target = users['silent']
    current = lists+'/cards/'+card
    assignment = current+'/assignees/'+target
    path = '/b/'+board.split('/')[-1]+'/cards/'+card
    def state():
        with sqlite3.connect(api.db) as db:
            return json.loads(db.execute('SELECT extra_json FROM cards WHERE id=?', (card,)).fetchone()[0])
    def submit(kind, status):
        fields = {'vote': 'positive'} if kind == 'vote' else {'state': 'five'}
        response = api.form('silent', path+'/'+kind, fields)
        assert response == status, (kind, response)
    for kind, choice in [('vote', 'positive'), ('poker', 'five')]:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE cards SET extra_json=json_set(extra_json,?,json(?)) WHERE id=?',
                       ('$.'+kind, json.dumps(dict(question='Ready?', allowNonBoardMembers=True)), card))
        initial = state()
        submit(kind, 404)
        assert state() == initial
        api('owner', 'POST', assignment)
        for change in (
            'DELETE FROM card_assignees WHERE cardId=NEW.id',
            f"UPDATE cards SET extra_json=json_set(extra_json,'$.{kind}.question','Replaced') WHERE id=NEW.id",
            f"UPDATE cards SET extra_json=json_set(extra_json,'$.{kind}.end',1) WHERE id=NEW.id",
        ):
            with sqlite3.connect(api.db) as db:
                db.execute('CREATE TRIGGER revoke_ballot AFTER UPDATE OF extra_json ON cards '
                           f"WHEN json_extract(NEW.extra_json,'$.{kind}.question')='Ready?' AND "
                           f"json_type(NEW.extra_json,'$.{kind}.end') IS NULL BEGIN {change}; END")
            try:
                submit(kind, 500)
                assert state()[kind] == initial[kind]
                with sqlite3.connect(api.db) as db:
                    assert db.execute('SELECT 1 FROM card_assignees WHERE cardId=? AND userId=?', (card, target)).fetchone()
            finally:
                with sqlite3.connect(api.db) as db:
                    db.execute('DROP TRIGGER revoke_ballot')
        submit(kind, 200)
        assert state()[kind][choice] == [target]
        api('owner', 'DELETE', assignment)
        submit(kind, 404)
        api('owner', 'POST', assignment)
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE cards SET extra_json=json_set(extra_json,?,?) WHERE id=?',
                       ('$.'+kind+'.end', '2001-01-01T00:00:00Z', card))
        submit(kind, 403)
        assert state()[kind][choice] == [target]
        api('owner', 'DELETE', assignment)


def import_avatar(api, board, lane, lists, card, users):
    target = users['worker']
    png = (ROOT/'public/fav16.png').read_bytes()
    image = dict(avatarFile=base64.b64encode(png).decode(), avatarUrl='/cdn/storage/avatars/other')
    source = dict(title='Picture import', swimlanes=[dict(_id='lane', title='Import')],
                  lists=[dict(_id='list', title='Import')],
                  cards=[dict(_id='card', title='Picture card', listId='list', swimlaneId='lane', members=['mapped'])],
                  members=[dict(userId='mapped', isActive=True)],
                  users=[dict(_id=key, username='worker', profile=image) for key in ('mapped', target)])

    def state():
        with sqlite3.connect(api.db) as db:
            return (db.execute('SELECT profile_json FROM users WHERE id=?', (target,)).fetchone()[0],
                    db.execute('SELECT * FROM _wl_avatars WHERE userId=? ORDER BY id', (target,)).fetchall())

    # The avatar table is created on first use of the profile popup.
    assert b'js-change-avatar' in api.page('worker', '/', 200)
    original, _ = state()
    try:
        for profile in [{}, dict(avatarUrl='/cdn/storage/avatars/original')]:
            with sqlite3.connect(api.db) as db:
                db.execute('UPDATE users SET profile_json=? WHERE id=?', (json.dumps(profile), target))
            before = state()
            result = api('owner', 'POST', '/api/boards/import', board=source, membersMapping={'mapped': target})
            members = api('owner', 'GET', '/api/boards/'+result['_id']+'/members')
            assert any(m['userId'] == target and not m['isActive'] for m in members), members
            assert state() == before
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE users SET profile_json=? WHERE id=?', (original, target))


def import_access(api, board, lane, lists, card, users):
    source = dict(title='ImportedBoardMarker', swimlanes=[dict(_id='lane', title='Import')],
                  lists=[dict(_id='list', title='Import')],
                  cards=[dict(_id='card', title='ImportedCardMarker', listId='list', swimlaneId='lane')])
    methods = {
        'importBoard': [source, {}, 'wekan'],
        'importScoped': [dict(boardId=board.split('/')[-1], listId=lists.split('/')[-1]),
                         dict(cards=[dict(_id='row', title='ScopedCardMarker')]), ['board-header', 'sort']],
    }
    def state():
        with sqlite3.connect(api.db) as db:
            return tuple(db.execute('SELECT count(*) FROM '+table).fetchone()[0]
                         for table in ('boards', 'cards', 'users'))
    before = state()
    for method, args in methods.items():
        api.method(None, method, args, 401)
    assert state() == before
    api.setting('owner', 'disableAllImport', True)
    try:
        for method, args in methods.items():
            api.method('owner', method, args, 403)
        api('owner', 'POST', '/api/boards/import', 403, board=source)
        assert state() == before
    finally:
        api.setting('owner', 'disableAllImport', False)
    for method, args in methods.items():
        api.method('owner', method, args, 200)
    assert state() == (before[0]+1, before[1]+2, before[2])

    # Successful imports after the restriction is lifted also exercise both HTML readers.
    html = '<p>&#x1F7E2;&NbSp;A&#39;s &amp;lt; &#xD800;</p>'
    for kind, data in [
            ('azuredevops', 'Title,Description\nEntityCSV,'+html),
            ('vikunja', [dict(id=1, title='Project', tasks=[dict(id=1, title='EntityJSON', description=html)])])]:
        result = api.method('owner', 'importBoard', [data, {}, kind], 200)['result']
        with sqlite3.connect(api.db) as db:
            rows = db.execute('SELECT description FROM cards WHERE boardId=?', (result['boardId'],)).fetchall()
        assert rows == [("🟢 A's &lt; &#xD800;",)], (kind, rows)


def people_directory(api, board, lane, lists, card, users):
    # WeLite has a fixed directory, with no user-selectable account
    # filters. Neither the list nor its length can depend on private fields.
    expected = api('owner', 'GET', '/api/users')
    assert all(set(row) == {'_id', 'username'} for row in expected)
    assert {row['_id'] for row in expected} >= {users['worker'], users['owner']}
    for query in ('', '?filter=authenticationMethod&value=private-probe',
                  '?services.password=private-probe&limit=1&skip=1', '?isAdmin=true'):
        api('worker', 'GET', '/api/users'+query, 403)
        denied = api.page('worker', '/admin/people'+query, 404)
        assert b'js-person' not in denied and b'js-edit-user' not in denied
        assert users['stranger'].encode() not in denied
        status, headers, body, _ = api.request('GET', '/api/users'+query, headers=api.headers['owner'])
        assert status == 200 and json.loads(body) == expected
        assert 'no-store' in headers['Cache-Control']
        page = api.page('owner', '/admin/people'+query, 200)
        # Navigation links preserve the current URL. Compare the displayed
        # count and the entire table independently of those links.
        directory = page.split(b'<h2 class="pane-title">')[-1].split(b'</table>')[0]
        if not query:
            baseline = directory
        assert directory == baseline and b'private-probe' not in directory
        assert page.count(b'<tr class="js-person"') == len(expected)
        for row in expected:
            assert b'data-user="'+row['_id'].encode()+b'"' in page


def login_metadata(api, board, lane, lists, card, users):
    target = users['owner']
    api('owner', 'PUT', lists+'/cards/'+card, match=True, members=[target])
    api('worker', 'GET', '/api/users/'+target, 403)
    assert api('owner', 'GET', '/api/users/'+target)['_id'] == target
    with sqlite3.connect(api.db) as db:
        original = db.execute('SELECT authenticationMethod,lastConnectionDate,profile_json FROM users WHERE id=?',
                              (target,)).fetchone()

    def update(method, date, profile):
        with sqlite3.connect(api.db) as db:
            assert db.execute('UPDATE users SET authenticationMethod=?,lastConnectionDate=?,profile_json=? WHERE id=?',
                              (method, date, profile, target)).rowcount == 1

    try:
        private = dict(authenticationMethod='private-provider', lastConnectionDate='2025-01-19T13:34:25.000Z')
        for provider, profile, expected in [
                ('private-provider', dict(fullname='Board Owner', initials='BO'), dict(fullname='Board Owner', initials='BO')),
                ('imported', dict(fullname=private, initials=[private], avatarUrl=private), {})]:
            update(provider, private['lastConnectionDate'], json.dumps(dict(profile, **private)))
            members = api('worker', 'GET', board+'/members')
            member, = [m for m in members if m['userId'] == target]
            assert member['username'] == 'owner'
            assert member['fullname'] == expected.get('fullname') and member['initials'] == expected.get('initials')
            exported = api('worker', 'GET', board+'/export')
            user, = [u for u in exported['users'] if u['_id'] == target]
            assert user == dict(_id=target, username='owner', profile=expected), user
            page = api.page('worker', '/b/'+board.split('/')[-1]+'/view-board', 200)
            assert b'Export parent' in page
            if expected:
                assert b'Board Owner' in page
            for value in [*private, *private.values()]:
                assert value not in json.dumps(members) and value.encode() not in page, value
    finally:
        update(*original)


def user_search(api, board, lane, lists, card, users):
    board_id = board.rsplit('/', 1)[1]
    args = ['stran', board_id]
    api.method(None, 'searchUsers', args, 401)
    api.method('owner', 'searchUsers', ['stran', 'absent-board'], 403)
    for name in ('stranger', 'worker'):
        api.method(name, 'searchUsers', args, 403)
        api.page(name, '/b/'+board_id+'/members/search?q=stran', 404)
    api.method('owner', 'searchUsers', [{'username': 'stranger'}, board_id], 400)
    assert api.method('owner', 'searchUsers', ['s', board_id], 200)['result'] == []
    url = '/b/'+board_id+'/members/search?q=stran'

    def search():
        return (api.method('owner', 'searchUsers', args, 200)['result'],
                json.loads(api.page('owner', url, 200)))

    for rows in search():
        assert len(rows) == 1 and rows[0]['_id'] == users['stranger']
        assert set(rows[0]) == {'_id', 'username', 'fullname'}
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE users SET loginDisabled=1 WHERE id=?', (users['stranger'],))
    try:
        assert search() == ([], [])
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE users SET loginDisabled=0 WHERE id=?', (users['stranger'],))


def bounded_search(api, board, lane, lists, card, users):
    board_id = board.rsplit('/', 1)[1]
    url = '/b/'+board_id+'/members/search?q='
    for term in ('%%', '.*', 'stran.er'):
        assert api.method('owner', 'searchUsers', [term, board_id], 200)['result'] == []
    assert json.loads(api.page('owner', url+'%25', 200)) == []
    # Pin the last slot of the window without depending on server speed.
    with sqlite3.connect(api.db) as db:
        assert db.execute("UPDATE _wl_attempt SET attempts=19,started=unixepoch() "
                          "WHERE bucket GLOB 'search:*'").rowcount == 1
    try:
        assert api.method('owner', 'searchUsers', ['stran', board_id], 200)['result']
        api.page('owner', url+'stran', 429)
        api.method('owner', 'searchUsers', ['stran', board_id], 429)
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute("UPDATE _wl_attempt SET started=0 WHERE bucket GLOB 'search:*'")
    assert json.loads(api.page('owner', url+'stran', 200))


def invitation(api, board, lane, lists, card, users):
    board_id = api('owner', 'POST', '/api/boards', title='Invitation test')['_id']
    target = users['worker']
    api('owner', 'POST', '/api/boards/'+board_id+'/members/'+target+'/add',
        action='add', isAdmin=False)
    assert api.method('worker', 'quitBoard', [board_id], 200)['result'] is True

    def invite(value):
        with sqlite3.connect(api.db) as db:
            db.execute("UPDATE users SET profile_json=json_set(profile_json,'$.invitedBoards',json(?)) WHERE id=?",
                       (json.dumps(value), target))

    def state():
        with sqlite3.connect(api.db) as db:
            return db.execute("SELECT isActive,json_extract(profile_json,'$.invitedBoards') "
                              "FROM board_members JOIN users ON users.id=board_members.userId "
                              "WHERE boardId=? AND userId=?", (board_id, target)).fetchone()

    def accept(status=200):
        return api.method('worker', 'acceptInvite', [board_id], status).get('result')

    api.method(None, 'acceptInvite', [board_id], 401)
    api.method('worker', '/users/update',
               [{'_id': target}, {'$addToSet': {'profile.invitedBoards': board_id}}], 403)
    assert accept() is False and state()[0] == 0
    for invalid in [board_id, {'board': board_id}, ['other']]:
        invite(invalid)
        assert accept() is False and state()[0] == 0
    invite(['other', board_id])
    before = state()
    with sqlite3.connect(api.db) as db:
        db.execute("CREATE TRIGGER withdraw_invite AFTER UPDATE OF isActive ON board_members "
                   "WHEN NEW.isActive=1 BEGIN UPDATE users SET profile_json=json_remove("
                   "profile_json,'$.invitedBoards') WHERE id=NEW.userId; END")
    try:
        accept(500)
        assert state() == before
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER withdraw_invite')
    assert api.method('stranger', 'acceptInvite', [board_id], 200)['result'] is False
    assert accept() is True and state() == (1, '["other"]')
    assert api.method('worker', 'quitBoard', [board_id], 200)['result'] is True
    assert accept() is False and state()[0] == 0


def upload_png(api, board, lane, lists, card, users):
    url = ('/api/attachment/upload?boardId='+board.split('/')[-1]+'&swimlaneId='+lane+
           '&listId='+lists.split('/')[-1]+'&cardId='+card+'&fileName=test.png&fileType=image/png')
    image = (ROOT/'public/achr192.png').read_bytes()
    status, _, reply, _ = api.request('POST', url, image, headers=dict(api.headers['owner'],
                                                                    **{'Content-Type':'image/png'}))
    assert status == 200
    identity = json.loads(reply)['attachmentId']

    return identity, image


def attachment_cache(api, board, lane, lists, card, users):
    identity, image = upload_png(api, board, lane, lists, card, users)

    def check(reply, status, policy):
        code, headers, body, _ = reply
        assert code == status and headers['Cache-Control'] == 'private, '+policy, (code, headers)
        assert headers['Vary'] == 'Cookie, Authorization, X-Auth-Token'
        return headers, body

    path = '/api/attachment/download/'+identity
    headers = api.headers['worker']
    _, encoded = check(api.request('GET', path, headers=headers), 200, 'no-store')
    assert base64.b64decode(json.loads(encoded)['base64Data']) == image
    _, raw = check(api.request('GET', path+'?raw=1', headers=headers), 200, 'no-store')
    assert raw == image
    check(api.request('GET', '/api/attachment/info/'+identity, headers=headers), 200, 'no-store')
    urls = ['/cdn/storage/attachments/'+identity+'/'+part for part in ('original/test.png', 'thumbnail')]
    validators = []
    for url in urls:
        def request(h):
            return api.request('GET', url, cookie=api.session('worker'), headers=h)
        meta, data = check(request({}), 200, 'no-cache')
        if url.endswith('/thumbnail'):
            assert data and meta['Content-Type'] in ('image/png', 'image/webp')
        else:
            assert data == image
        condition = {'If-None-Match': meta['ETag']}
        assert not check(request(condition), 304, 'no-cache')[1]
        validators.append(condition)
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE board_members SET isActive=0 WHERE userId=? AND boardId=?',
                   (users['worker'], board.split('/')[-1]))
    try:
        for url, condition in zip(urls, validators):
            assert api.request('GET', url, cookie=api.session('worker'), headers=condition)[0] == 404
        assert api.request('GET', path, headers=headers)[0] == 403
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE board_members SET isActive=1 WHERE userId=? AND boardId=?',
                       (users['worker'], board.split('/')[-1]))


def account_fields(api, board, lane, lists, card, users):
    target = users['worker']
    url = '/api/users/'+target
    assert api.request('GET', url)[0] == 401
    api('worker', 'GET', url, 403)
    api('worker', 'PUT', url, 403, action='enableLogin')
    api('owner', 'GET', '/api/users/unknown-user-fixture', 404)
    assert api('worker', 'GET', '/api/user') == {'_id': target, 'username': 'worker'}
    assert all(set(row) == {'_id', 'username'} for row in api('owner', 'GET', '/api/users'))
    account = api('owner', 'GET', url)
    assert account == api('owner', 'GET', '/api/users/worker')
    assert set(account) == {'_id', 'username', 'isAdmin', 'loginDisabled', 'boards'}
    assert account['_id'] == target and not account['isAdmin'] and not account['loginDisabled']
    assert any(item['boardId'] == board.split('/')[-1] and item['isActive'] for item in account['boards'])
    for item in account['boards']:
        assert set(item) == {'boardId', 'isActive', 'isAdmin', 'isNoComments', 'isCommentOnly',
                             'isWorker', 'isNormalAssignedOnly', 'isCommentAssignedOnly',
                             'isReadOnly', 'isReadAssignedOnly'}
    assert api('owner', 'PUT', url, action='enableLogin') == {
        '_id': target, 'username': 'worker', 'loginDisabled': False}


def avatar_fixture(api):
    png = (ROOT/'public/achr192.png').read_bytes()
    body = (b'--picture\r\nContent-Disposition: form-data; name="avatar"; filename="me.png"\r\n'
            b'Content-Type: image/png\r\n\r\n'+png+b'\r\n--picture--\r\n')
    status, headers, _, _ = api.request('POST', '/profile/avatar', body, cookie=api.session('worker'),
        headers={'Content-Type': 'multipart/form-data; boundary=picture', 'Referer': 'http://localhost/'})
    assert status == 303 and headers['Location'] == '/', headers
    with sqlite3.connect(api.db) as db:
        url, = db.execute("SELECT json_extract(profile_json,'$.avatarUrl') FROM users WHERE username='worker'").fetchone()
    return url.rsplit('/',1)[1], png


def portrait(api, board, lane, lists, card, users):
    identity, png = avatar_fixture(api)
    bid = board.split('/')[-1]
    other = api('owner', 'POST', '/api/boards', title='Unrelated public board')['_id']
    with sqlite3.connect(api.db) as db:
        db.execute("UPDATE boards SET permission='public' WHERE id IN (?,?)", (bid,other))
    for prefix in ('/cdn/storage/avatars/', '/cfs/files/avatars/'):
        path = prefix+identity
        for query in ('', '?boardId='+other):
            assert api.request('GET', path+query)[0] == 401
        code, _, data, _ = api.request('GET', path+'?boardId='+bid)
        assert code == 200 and data == png
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE boards SET archived=1 WHERE id=?', (bid,))
    assert api.request('GET', path+'?boardId='+bid)[0] == 401
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE boards SET archived=0 WHERE id=?', (bid,))
        db.execute('UPDATE board_members SET isActive=0 WHERE userId=? AND boardId=?', (users['worker'],bid))
    assert api.request('GET', path+'?boardId='+bid)[0] == 401
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE board_members SET isActive=1 WHERE userId=? AND boardId=?', (users['worker'],bid))
        db.execute("UPDATE boards SET permission='private' WHERE id IN (?,?)", (bid,other))
    assert api.request('GET', path+'?boardId='+bid)[0] == 401


def relic_avatar(api, board, lane, lists, card, users):
    identity, png = avatar_fixture(api)
    bid = board.split('/')[-1]
    with sqlite3.connect(api.db) as db:
        db.execute("UPDATE _wl_avatars SET userId='' WHERE id=?", (identity,))
        db.execute("UPDATE boards SET permission='public' WHERE id=?", (bid,))
    for prefix in ('/cdn/storage/avatars/', '/cfs/files/avatars/'):
        path = prefix+identity+'-original-me.png?boardId='+bid
        assert api.request('GET', path)[0] == 401
        code, _, data, _ = api.request('GET', path, cookie=api.session('owner'))
        assert code == 200 and data == png
    with sqlite3.connect(api.db) as db:
        db.execute("UPDATE boards SET permission='private' WHERE id=?", (bid,))


def file_headers(api, table, path, identity, png):
    for mime in ('image/png','text/html','application/xml','image/svg+xml','application/javascript'):
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE '+table+' SET type=? WHERE id=?', (mime, identity))
        code, headers, data, _ = api.request('GET', path+identity, cookie=api.session('owner'))
        assert code == 200 and data == png, (mime,code)
        inline = mime == 'image/png'
        assert headers['Content-Type'].split(';')[0] == (mime if inline else 'application/octet-stream')
        assert headers['Content-Disposition'].startswith('inline' if inline else 'attachment')
        assert headers['X-Content-Type-Options'] == 'nosniff'
        assert headers['X-Frame-Options'] == 'DENY'
        assert 'sandbox' in headers['Content-Security-Policy']
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE '+table+' SET type=? WHERE id=?', ('image/png', identity))


def avatar_mime(api, board, lane, lists, card, users):
    fixture = avatar_fixture(api)
    for prefix in ('/cdn/storage/avatars/', '/cfs/files/avatars/'):
        file_headers(api, '_wl_avatars', prefix, *fixture)


def legacy_attachment(api, board, lane, lists, card, users):
    fixture = upload_png(api, board, lane, lists, card, users)
    file_headers(api, 'attachments', '/cfs/files/attachments/', *fixture)


CASES = {
    'LinkedWriteBleed': linked_write,
    'PortraitBleed': portrait,
    'RelicAvatarBleed': relic_avatar,
    'AvatarMimeBleed': avatar_mime,
    'LegacyAttachBleed': legacy_attachment,
    'ParentBleed': {
        'parentVisibility': parent_access,
        'bulkPlacement': bulk_parent,
        'atomicPlacement': parent_transaction,
    },
    'ChecklistWriteBleed': checklist_readonly,
    'RoleBleed': {
        'checklistContent': checklist_roles,
        'commentCreation': comment_roles,
    },
    'ChecklistBleed': {
        'resourceChain': checklist_scope,
        'atomicCreation': checklist_transaction,
    },
    'HashBleed': account_fields,
    'CacheBleed': attachment_cache,
    'UserSearchBleed': {
        'identityFields': user_search,
        'boundedSearch': bounded_search,
    },
    'TemplatePointerBleed': template_pointers,
    'InactiveBleed': inactive,
    'PeopleBleed': people_directory,
    'LoginMetadataBleed': login_metadata,
    'InviteProfileBleed': invitation,
    'DependencyBleed': dependency_style,
    'BoardStyleBleed': board_style,
    'ReactionBleed': reaction_markup,
    'ListReactionBleed': list_reaction,
    'CommentBoundaryBleed': comment_boundary,
    'CommentWriteBleed': comment_write,
    'CommentBleed': comment_moderation,
    'OwnerBleed': board_owner,
    'CreateBleed': creation,
    'VisibilityBleed': visibility,
    'CloneBleed': clone,
    'BoardBleed': board_move,
    'GuestBleed': card_people,
    'AuthorBleed': attribution,
    'AdminFieldBleed': protected_values,
    'ListDeleteBleed': list_delete,
    'AssignedBleed': assigned_access,
    'SharedFieldBleed': shared_field,
    'VoteScopeBleed': ballot_scope,
    'ImportPlacementBleed': import_placement,
    'ImportAvatarBleed': import_avatar,
    'ImportBleed': import_access,
    'CrashBleed': revoked_export,
    'PassBleed': card_export,
    'SubtaskExportBleed': subtask_export,
    'CrossBoardExportBleed': {
        'checklistScope': checklist_export,
        'delimitedExportPolicy': delimited_export,
    },
}


def check_catalog(records):
    for flag, suite in [('httpRegressionTest', CASES), ('sharedHttpRegressionTest', SHARED_CASES)]:
        if any(type(entry.get(flag, False)) is not bool for entry in records):
            raise ValueError('Expected boolean '+flag)
        linked = {entry['name'] for entry in records if entry.get(flag)}
        if linked != set(suite) or not linked:
            raise ValueError(f'{flag} links differ: {sorted(linked ^ set(suite))}')
    for entry in records:
        test = CASES.get(entry['name'], SHARED_CASES.get(entry['name']))
        findings = entry.get('findings')
        if isinstance(test, dict):
            if not test or not isinstance(findings, dict) or set(findings) != set(test):
                raise ValueError('Missing finding or test for ' + entry['name'])
            for key, checks in findings.items():
                if not isinstance(checks, list) or not checks or not all(isinstance(c, str) and c for c in checks):
                    raise ValueError('Missing checks for ' + key)
            if set(entry['requiredChecks']) != {check for checks in findings.values() for check in checks}:
                raise ValueError('Incomplete finding requirements for ' + entry['name'])
        elif findings is not None:
            raise ValueError('Missing individual tests for ' + entry['name'])


def run(request, auth, board_id, lane, list_id, card_id, db_path, cookie_value):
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

    cookies = {}
    def session(name):
        if name not in cookies:
            response = request('POST', '/sign-in', {'username': name, 'password': 'test-password'})
            assert response[0] == 302
            cookies[name] = 'meteor_login_token=' + cookie_value(response[3], 'meteor_login_token')
        return cookies[name]
    def form(name, path, values):
        return request('POST', path, values, cookie=session(name))[0]
    def method(name, action, args, expected):
        status, _, reply, _ = request('POST', '/_methods/'+action, args,
                                      cookie=session(name) if name else None, as_json=True)
        assert status == expected, (action, status, reply[:160])
        return json.loads(reply) if reply else None
    api.method = method
    def page(name, path, expected):
        status, _, reply, _ = request('GET', path, cookie=session(name))
        assert status == expected, (path, status, reply[:160])
        return reply
    api.page = page
    def setting(name, field, enabled, expected=200):
        method(name, '/settings/update', [{'_id': 'local'}, {'$set': {field: enabled}}], expected)
    def settings_page(name):
        return request('GET', '/admin/settings/security', cookie=session(name))[:3]
    api.setting = setting
    api.settings_page = settings_page
    def download(name, url, expected=200):
        status, _, body, _ = request('GET', url, headers=headers[name])
        assert status == expected, (url, status, body[:160])
        return body
    api.download = download
    api.request = request
    api.headers = headers
    api.session = session
    api.form = form
    api.db = db_path
    for name in ('stranger', 'silent', 'commenter', 'worker'):
        login = json.loads(request('POST', '/users/login', {'username': name, 'password': 'test-password'})[2])
        headers[name] = {'Authorization': 'Bearer ' + login['token']}
        if name in ('stranger', 'silent'):
            continue
        # The account called worker gets ordinary board membership here.
        api('owner', 'POST', board+'/members/'+users[name]+'/add', action='add',
            isAdmin=False, isCommentOnly=name == 'commenter')
    api('owner', 'POST', board+'/members/'+users['silent']+'/add', action='add',
        isAdmin=False, isCommentAssignedOnly=True)
    # A board with a protected custom field intentionally blocks whole-board
    # downloads for ordinary members. Use a separate board for export tests.
    source = api('owner', 'POST', '/api/boards', title='Export source')
    url = '/api/boards/'+source['_id']
    api('owner', 'POST', url+'/members/'+users['worker']+'/add', action='add', isAdmin=False)
    export_list = url+'/lists/'+api('owner', 'POST', url+'/lists', title='Export list')['_id']
    export_lane = source['defaultSwimlaneId']
    parent = api('owner', 'POST', export_list+'/cards', title='Export parent', swimlaneId=export_lane)['_id']
    export_args = (url, export_lane, export_list, parent)
    main_args = (board, lane, board+'/lists/'+list_id, card_id)
    for name, case in CASES.items():
        checks = case if isinstance(case, dict) else {'': case}
        for finding, check in checks.items():
            args = export_args if check in (login_metadata, revoked_export, card_export, subtask_export, checklist_export, delimited_export) else main_args
            check(api, *args, users)
            print('PASS:', name + ('.'+finding if finding else ''))


if __name__ == '__main__':
    import view
    if not __debug__:
        raise SystemExit('Run HTTP checks without Python optimization')
    # Pin PDF text encoding for content assertions on hosts with different fonts.
    os.environ['WELITE_PDF_TTF'] = str(ROOT/'tests/absent.ttf')
    view.main(run)
