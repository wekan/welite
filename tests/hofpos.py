"""PositionHistoryBleed through the real card move and changeHistory methods."""
import json
import sqlite3


def position_history(client, database, start, request):
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    writer = dict(userId='actor', isActive=True)
    owner = dict(userId='owner', isActive=True, isAdmin=True)
    boards = ('origin', 'target')
    for collection in ('changeHistory', 'eventlog'):
        client.command({'create': collection})
    for collection, docs in [
        ('users', [dict(_id='actor', username='actor', services=dict(password=password))]),
        ('boards', [dict(_id=k, title=k, permission='private', members=[owner, writer]) for k in boards]),
        ('swimlanes', [dict(_id=k, boardId=k, title='Lane', type='swimlane') for k in boards]),
        ('lists', [dict(_id=k, boardId=k, title='List') for k in boards])]:
        assert client.command({'insert': collection, 'documents': docs})['n'] == len(docs)

    def update(collection, key, **values):
        result = client.command({'update': collection, 'updates': [
            dict(q={'_id': key}, u={'$set': values})]})
        assert result.get('nModified') == 1, (collection, key, result)

    def find(collection, **query):
        return client.command({'find': collection, 'filter': query})['cursor']['firstBatch']

    server = start('1')
    try:
        assert database.exists(), database
        with sqlite3.connect(database) as con:
            marker = con.execute(
                "SELECT count(*) FROM sqlite_master WHERE name='_ferretdb_collections'").fetchone()[0]
        assert marker == 1, (database, marker)
        code, _, data = request('POST', '/users/login', dict(username='actor', password='test-password'))
        assert code == 200, (code, data)
        token = json.loads(data)['token']
        base = '/api/boards/origin/lists/origin/cards'
        code, _, data = request('POST', base, dict(title='Move', swimlaneId='origin'), token)
        assert code == 200, (code, data)
        card = json.loads(data)['_id']
        path = base+'/'+card
        code, headers, _ = request('GET', path, token=token)
        assert code == 200
        move = dict(newBoardId='target', newListId='target', newSwimlaneId='target', moveReason='Ready')
        code, _, data = request('PUT', path, move, token, revision=headers['ETag'])
        assert code == 200, (code, data)
        row, = find('changeHistory', entityId=card, group='position')
        key = row['_id']

        def check(action, expected, board):
            args = [[key]] if action == 'restore' else ['target']
            code, _, data = request('POST', '/_methods/changeHistory.'+action, json.dumps(args).encode(),
                                    cookie='meteor_login_token='+token)
            assert code == expected, (action, code, data)
            current, = client.find('cards', card)
            assert all(current[k] == board for k in ('boardId', 'listId', 'swimlaneId')), current
            history, = client.find('changeHistory', key)
            assert history['undone'] is (board == 'origin'), history
            if expected != 200:
                assert not find('changeHistory', restoredFromId=key)

        for board in boards:
            update('boards', board, members=[owner])
            check('undoLast', 403, 'target')
            update('boards', board, members=[owner, writer])
            update('lists', board, roleExceptions={'normal': {'write': False}})
            check('undoLast', 403, 'target')
            update('lists', board, roleExceptions={})
        check('undoLast', 200, 'origin')
        for board in boards:
            update('boards', board, members=[owner, dict(writer, isReadOnly=True)])
            check('redoLast', 403, 'origin')
            check('restore', 403, 'origin')
            update('boards', board, members=[owner, writer])
        check('redoLast', 200, 'target')
        assert find('eventlog', bleed='PositionHistoryBleed')
    finally:
        server.terminate()
        server.wait(timeout=10)
