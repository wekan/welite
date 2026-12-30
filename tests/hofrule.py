"""RuleLinkBleed checks both REST representations against live FerretDB roles."""
import json

from wire import Regex


def rule_links(client, database, start, request):
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    member = dict(userId='reader', isActive=True)
    for collection in ('rules', 'triggers', 'actions', 'eventlog'):
        client.command({'create': collection})

    def insert(collection, docs):
        assert client.command({'insert': collection, 'documents': docs})['n'] == len(docs)

    insert('users', [dict(_id='reader', username='reader', services=dict(password=password))])
    insert('boards', [
        dict(_id='home', title='Home', permission='private', members=[dict(member, isAdmin=True)]),
        dict(_id='away', title='Away', permission='private', members=[dict(member, isReadOnly=True)]),
        dict(_id='other', title='Other', permission='public', members=[]),
    ])
    for collection, field in [('triggers', 'activityType'), ('actions', 'actionType')]:
        docs = [dict(_id=key, boardId=key, **{field: key}) for key in ('home', 'away', 'other')]
        docs.extend([dict(_id='legacy', **{field: 'unowned'}),
                     dict(_id='typed', boardId=Regex('home', ''), **{field: 'wrong-type'})])
        docs[2]['desc'] = 'Private-marker'
        insert(collection, docs)
    extras = ['away', 'home', 'other', 'legacy', 'typed', Regex('home', ''), 'home']
    insert('rules', [dict(_id='mixed', boardId='home', title='Mixed', triggerId='away',
                          actionId='away', extraTriggerIds=extras, extraActionIds=extras),
                     dict(_id='invalid', boardId='home', title='Invalid',
                          triggerId=Regex('home', ''), actionId='legacy'),
                     dict(_id='local', boardId='home', title='Local rule', triggerId='home',
                          actionId='home', extraActionIds=['other', 'away', 'typed']),
                     dict(_id='foreign', boardId='away', title='Foreign', triggerId='away', actionId='away')])
    server = start('1')
    try:
        status, _, body = request('POST', '/users/login', dict(username='reader', password='test-password'))
        assert status == 200, (status, body[:160])
        token = json.loads(body)['token']
        path = '/api/boards/home/rules'

        def get(suffix=''):
            code, _, data = request('GET', path+suffix, token=token)
            assert code == 200, (code, data[:160])
            return json.loads(data)

        def verify(visible):
            rows = {r['_id']: r for r in get()}
            assert set(rows) == {'mixed', 'invalid', 'local'}
            mixed = rows['mixed']
            assert get('/mixed') == mixed
            assert mixed['trigger'] is None and mixed['extraTriggers'] == [{'activityType': 'home'}]*2, mixed
            assert mixed['action'] == ({'actionType': 'away'} if visible else None), mixed
            assert mixed['extraActions'] == [{'actionType': x} for x in
                                              (['away'] if visible else [])+['home', 'home']], mixed
            assert rows['invalid']['action'] is None and rows['invalid']['trigger'] is None

        verify(True)
        assert request('GET', path+'/foreign', token=token)[0] == 404
        for role in [dict(member, isReadOnly=False, isReadAssignedOnly=True), dict(member, isActive=False),
                     dict(member, userId=Regex('reader', '')), member]:
            changed = client.command({'update': 'boards', 'updates': [
                dict(q={'_id': 'away'}, u={'$set': {'members': [role]}})]})
            assert changed.get('nModified') == 1, (changed, role, client.find('boards', 'away'))
            verify(role == member)
        cookie = 'meteor_login_token='+token
        for suffix in ('?ui=html5', '?ui=html5&view=blocks', '/export?ui=html5&format=json',
                       '/export?ui=html5&format=csv'):
            code, _, data = request('GET', '/b/home/board/rules'+suffix, cookie=cookie)
            assert code == 200 and b'Local rule' in data, (suffix, code, data[:250])
            assert b'Private-marker' not in data and b'wrong-type' not in data, suffix
            if suffix.endswith('json'):
                local, = json.loads(data)['rules']
                assert local['title'] == 'Local rule' and 'extraActions' not in local, local
        assert request('GET', '/api/boards/other/rules', token=token)[0] == 403
        code, _, data = request('GET', '/api/boards/home/export?attachments=false', token=token)
        assert code == 200, (code, data[:160])
        for kind in ('actions', 'triggers'):
            assert [r['_id'] for r in json.loads(data)[kind]] == ['home']
    finally:
        server.terminate()
        server.wait(timeout=10)
