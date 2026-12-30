"""Profile pointers only select live template destinations owned by the caller."""
import json
import sqlite3


def template_pointers(api, board, lane, lists, card, users):
    uid = users['worker']

    def sql(statement, *values):
        with sqlite3.connect(api.db) as db:
            return db.execute(statement, values).fetchall()

    def profile():
        return json.loads(sql('SELECT profile_json FROM users WHERE id=?', uid)[0][0])

    def ensure(status=200):
        return api.method('worker', 'ensureTemplatesBoard', [], status).get('result')

    def templates():
        return api.method('worker', 'currentBoardTemplates', [], 200)['result']

    api.method(None, 'ensureTemplatesBoard', [], 401)
    original = profile()
    for key in ('templatesBoardId', 'cardTemplatesSwimlaneId', 'listTemplatesSwimlaneId',
                'boardTemplatesSwimlaneId', 'defaultBoardTemplateId', 'defaultBoardTemplateBoardId'):
        path = 'profile.'+key
        for modifier in [{'$set': {path: 'foreign'}}, {'$unset': {path: ''}},
                         {'$rename': {'profile.notes': path}}, {'$set': {path+'.child': 'foreign'}}]:
            api.method('worker', '/users/update', [{'_id': uid}, modifier], 403)
    assert profile() == original

    before = sql('SELECT id FROM boards ORDER BY id')
    sql("""CREATE TRIGGER redirect_lane AFTER UPDATE OF profile_json ON users
           WHEN json_extract(NEW.profile_json,'$.boardTemplatesSwimlaneId') IS NOT NULL
           BEGIN UPDATE swimlanes SET archived=1
           WHERE id=json_extract(NEW.profile_json,'$.boardTemplatesSwimlaneId'); END""")
    try:
        ensure(500)
        assert sql('SELECT id FROM boards ORDER BY id') == before and profile() == original
    finally:
        sql('DROP TRIGGER redirect_lane')

    container = ensure()
    pointers = profile()
    dest = pointers['boardTemplatesSwimlaneId']
    assert container and container == pointers['templatesBoardId'] == ensure()
    assert {row[0] for row in sql("SELECT id FROM swimlanes WHERE boardId=? AND type='template-container' AND archived=0",
                                  container)} == {pointers[k+'TemplatesSwimlaneId'] for k in ('card','list','board')}
    source = api('worker', 'POST', '/api/boards', title='Example')['_id']
    url = '/api/boards/'+source
    api('worker', 'POST', url+'/members/'+users['commenter']+'/add', action='add', isAdmin=False)
    src_lane = sql('SELECT id FROM swimlanes WHERE boardId=?', source)[0][0]
    src_list = api('worker', 'POST', url+'/lists', title='Tasks')['_id']
    src_card = api('worker', 'POST', url+'/lists/'+src_list+'/cards', title='Task', swimlaneId=src_lane)['_id']
    api.method('commenter', 'saveBoardAsTemplate', [source], 403)
    api.method('stranger', 'saveCardAsTemplate', [src_card], 403)
    for name, kind, key in [('saveCardAsTemplate', 'template-card', src_card),
                            ('saveBoardAsTemplate', 'cardType-linkedBoard', source)]:
        api.method(None, name, [key], 401)
        api.method('worker', name, [{}], 400)
        before = sql('SELECT id FROM boards ORDER BY id')
        sql(f"""CREATE TRIGGER invalidate_dest AFTER INSERT ON cards WHEN NEW.type='{kind}'
                BEGIN UPDATE swimlanes SET archived=1 WHERE id=NEW.swimlaneId; END""")
        try:
            api.method('worker', name, [key], 500)
            assert sql('SELECT id FROM boards ORDER BY id') == before
            assert not sql('SELECT id FROM lists WHERE boardId=?', container)
            assert not sql('SELECT id FROM cards WHERE boardId=?', container)
        finally:
            sql('DROP TRIGGER invalidate_dest')
    copies = [api.method('worker', 'saveCardAsTemplate', [src_card], 200)['result'] for _ in range(2)]
    assert len(set(copies)) == 2 and src_card not in copies
    card_lane = pointers['cardTemplatesSwimlaneId']
    [(default,)] = sql('SELECT id FROM lists WHERE boardId=? AND swimlaneId=?', container, card_lane)
    for key in copies:
        assert sql('SELECT title,type,boardId,swimlaneId,listId FROM cards WHERE id=?', key) == [
            ('Task', 'template-card', container, card_lane, default)]
    saved = api.method('worker', 'saveBoardAsTemplate', [source], 200)['result']
    target, link = saved['boardId'], saved['cardId']
    assert sql('SELECT type,permission,slug FROM boards WHERE id=?', target) == [
        ('template-board', 'private', saved['slug'])]
    assert sql('SELECT userId,isActive,isAdmin FROM board_members WHERE boardId=?', target) == [(uid, 1, 1)]
    assert sql('SELECT title FROM cards WHERE boardId=?', target) == [('Task',)]
    api.method('worker', 'saveBoardAsTemplate', [target], 403)
    valid = [dict(id=target, title='Example')]
    assert templates() == valid
    for change, restore, key in [
            ('swimlanes SET archived=1', 'swimlanes SET archived=0', dest),
            ("swimlanes SET type='swimlane'", "swimlanes SET type='template-container'", dest),
            ("swimlanes SET boardId='foreign'", 'swimlanes SET boardId=?', dest),
            ('boards SET archived=1', 'boards SET archived=0', container),
            ("boards SET type='board'", "boards SET type='template-container'", container)]:
        sql('UPDATE '+change+' WHERE id=?', key)
        assert templates() == [], change
        if key == dest:
            api.method('worker', 'saveBoardAsTemplate', [source], 403)
        args = (container, key) if '?' in restore else (key,)
        sql('UPDATE '+restore+' WHERE id=?', *args)
        assert templates() == valid
    for key in (target, container):
        sql('UPDATE board_members SET isAdmin=0 WHERE boardId=? AND userId=?', key, uid)
        assert templates() == []
        sql('UPDATE board_members SET isAdmin=1 WHERE boardId=? AND userId=?', key, uid)
    sql('UPDATE board_members SET isActive=0 WHERE boardId=? AND userId=?', container, uid)
    assert templates() == []
    replacement = ensure()
    assert replacement != container and ensure() == replacement
    assert sql('SELECT boardId,swimlaneId FROM cards WHERE id=?', link) == [(container, dest)]


