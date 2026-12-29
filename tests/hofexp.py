"""Export regressions using two independent boards and the native server."""
import io
import json
import re
import sqlite3
import zipfile
from pathlib import Path
from urllib.parse import urlencode


def private_card(api, title):
    board = api('owner', 'POST', '/api/boards', title='Private source')
    url = '/api/boards/' + board['_id']
    identity = api('owner', 'POST', url+'/lists', title='Private list')['_id']
    cards = url+'/lists/'+identity+'/cards'
    card = api('owner', 'POST', cards, title=title, swimlaneId=board['defaultSwimlaneId'])['_id']
    api('worker', 'GET', cards, 403)
    return url, cards, card


def document(api, url, kind):
    body = api.download('worker', url+'/export'+kind)
    if kind == 'Excel':
        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
            return b'\n'.join(workbook.read(key) for key in workbook.namelist() if key.endswith('.xml'))
    assert body.startswith(b'%PDF')
    # The test server uses its built-in WinAnsi fallback, with hex text runs.
    return b'\n'.join(bytes.fromhex(run.decode()) for run in re.findall(rb'<([0-9A-Fa-f]+)>\s*Tj', body))


def exports(api, board, query):
    yield api('worker', 'GET', board+'/export?'+query)
    data = api.download('worker', board+'/exportZip?'+query)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        yield json.loads(archive.read('wekan.json'))


def card_export(api, board, lane, lists, card, users):
    _, other_cards, other = private_card(api, 'PrivateExportMarker')
    local = api('owner', 'POST', lists+'/cards', title='LocalExportMarker', swimlaneId=lane)['_id']
    wrong_list = api('owner', 'POST', board+'/lists', title='Other list')['_id']
    for kind in ('Excel', 'PDF'):
        contents = document(api, lists+'/cards/'+local, kind)
        assert b'LocalExportMarker' in contents and b'PrivateExportMarker' not in contents, (kind, contents[:250])
        for path in (lists+'/cards/'+other, board+'/lists/'+wrong_list+'/cards/'+local):
            api.download('worker', path+'/export'+kind, 404)
        api.download('worker', other_cards+'/'+other+'/export'+kind, 403)


def subtask_export(api, board, lane, lists, card, users):
    _, _, foreign = private_card(api, 'PrivateChildMarker')
    local = api('owner', 'POST', lists+'/cards', title='LocalChildMarker', swimlaneId=lane)['_id']
    with sqlite3.connect(api.db) as db:
        assert db.execute('UPDATE cards SET parentId=? WHERE id IN (?,?)', (card, local, foreign)).rowcount == 2
    for data in exports(api, board, 'cardId='+card):
        assert [row['_id'] for row in data['cards']] == [card]
        assert [row['_id'] for row in data['subtaskItems']] == [local]
        assert 'PrivateChildMarker' not in json.dumps(data)
    for path in (board, lists+'/cards/'+card):
        for kind in ('Excel', 'PDF'):
            contents = document(api, path, kind)
            assert b'LocalChildMarker' in contents and b'PrivateChildMarker' not in contents, (kind, contents[:250])


def checklist_export(api, board, lane, lists, card, users):
    other, _, foreign = private_card(api, 'PrivateChecklistParent')
    def create(url, parent, marker):
        return api('owner', 'POST', url+'/cards/'+parent+'/checklists',
                   title=marker, items=[marker+'Item'])['_id']
    local = create(board, card, 'LocalChecklistMarker')
    hidden = create(other, foreign, 'PrivateChecklistMarker')
    for data in exports(api, board, 'checklistId='+local):
        assert [row['_id'] for row in data['checklists']] == [local]
        assert [row['title'] for row in data['checklistItems']] == ['LocalChecklistMarkerItem']
    for data in exports(api, board, 'checklistId='+hidden):
        assert not data['checklists'] and not data['checklistItems'] and not data['cards']
        assert 'PrivateChecklist' not in json.dumps(data)


