"""ListLockBleed checks against live shared list permissions."""
import json
from contextlib import contextmanager

from hofcard import check_denied_mutations


@contextmanager
def locked_board(client, start, request, key):
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    actors = ('owner', 'member')
    members = [dict(userId=key+a, isActive=True, isAdmin=a=='owner') for a in actors]
    for collection, docs in [
        ('users', [dict(_id=key+a, username=key+a, services=dict(password=password)) for a in actors]),
        ('boards', [dict(_id=key, type='board', title='Board', permission='private', members=members)]),
        ('swimlanes', [dict(_id=key, boardId=key, title='Lane')]),
        ('lists', [dict(_id=key+name, boardId=key, swimlaneId=key, title=name,
                        roleExceptions={'normal': {'write': name=='open'}}) for name in ('locked','open')]),
        ('cards', [dict(_id=key, boardId=key, swimlaneId=key, listId=key+'locked',
                        title='Example', userId=key+'member', type='card')])]:
        client.command({'insert': collection, 'documents': docs})
    server = start('1')
    try:
        tokens = {}
        for actor in actors:
            status, _, body = request('POST', '/users/login', dict(username=key+actor, password='test-password'))
            assert status == 200, (status, body[:160])
            tokens[actor] = json.loads(body)['token']

        def api(actor, method, path, expected=200, **fields):
            status, _, body = request(method, path, fields or None, tokens[actor])
            assert status == expected, (actor, method, path, status, body[:160])
            if status == 200 and body:
                return json.loads(body)

        board = '/api/boards/'+key
        base = board+'/cards/'+key+'/checklists'
        url = base+'/'+api('owner', 'POST', base, title='Initial')['_id']
        item = url+'/items/'+api('owner', 'POST', url+'/items', title='First')['_id']
        yield api, board, base, url, item
    finally:
        server.terminate()
        server.wait(timeout=10)


def checklist_writes(client, database, start, request):
    with locked_board(client, start, request, 'edit') as (api, _, base, url, item):
        check_denied_mutations(api, 'member', base, url)
        client.command({'update': 'lists', 'updates': [
            dict(q={'_id': 'editlocked'}, u={'$set': {'roleExceptions': {}}})]})
        api('member', 'PUT', item, isFinished=True)
        assert api('owner', 'GET', url)['items'][0]['isFinished']
        api('member', 'DELETE', item)
        api('member', 'DELETE', url)
        assert not api('owner', 'GET', base)


def stored_list_deletion(client, database, start, request):
    with locked_board(client, start, request, 'remove') as (api, board, _, url, item):
        path = board+'/lists/remove'
        saved = api('owner', 'GET', url)
        for actor in ('owner', 'member'):
            api(actor, 'DELETE', path+'open/cards/remove', 404)
        api('member', 'DELETE', path+'locked/cards/remove', 404)
        assert api('owner', 'GET', url) == saved
        api('owner', 'DELETE', path+'locked/cards/remove')
        assert not client.find('cards', 'remove')
        assert not client.find('checklists', url.split('/')[-1])
        assert not client.find('checklistItems', item.split('/')[-1])


LIST_LOCKS = {'checklistWrites': checklist_writes, 'storedListDeletion': stored_list_deletion}
