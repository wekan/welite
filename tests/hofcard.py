"""Card relationships use live board grants in both directions."""
import sqlite3

from hofexp import private_card


def linked_write(api, board, lane, lists, card, users):
    source, originals, cid = private_card(api, 'Original')
    target = api('worker', 'POST', '/api/boards', title='Destination')
    dest = '/api/boards/'+target['_id']
    column = api('worker', 'POST', dest+'/lists', title='Links')['_id']
    path = dest+'/lists/'+column+'/cards'
    args = dict(linkedId=cid, swimlaneId=target['defaultSwimlaneId'])
    api('worker', 'POST', path, 403, **args)
    api('owner', 'POST', source+'/members/'+users['worker']+'/add', action='add', role='commentonly')
    api('worker', 'GET', originals+'/'+cid)
    api('worker', 'POST', path, 403, **args)
    uid = users['worker']
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE board_members SET isCommentOnly=0, isNormalAssignedOnly=1 '
                   'WHERE boardId=? AND userId=?', (source.split('/')[-1], uid))
    api('worker', 'POST', path, 403, **args)
    assert not api('worker', 'GET', path)
    with sqlite3.connect(api.db) as db:
        db.execute('INSERT INTO card_assignees(cardId,userId) VALUES(?,?)', (cid, uid))
    linked = api('worker', 'POST', path, **args)['_id']
    assert api('worker', 'GET', path+'/'+linked)['title'] == 'Original'
    api('worker', 'DELETE', path+'/'+linked)

    # Model a transaction that drops the assignment after card insertion.
    with sqlite3.connect(api.db) as db:
        db.execute("CREATE TRIGGER unlink_grant AFTER INSERT ON cards WHEN NEW.type='cardType-linkedCard' "
                   "BEGIN DELETE FROM card_assignees WHERE cardId=NEW.linkedId AND userId=NEW.userId; END")
        before = db.execute('SELECT count(*) FROM activities WHERE boardId=?', (target['_id'],)).fetchone()
    try:
        api('worker', 'POST', path, 500, **args)
        assert not api('worker', 'GET', path)
        with sqlite3.connect(api.db) as db:
            assert db.execute('SELECT count(*) FROM activities WHERE boardId=?', (target['_id'],)).fetchone() == before
            assert db.execute('SELECT 1 FROM card_assignees WHERE cardId=? AND userId=?', (cid, uid)).fetchone()
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER unlink_grant')
    api('worker', 'POST', dest+'/members/'+users['commenter']+'/add', action='add', role='commentonly')
    api('owner', 'POST', source+'/members/'+users['commenter']+'/add', action='add', role='normal')
    api('commenter', 'POST', path, 403, **args)
    assert not api('worker', 'GET', path)


def parent_access(api, board, lane, lists, card, users):
    other, _, parent = private_card(api, 'Parent')
    path = lists+'/cards'
    args = dict(title='Child', swimlaneId=lane, parentId=parent)
    api('worker', 'POST', path, 403, **args)
    api('worker', 'POST', path, 404, **dict(args, parentId='missing-parent'))
    api('worker', 'POST', path, 400, **dict(args, parentId=[parent]))
    # A legitimate cross-board link remains visible only to readers of both boards.
    child = api('owner', 'POST', path, **args)['_id']
    url = path+'/'+child
    assert api('owner', 'GET', url)['parentId'] == parent
    assert 'parentId' not in api('worker', 'GET', url)
    membership = other+'/members/'+users['worker']
    api('owner', 'POST', membership+'/add', action='add', isAdmin=False)
    assert api('worker', 'GET', url)['parentId'] == parent
    assert api('worker', 'POST', path, **args)['_id']
    api('owner', 'POST', membership+'/remove', action='remove')
    assert 'parentId' not in api('worker', 'GET', url)
    with sqlite3.connect(api.db) as db:
        db.execute('UPDATE cards SET archived=1 WHERE id=?', (parent,))
    assert 'parentId' not in api('owner', 'GET', url)
    api('owner', 'POST', path, 404, **args)


def bulk_parent(api, board, lane, lists, card, users):
    _, _, foreign = private_card(api, 'Private parent')
    path = lists+'/cards'
    batch = [dict(title='Local child', parentId=card),
             dict(title='Private child', parentId=foreign),
             dict(title='Missing child', parentId='missing-parent'),
             dict(title='No parent', parentId=None)]
    before = len(api('owner', 'GET', path))
    rows = api('worker', 'POST', path+'/bulk', swimlaneId=lane, cards=batch)
    assert [row['index'] for row in rows] == list(range(4))
    assert rows[1:3] == [dict(index=i, error='Forbidden') for i in (1, 2)]
    assert len(api('owner', 'GET', path)) == before+2
    assert api('worker', 'GET', path+'/'+rows[0]['_id'])['parentId'] == card
    assert 'parentId' not in api('worker', 'GET', path+'/'+rows[3]['_id'])