def delimited_export(api, board, lane, lists, card, users):
    # shrhttp.py also exercises the export policy against a live FerretDB collection.
    api('owner', 'POST', lists+'/cards', title='CsvMarker @owner', swimlaneId=lane, members=[users['owner']])
    paths = [board+'/export/csv?delimiter='+separator for separator in ('%2C', '%09')]
    for path in paths:
        assert b'CsvMarker @owner' in api.download('worker', path)
    with sqlite3.connect(api.db) as db:
        admin, = db.execute('SELECT isAdmin FROM users WHERE id=?', (users['owner'],)).fetchone()
        db.execute('UPDATE users SET isAdmin=1 WHERE id=?', (users['owner'],))
    try:
        assert api.settings_page('worker')[0] == 404
        status, _, page = api.settings_page('owner')
        assert status == 200 and b'data-setting="local"' in page
        for key in ('disableAllExport', 'anonymizeExportUsers', 'disableAllImport'):
            assert ('data-option="'+key+'" aria-checked="false"').encode() in page
            api.setting('worker', key, True, 403)
            api.setting('owner', key, 'true', 400)
        api.setting('owner', 'disableAllExport', False)
        with sqlite3.connect(api.db) as db:
            db.execute("CREATE TRIGGER remove_export_admin AFTER INSERT ON _wl_account_settings "
                       "WHEN NEW.id='disableAllExport' BEGIN UPDATE users SET isAdmin=0; END")
        try:
            api.setting('owner', 'disableAllExport', True, 500)
            with sqlite3.connect(api.db) as db:
                assert db.execute('SELECT isAdmin FROM users WHERE id=?', (users['owner'],)).fetchone() == (1,)
            assert b'CsvMarker @owner' in api.download('worker', paths[0])
        finally:
            with sqlite3.connect(api.db) as db:
                db.execute('DROP TRIGGER remove_export_admin')
        api.setting('owner', 'disableAllExport', True)
        assert b'data-option="disableAllExport" aria-checked="true"' in api.settings_page('owner')[2]
        for path in paths:
            assert b'CsvMarker' not in api.download('worker', path, 403)
        for suffix in ('export', 'exportZip', 'exportExcel', 'exportPDF'):
            api.download('worker', board+'/'+suffix, 403)
        api.setting('owner', 'anonymizeExportUsers', True)
        api.download('worker', paths[0], 403)
        api.setting('owner', 'disableAllExport', False)
        for path in paths:
            contents = api.download('worker', path)
            assert b'owner' not in contents and re.search(rb'CsvMarker @user[0-9]+', contents), contents[:280]
        api.setting('owner', 'anonymizeExportUsers', False)
        assert b'CsvMarker @owner' in api.download('worker', paths[0])
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE users SET isAdmin=? WHERE id=?', (admin, users['owner']))


def revoked_export(api, board, lane, lists, card, users):
    # Signing out revokes this link without closing another active session.
    login = api.request('POST', '/users/login', {'username': 'worker', 'password': 'test-password'})
    assert login[0] == 200
    token = json.loads(login[2])['token']
    query = '?' + urlencode({'authToken': token})
    assert api.request('GET', board+'/export'+query)[0] == 200
    bearer = {'Authorization': 'Bearer '+token}
    assert api.request('POST', '/users/logout', {}, headers=bearer)[0] == 200
    inventory = json.loads((Path(__file__).resolve().parents[1]/'security/exports.json').read_text())
    checked = set()
    for handler, spec in inventory.items():
        if not handler.startswith('Api'):
            continue
        for route in spec['routes']:
            verb, path = route.split()
            assert verb == 'GET' and path.startswith('/api/')
            path = path.replace(':boardId', board.split('/')[-1]).replace(':listId', lists.split('/')[-1])
            path = path.replace(':cardId', card).replace(':format', 'wekan')
            assert ':' not in path
            status, _, reply, _ = api.request(verb, path+query)
            assert status == 401 and token.encode() not in reply, (handler, route, status)
            checked.add(handler)
    assert {'ApiBoardExport', 'ApiBoardZip', 'ApiBoardDocument', 'ApiBoardCsv'} <= checked
    assert api.request('GET', '/healthz')[0] == 200
    assert api('worker', 'GET', board+'/export')['cards']