def shared_templates(client, database, start, request):
    from wire import Regex
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    client.command({'insert': 'users', 'documents': [
        dict(_id='u', username='user', services=dict(password=password))]})
    for collection, item in [
            ('boards', dict(_id='b', type='board', title='Source', permission='private',
                            members=[dict(userId='u', isActive=True, isAdmin=True)])),
            ('swimlanes', dict(_id='s', boardId='b', title='Lane')),
            ('lists', dict(_id='l', boardId='b', swimlaneId='s', title='Tasks')),
            ('cards', dict(_id='c', boardId='b', swimlaneId='s', listId='l', title='Example', userId='u', type='card'))]:
        client.command({'insert': collection, 'documents': [item]})
    server = start('1')
    try:
        status, _, body = request('POST', '/users/login', dict(username='user', password='test-password'))
        assert status == 200, (status, body[:160])
        token = json.loads(body)['token']

        def method(name, args, expected=200):
            status, _, data = request('POST', '/_methods/'+name, json.dumps(args).encode(),
                                      cookie='meteor_login_token='+token)
            assert status == expected, (name, status, data[:160])
            return json.loads(data).get('result')

        def update(collection, key, field, value):
            client.command({'update': collection, 'updates': [
                dict(q=dict(_id=key), u={'$set': {field: value}})]})

        container = method('ensureTemplatesBoard', [])
        assert method('ensureTemplatesBoard', []) == container
        user, = client.find('users', 'u')
        profile = user['profile']
        key = method('saveCardAsTemplate', ['c'])
        copy, = client.find('cards', key)
        assert copy['type'] == 'template-card' and copy['boardId'] == container
        assert copy['swimlaneId'] == profile['cardTemplatesSwimlaneId']
        saved = method('saveBoardAsTemplate', ['b'])
        target, link = saved['boardId'], saved['cardId']
        expected = [dict(id=target, title='Source')]
        assert method('currentBoardTemplates', []) == expected
        update('cards', link, 'linkedId', Regex(target, ''))
        assert method('currentBoardTemplates', []) == []
        update('cards', link, 'linkedId', target)
        lane = profile['boardTemplatesSwimlaneId']
        for value in ('s', Regex(lane, '')):
            update('users', 'u', 'profile.boardTemplatesSwimlaneId', value)
            assert method('currentBoardTemplates', []) == []
            method('saveBoardAsTemplate', ['b'], 403)
        update('users', 'u', 'profile.boardTemplatesSwimlaneId', lane)
        assert method('currentBoardTemplates', []) == expected
    finally:
        server.terminate()
        server.wait(timeout=10)