def parent_transaction(api, board, lane, lists, card, users):
    path = lists+'/cards'
    args = dict(title='Atomic child', swimlaneId=lane, parentId=card)
    before = api('owner', 'GET', path)
    with sqlite3.connect(api.db) as db:
        db.execute("CREATE TRIGGER archive_parent AFTER INSERT ON cards WHEN NEW.title='Atomic child' "
                   "BEGIN UPDATE cards SET archived=1 WHERE id=NEW.parentId; END")
    try:
        api('worker', 'POST', path, 500, **args)
        rows = api('worker', 'POST', path+'/bulk', cards=[args])
        assert rows == [dict(index=0, error='Could not create card')]
        assert api('owner', 'GET', path) == before
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER archive_parent')
    assert api('worker', 'POST', path, **args)['_id']


def checklist_scope(api, board, lane, lists, card, users):
    other, _, foreign = private_card(api, 'Other checklist card')
    base = board+'/cards/'+card+'/checklists'
    hidden = other+'/cards/'+foreign+'/checklists'
    check = api('owner', 'POST', hidden, title='Private list', items=['Item'])['_id']
    source = hidden+'/'+check
    original = api('owner', 'GET', source)
    item = original['items'][0]['_id']
    local = api('worker', 'POST', base, title='Local list')['_id']
    api('worker', 'POST', hidden, 403, title='Rejected')
    api('worker', 'POST', board+'/cards/'+foreign+'/checklists', 404, title='Rejected')
    for actor in ('owner', 'worker'):
        wrong = base+'/'+check
        api(actor, 'POST', wrong+'/items', 404, title='Rejected')
        api(actor, 'PUT', wrong, 404, title='Rejected')
        api(actor, 'DELETE', wrong, 404)
        for parent in (wrong, base+'/'+local):
            api(actor, 'PUT', parent+'/items/'+item, 404, isFinished=True)
            api(actor, 'DELETE', parent+'/items/'+item, 404)
    assert api('owner', 'GET', source) == original
    assert not api('worker', 'GET', base+'/'+local)['items']
    api('worker', 'DELETE', base+'/'+local)


def checklist_transaction(api, board, lane, lists, card, users):
    key = board.rsplit('/', 1)[1]
    rest = board+'/cards/'+card+'/checklists'
    form = '/b/'+key+'/cards/'+card+'/checklists'
    check = api('worker', 'POST', rest, title='Transaction')['_id']
    suffix = '/'+check+'/items'

    def snapshot():
        with sqlite3.connect(api.db) as db:
            return tuple(db.execute('SELECT count(*) FROM '+table).fetchone()[0]
                         for table in ('checklists', 'checklist_items', 'activities'))

    before = snapshot()
    with sqlite3.connect(api.db) as db:
        db.execute("CREATE TRIGGER checklist_revoke AFTER INSERT ON checklists "
                   "WHEN NEW.title='Revoked' BEGIN UPDATE board_members SET isActive=0 "
                   "WHERE boardId=NEW.boardId; END")
        db.execute("CREATE TRIGGER checklist_move AFTER INSERT ON checklist_items "
                   "WHEN NEW.title='Moved' BEGIN UPDATE checklist_items SET cardId='other' "
                   "WHERE id=NEW.id; END")
    try:
        api('worker', 'POST', rest, 500, title='Revoked')
        assert api.form('worker', form, {'title': 'Revoked'}) == 500
        api('worker', 'POST', rest, 500, title='Bundle', items=['First', 'Moved'])
        api('worker', 'POST', rest+suffix, 500, title='Moved')
        assert api.form('worker', form+suffix, {'title': 'Moved'}) == 500
        assert snapshot() == before
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER checklist_revoke')
            db.execute('DROP TRIGGER checklist_move')
    assert api.form('worker', form+suffix, {'title': 'Retry'}) == 200
    assert [row['title'] for row in api('worker', 'GET', rest+'/'+check)['items']] == ['Retry']
    api('worker', 'DELETE', rest+'/'+check)


def check_denied_mutations(api, actor, base, url):
    saved = api('owner', 'GET', base)
    original = api('owner', 'GET', url)
    item = url+'/items/'+original['items'][0]['_id']
    assert api(actor, 'GET', url) == original
    api(actor, 'POST', base, 403, title='No creation')
    api(actor, 'POST', url+'/items', 403, title='No addition')
    for path in (url, item):
        api(actor, 'PUT', path, 403, title='No edit')
        api(actor, 'DELETE', path, 403)
    api(actor, 'PUT', item, 403, isFinished=True)
    assert api('owner', 'GET', base) == saved
    assert api('owner', 'GET', url) == original


def role_card(api, users):
    # The same actor may edit a checklist and be forbidden to comment, or
    # vice versa. A separate board keeps role changes out of other cases.
    made = api('owner', 'POST', '/api/boards', title='Role matrix')
    board = '/api/boards/'+made['_id']
    for actor, role in [('worker','nocomments'), ('commenter','commentonly'), ('silent','readonly')]:
        api('owner', 'POST', board+'/members/'+users[actor]+'/add', action='add', role=role)
    lid = api('owner', 'POST', board+'/lists', title='Tasks')['_id']
    cid = api('owner', 'POST', board+'/lists/'+lid+'/cards', title='Roles',
              swimlaneId=made['defaultSwimlaneId'])['_id']
    return board+'/cards/'+cid


