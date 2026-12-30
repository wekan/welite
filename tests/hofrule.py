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


def rule_destinations(client, database, start, request):
    """RuleBleed checks the creator and the live actor separately."""
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    for collection in ('rules', 'triggers', 'actions', 'eventlog', 'changeHistory'):
        client.command({'create': collection})
    writer = dict(userId='actor', isActive=True)
    owner = dict(userId='owner', isActive=True, isAdmin=True)
    for collection, docs in [
        ('users', [dict(_id=k, username=k, services=dict(password=password)) for k in ('owner', 'actor')]),
        ('boards', [dict(_id=k, title=k, permission='private', members=[owner, writer] if k != 'private' else [])
                    for k in ('source', 'target', 'private')]),
        ('swimlanes', [dict(_id=k, boardId=k, title='Lane', type='swimlane') for k in ('source', 'target', 'private')]),
        ('lists', [dict(_id=k, boardId='source', title=k) for k in ('Start', 'Inbox', 'Batch')] +
                  [dict(_id=k, boardId=k, title='Inbox') for k in ('target', 'private')])]:
        assert client.command({'insert': collection, 'documents': docs})['n'] == len(docs)

    def update(collection, key, **values):
        result = client.command({'update': collection, 'updates': [
            dict(q={'_id': key}, u={'$set': values})]})
        assert result.get('nModified') == 1, (collection, key, result)

    def find(collection, **query):
        return client.command({'find': collection, 'filter': query})['cursor']['firstBatch']

    server = start('1')
    try:
        tokens = {}
        for user in ('owner', 'actor'):
            code, _, data = request('POST', '/users/login', dict(username=user, password='test-password'))
            assert code == 200
            tokens[user] = json.loads(data)['token']

        def create(kind, dest, expected):
            args = ['source', kind, dict(activityType='createCard', listName='Start'),
                    dict(actionType=kind, boardId=dest, listName='Inbox', swimlaneName='Lane')]
            code, _, data = request('POST', '/_methods/rules.createRule', json.dumps(args).encode(),
                                    cookie='meteor_login_token='+tokens['owner'])
            assert code == expected, (code, data[:160])
            return json.loads(data).get('result')

        def card(title, column='Start'):
            code, _, data = request('POST', '/api/boards/source/lists/'+column+'/cards',
                                    dict(title=title, swimlaneId='source'), tokens['actor'])
            assert code == 200, (code, data[:160])
            return json.loads(data)['_id']

        def position(key, board, column):
            row, = client.find('cards', key)
            assert (row['boardId'], row['listId'], row['swimlaneId']) == (board, column, board), row
            return row.get('sort', 0)

        for kind in ('moveCardToTop', 'moveCardToBottom', 'linkCard', 'moveAllCardsInList', 'sortList'):
            create(kind, 'private', 403)
        assert not any(find(key) for key in ('rules', 'triggers', 'actions'))
        rule = create('linkCard', 'target', 200)
        aid = rule['actionId']
        update('boards', 'target', members=[owner, dict(writer, isReadOnly=True)])
        denied = card('Read only')
        assert not find('cards', linkedId=denied)
        assert find('eventlog', bleed='RuleBleed', source='canary:rule.cross-board-write')
        update('boards', 'target', members=[owner, writer])
        update('lists', 'target', roleExceptions={'normal': {'write': False}})
        locked = card('Locked')
        assert not find('cards', linkedId=locked)
        update('lists', 'target', roleExceptions={})
        original = card('Allowed')
        link, = find('cards', linkedId=original)
        position(link['_id'], 'target', 'target')
        origin = card('Original', 'Inbox')
        code, _, data = request('POST', '/api/boards/source/lists/Start/cards',
                                dict(linkedId=origin, swimlaneId='source'), tokens['actor'])
        assert code == 200, (code, data[:160])
        alias = json.loads(data)['_id']
        assert not find('cards', linkedId=alias)
        flattened, = find('cards', boardId='target', linkedId=origin)
        position(flattened['_id'], 'target', 'target')
        update('actions', aid, boardId=Regex('target', ''))
        assert not find('cards', linkedId=card('Invalid destination type'))
        update('actions', aid, boardId='target', actionType='moveCardToTop')
        top = card('First')
        assert position(top, 'target', 'target') < position(link['_id'], 'target', 'target')
        update('actions', aid, actionType='moveCardToBottom')
        last = card('Last')
        assert position(last, 'target', 'target') > position(link['_id'], 'target', 'target')
        update('lists', 'target', roleExceptions={'normal': {'write': False}})
        position(card('Blocked move'), 'source', 'Start')
        update('lists', 'target', roleExceptions={})
        update('actions', aid, boardId='private')
        position(card('No destination access'), 'source', 'Start')
        assert not find('cards', boardId='private')
        assert client.command({'update': 'actions', 'updates': [
            dict(q={'_id': aid}, u={'$unset': {'boardId': ''}})]})['nModified'] == 1
        position(card('Legacy action'), 'source', 'Inbox')
        first, second = card('One', 'Batch'), card('Two', 'Batch')
        update('cards', first, sort=30)
        update('cards', second, sort=10)
        update('actions', aid, actionType='moveAllCardsInList', fromListName='Batch', boardId='target')
        update('lists', 'target', roleExceptions={'normal': {'write': False}})
        card('Denied bulk')
        for key in (first, second):
            position(key, 'source', 'Batch')
        update('lists', 'target', roleExceptions={})
        update('lists', 'Batch', roleExceptions={'normal': {'write': False}})
        card('Locked source')
        for key in (first, second):
            position(key, 'source', 'Batch')
        update('lists', 'Batch', roleExceptions={})
        card('Permitted bulk')
        assert position(second, 'target', 'target') < position(first, 'target', 'target')
        zulu, alpha = card('Zulu', 'Batch'), card('Alpha', 'Batch')
        update('cards', zulu, sort=10)
        update('cards', alpha, sort=30)
        update('actions', aid, actionType='sortList', sortField='name', listName='Batch', boardId='private')
        card('Denied sort')
        assert position(zulu, 'source', 'Batch') < position(alpha, 'source', 'Batch')
        update('actions', aid, boardId='source')
        update('lists', 'Batch', roleExceptions={'normal': {'write': False}})
        card('Locked sort')
        assert position(zulu, 'source', 'Batch') < position(alpha, 'source', 'Batch')
        update('lists', 'Batch', roleExceptions={})
        card('Permitted sort')
        assert position(alpha, 'source', 'Batch') < position(zulu, 'source', 'Batch')
    finally:
        server.terminate()
        server.wait(timeout=10)
