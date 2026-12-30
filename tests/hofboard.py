"""Board creation, cloning and visibility checks against the native server."""
import sqlite3
from contextlib import contextmanager


def rows(api, query, *args):
    with sqlite3.connect(api.db) as db:
        return db.execute(query, args).fetchall()


@contextmanager
def trigger(api, body):
    rows(api, 'CREATE TRIGGER change_policy '+body)
    try:
        yield
    finally:
        rows(api, 'DROP TRIGGER change_policy')


def policy(api, endpoint, field, enabled):
    path = '/admin/settings/'+endpoint
    values = {field: 'on' if enabled else 'off'}
    assert api.form('worker', path, values) == 404
    assert api.form('owner', path, values) == 303
    page = api.page('owner', '/admin/settings/appearance', 200)
    checkbox = ('name="'+field+'"').encode()
    assert checkbox in page and (checkbox+b' checked' in page) == enabled


def source_card(api):
    board = api('worker', 'POST', '/api/boards', title='Source', permission='public')
    url = '/api/boards/'+board['_id']
    lid = api('worker', 'POST', url+'/lists', title='Tasks')['_id']
    cid = api('worker', 'POST', url+'/lists/'+lid+'/cards', title='Task',
              swimlaneId=board['defaultSwimlaneId'])['_id']
    return board['_id'], cid


def creation(api, board, lane, lists, card, users):
    source, cid = source_card(api)
    url = '/api/boards/'+source
    setting = ('board-creation', 'adminOnly')
    policy(api, *setting, True)
    try:
        api('owner', 'POST', '/api/boards', title='Administrator')
        before = rows(api, 'SELECT id FROM boards ORDER BY id')
        api('worker', 'POST', '/api/boards', 403, title='New')
        api('worker', 'POST', url+'/copy', 403, title='Copy')
        api('worker', 'POST', '/api/boards/import', 403, board=dict(title='Import'))
        api.method('worker', 'createBoardWithInitialSwimlanes', [dict(title='New')], 403)
        api.method('worker', 'copyBoard', [source, {}], 403)
        api.method('worker', 'createBoardFromCard', [cid], 403)
        api.method('worker', 'saveBoardAsTemplate', [source], 403)
        assert rows(api, 'SELECT id FROM boards ORDER BY id') == before
        assert rows(api, 'SELECT linkedId FROM cards WHERE id=?', cid)[0][0] in ('', None)
    finally:
        policy(api, *setting, False)
    with trigger(api, """AFTER INSERT ON boards BEGIN UPDATE _wl_account_settings SET booleanValue=1
                          WHERE id='tableVisibilityMode-boardCreationAdminOnly'; END"""):
        api('worker', 'POST', '/api/boards', 500, title='Changed')
        api.method('worker', 'createBoardFromCard', [cid], 500)
        assert rows(api, 'SELECT id FROM boards ORDER BY id') == before
    api.method('worker', 'createBoardFromCard', [cid], 200)
    with trigger(api, """AFTER INSERT ON _wl_account_settings BEGIN
                          UPDATE users SET isAdmin=0 WHERE username='owner'; END"""):
        assert api.form('owner', '/admin/settings/board-creation', dict(adminOnly='on')) == 500
    assert rows(api, "SELECT isAdmin FROM users WHERE username='owner'") == [(1,)]
    api('worker', 'POST', '/api/boards', title='Allowed')


def visibility(api, board, lane, lists, card, users):
    source, cid = source_card(api)
    def saved(key):
        return rows(api, 'SELECT permission FROM boards WHERE id=?', key)[0][0]
    assert saved(source) == 'public'
    setting = ('private-boards', 'privateOnly')
    policy(api, *setting, True)
    try:
        data = dict(title='Restricted', permission='public')
        created = api('worker', 'POST', '/api/boards', **data)['_id']
        path = '/b/'+created+'/visibility'
        for actor in ('worker', 'owner'):
            assert api.form(actor, path, dict(visibility='public')) == 403
        assert api.form('worker', path, dict(visibility='private')) == 303
        keys = [created, api('owner', 'POST', '/api/boards', **data)['_id'],
                api('worker', 'POST', '/api/boards/'+source+'/copy', title='Copy'),
                api.method('worker', 'copyBoard', [source, {}], 200)['result'],
                api.method('worker', 'createBoardWithInitialSwimlanes', [dict(data, permission='instance')], 200)['result'],
                api.method('worker', 'createBoardFromCard', [cid], 200)['result']]
        assert all(saved(key) == 'private' for key in keys)
        assert saved(source) == 'public'
    finally:
        policy(api, *setting, False)
    with trigger(api, """AFTER UPDATE OF permission ON boards BEGIN UPDATE _wl_account_settings
                          SET booleanValue=1 WHERE id='tableVisibilityMode-allowPrivateOnly'; END"""):
        assert api.form('worker', path, dict(visibility='public')) == 500
        assert saved(created) == 'private'
    rows(api, "UPDATE boards SET settings_json=json_set(settings_json,'$.shopOrderPrivacy',1) WHERE id=?", created)
    try:
        assert api.form('worker', path, dict(visibility='public')) == 409
        assert saved(created) == 'private'
    finally:
        rows(api, "UPDATE boards SET settings_json=json_remove(settings_json,'$.shopOrderPrivacy') WHERE id=?", created)
    assert api.form('worker', path, dict(visibility='instance')) == 303
    assert saved(created) == 'instance'


def clone(api, board, lane, lists, card, users):
    source = api('worker', 'POST', '/api/boards', title='Private source')['_id']
    url = '/api/boards/'+source
    api('worker', 'POST', url+'/members/'+users['commenter']+'/add', action='add', isAdmin=False)
    before = rows(api, 'SELECT id FROM boards ORDER BY id')
    for actor in ('stranger', 'commenter'):
        api(actor, 'POST', url+'/copy', 403, title='Denied')
        api.method(actor, 'copyBoard', [source, dict(title='Denied')], 403)
    with trigger(api, """AFTER INSERT ON boards BEGIN UPDATE board_members SET isAdmin=0
                          WHERE boardId IN (SELECT id FROM boards WHERE title='Private source'); END"""):
        api.method('worker', 'copyBoard', [source, dict(title='Changed')], 500)
    assert rows(api, 'SELECT id FROM boards ORDER BY id') == before
    key = api.method('worker', 'copyBoard', [source, dict(title='Allowed')], 200)['result']
    assert key != source and rows(api, 'SELECT title FROM boards WHERE id=?', key) == [('Allowed',)]