def checklist_roles(api, board, lane, lists, card, users):
    base = role_card(api, users)+'/checklists'
    url = base+'/'+api('worker', 'POST', base, title='Initial')['_id']
    item = url+'/items/'+api('worker', 'POST', url+'/items', title='First')['_id']
    for actor in ('commenter', 'silent'):
        check_denied_mutations(api, actor, base, url)
    api('worker', 'PUT', url, title='Changed')
    api('worker', 'PUT', item, title='Second', isFinished=True)
    saved = api('owner', 'GET', url)
    assert saved['title'] == 'Changed' and saved['items'][0]['title'] == 'Second'
    assert saved['items'][0]['isFinished']
    api('worker', 'DELETE', item)
    assert not api('owner', 'GET', url)['items']
    api('worker', 'DELETE', url)
    assert not api('owner', 'GET', base)


def comment_roles(api, board, lane, lists, card, users):
    base = role_card(api, users)+'/comments'
    key = api('commenter', 'POST', base, comment='Permitted')['_id']
    saved = api('owner', 'GET', base)
    assert len(saved) == 1 and saved[0]['_id'] == key
    for actor in ('worker', 'silent', 'stranger'):
        api(actor, 'POST', base, 403, comment='Denied')
    assert api('owner', 'GET', base) == saved


def checklist_readonly(api, board, lane, lists, card, users):
    base = board+'/cards/'+card+'/checklists'
    check = api('owner', 'POST', base, title='Read only', items=['First'])['_id']
    url = base+'/'+check
    board_id = board.rsplit('/', 1)[1]
    with sqlite3.connect(api.db) as db:
        assert db.execute('UPDATE board_members SET isReadOnly=1 WHERE boardId=? AND userId=?',
                          (board_id, users['worker'])).rowcount == 1
    try:
        check_denied_mutations(api, 'worker', base, url)
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('UPDATE board_members SET isReadOnly=0 WHERE boardId=? AND userId=?',
                       (board_id, users['worker']))
    api('worker', 'DELETE', url)


def import_placement(api, board, lane, lists, card, users):
    import io
    import json
    from urllib.parse import urlencode
    import zipfile
    bid = board.split('/')[-1]
    lid = lists.split('/')[-1]
    _, foreign_path, foreign_card = private_card(api, 'Private anchor')
    foreign_list = foreign_path.split('/')[-2]
    with sqlite3.connect(api.db) as db:
        foreign_lane = db.execute('SELECT swimlaneId FROM cards WHERE id=?',(foreign_card,)).fetchone()[0]
    source = dict(cards=[dict(_id='imported',title='Placement check')])
    archive = io.BytesIO()
    with zipfile.ZipFile(archive,'w') as bundle:
        bundle.writestr('wekan.json',json.dumps(source))

    def insert(route, dest):
        target = dict(boardId=bid, **dest)
        if route == 'zip':
            return api.request('POST','/api/import/zip?'+urlencode(target),archive.getvalue(),
                               headers=dict(api.headers['worker'], **{'Content-Type':'application/zip'}))
        return api.request('POST','/_methods/importScoped',[target,source,['sort']],
                           cookie=api.session('worker'),as_json=True)

    def state():
        with sqlite3.connect(api.db) as db:
            return db.execute('SELECT id,boardId,listId,swimlaneId,sort FROM cards ORDER BY id').fetchall()

    for route in ['zip','method']:
        before = state()
        for key, wrong in [('listId',foreign_list),('swimlaneId',foreign_lane),('cardId',foreign_card)]:
            status, _, reply, _ = insert(route,{key:wrong})
            assert status == 404, (route,key,status,reply[:200])
            missing = insert(route,{key:'missing'})
            assert (missing[0],missing[2]) == (status,reply)
        assert state() == before
        # The anchor moves after the initial check. No insert or sort shift may survive.
        with sqlite3.connect(api.db) as db:
            db.execute("CREATE TRIGGER move_import_anchor AFTER INSERT ON cards WHEN NEW.title='Placement check' "
                       f"BEGIN UPDATE cards SET listId='{foreign_list}' WHERE id='{card}'; END")
        try:
            status, _, reply, _ = insert(route,dict(cardId=card))
            assert status == 500, (route,status,reply[:200])
            assert state() == before
        finally:
            with sqlite3.connect(api.db) as db:
                db.execute('DROP TRIGGER move_import_anchor')
        status, _, reply, _ = insert(route,dict(cardId=card, listId=lid, swimlaneId=lane))
        assert status == 200, (route,status,reply[:200])
        created = [row for row in state() if row[0] not in {r[0] for r in before}]
        assert len(created) == 1 and created[0][1:4] == (bid,lid,lane), created
