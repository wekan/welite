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


def rule_buttons(client, database, start, request):
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    for collection in ('rules', 'triggers', 'actions', 'eventlog'):
        client.command({'create': collection})
    user = 'operator'
    writer = dict(userId=user, isActive=True)
    for collection, docs in [
        ('users', [dict(_id=user, username=user, services=dict(password=password))]),
        ('boards', [dict(_id=k, title=k, permission='private', members=[writer]) for k in ('a', 'b')]),
        ('lists', [dict(_id=k, boardId=k, title='List') for k in ('a', 'b')]),
        ('swimlanes', [dict(_id=k, boardId=k, title='Lane') for k in ('a', 'b')]),
        ('cards', [dict(_id=k, boardId=k, listId=k, swimlaneId=k, title='Task', type='card',
                        color='red', assignees=[user]) for k in ('a', 'b')]),
        ('triggers', [dict(_id='press', boardId='a', activityType='button')]),
        ('actions', [dict(_id='paint', boardId='a', actionType='setColor', selectedColor='blue'),
                     dict(_id='release', boardId='a', actionType='removeAssignee', username='*'),
                     dict(_id='lane', boardId='a', actionType='addSwimlane', swimlaneName='Created')]),
        ('rules', [dict(_id=k, title=k, boardId='a', triggerId='press', actionId=k, enabled=True)
                   for k in ('paint', 'lane')])]:
        assert client.command({'insert': collection, 'documents': docs})['n'] == len(docs)

    def update(collection, key, **values):
        result = client.command({'update': collection, 'updates': [
            dict(q={'_id': key}, u={'$set': values})]})
        assert result.get('nModified') == 1, (collection, key, result)

    server = start('1')
    try:
        status, _, body = request('POST', '/users/login', dict(username=user, password='test-password'))
        assert status == 200
        cookie = 'meteor_login_token='+json.loads(body)['token']

        def press(args, expected):
            code, _, data = request('POST', '/_methods/rules.runButton', json.dumps(args).encode(), cookie=cookie)
            assert code == expected, (args, code, data[:140])
            if code == 200:
                assert json.loads(data)['result'] is True

        def lanes():
            return client.command({'find': 'swimlanes', 'filter': {'title': 'Created'}})['cursor']['firstBatch']

        for key in ('missing', 'b'):
            press(['paint', key], 403)
        assert client.find('cards', 'b')[0]['color'] == 'red'
        update('boards', 'a', members=[dict(writer, isCommentOnly=True)])
        press(['paint', 'a'], 403)
        press(['lane'], 403)
        assert not lanes()
        update('boards', 'a', members=[dict(writer, isNormalAssignedOnly=True, isCommentOnly=False)])
        update('cards', 'a', assignees=[Regex(user, '')])
        press(['paint', 'a'], 403)
        update('cards', 'a', assignees=[user])
        update('lists', 'a', roleExceptions={'normal-assigned-only': {'write': False}})
        press(['paint', 'a'], 403)
        assert client.find('cards', 'a')[0]['color'] == 'red'
        update('lists', 'a', roleExceptions={})
        press(['lane', 'a'], 403)
        update('rules', 'paint', extraActionIds=['lane'])
        press(['paint', 'a'], 403)
        assert not lanes() and client.find('cards', 'a')[0]['color'] == 'red'
        update('rules', 'paint', extraActionIds=[])
        press(['paint', 'a'], 200)
        assert client.find('cards', 'a')[0]['color'] == 'blue'
        # Permission must be evaluated again after a preceding action
        # removes the only assignment that authorized this card.
        update('cards', 'a', color='red')
        update('rules', 'paint', actionId='release', extraActionIds=['paint'])
        press(['paint', 'a'], 200)
        card, = client.find('cards', 'a')
        assert not card.get('assignees') and card['color'] == 'red', card
        press(['paint', 'a'], 403)
        update('boards', 'a', members=[writer])
        update('triggers', 'press', boardId='b')
        press(['lane'], 400)
        update('triggers', 'press', boardId='a')
        update('rules', 'lane', enabled=False)
        press(['lane'], 400)
        update('rules', 'lane', enabled=True)
        press(['lane'], 200)
        assert [row['boardId'] for row in lanes()] == ['a']
        update('cards', 'a', boardId=Regex('a', ''))
        press(['lane', 'a'], 403)
        assert len(lanes()) == 1
        events = client.command({'find': 'eventlog', 'filter': {'bleed': 'RuleButtonBleed'}})['cursor']['firstBatch']
        assert events and all(e['source'] == 'rule:button' for e in events)
    finally:
        server.terminate()
        server.wait(timeout=10)
