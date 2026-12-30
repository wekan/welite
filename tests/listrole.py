"""Whole-list grants against live FerretDB roles and list exceptions."""


import sqlite3

from layout import Forms
from signin import signed_in


def check(client, board, find, request, ids, tokens, revision, database):
    board_id, _, columns = board('owner', 'List permissions', ['Tasks'])
    column = columns['Tasks']
    path = '/api/boards/%s/lists/%s' % (board_id, column)
    [original] = find('boards', dict(_id=board_id))
    members = original['members']
    role_id = 'list-editor'
    setting = 'tableVisibilityMode-allowInstanceEditing'

    def change(collection, key, **values):
        result = client.command({'update': collection, 'updates': [
            dict(q={'_id': key}, u={'$set': values})]})
        assert result['n'] == 1, result
        [actual] = find(collection, dict(_id=key))
        assert all(actual.get(k) == v for k, v in values.items()), (collection, values, actual)

    def member(**flags):
        change('boards', board_id, members=members)
        change('boards', board_id, members=members + [dict(userId=ids['other'], **flags)])

    def rule(role, allowed):
        # Clear the previous map even when only the role key changes.
        change('lists', column, roleExceptions={})
        rules = {role: dict(write=allowed)}
        change('lists', column, roleExceptions=rules)
        assert find('lists', dict(_id=column))[0]['roleExceptions'] == rules

    def edit(title, expected):
        before = find('lists', dict(_id=column))[0]
        code, _, reply = request('PUT', path, dict(title=title), token=tokens['other'],
                                 as_json=True, revision=revision(path))
        assert code == expected, (title, code, reply)
        after = find('lists', dict(_id=column))[0]
        if expected == 200:
            assert after['title'] == title
        else:
            assert before == after, title

    assert client.command({'insert': 'customBoardRoles', 'documents': [
        dict(_id=role_id, capabilities=dict(write=True, seesAllCards=True))]})['n'] == 1
    member(isActive=True, customRoleId=role_id, isReadOnly=True)
    rule('read-only', False)
    edit('Custom editor', 200)
    rule('custom:' + role_id, False)
    edit('Custom denial', 403)
    assert request('POST', path + '/archive', token=tokens['other'])[0] == 403
    assert request('DELETE', path, token=tokens['other'])[0] == 403
    rule('custom:' + role_id, True)
    member(isActive=True, customRoleId=role_id)
    edit('Custom grant', 200)
    # A role can be withdrawn between the first check and the final write.
    with sqlite3.connect(database) as db:
        tables = {name: '"' + table.replace('"', '""') + '"' for name, table in
                  db.execute('SELECT name, table_name FROM _ferretdb_collections')}
        db.execute('CREATE TRIGGER revoke_list_editor AFTER UPDATE ON ' + tables['lists'] +
                   ' BEGIN UPDATE ' + tables['customBoardRoles'] +
                   " SET _ferretdb_sjson=jsonb_set(_ferretdb_sjson,'$.capabilities.write',json('false')); END")
    try:
        edit('Revoked during edit', 500)
        assert find('customBoardRoles', dict(_id=role_id))[0]['capabilities']['write'] is True
    finally:
        with sqlite3.connect(database) as db:
            db.execute('DROP TRIGGER revoke_list_editor')
    edit('Role available again', 200)
    for caps in [dict(write=False, seesAllCards=True), dict(write=True, seesAllCards=False),
                 dict(write=True), dict(write=1, seesAllCards=True)]:
        change('customBoardRoles', role_id, capabilities=caps)
        edit('Insufficient board capability', 403)
    change('customBoardRoles', role_id, capabilities=dict(write=True, seesAllCards=True))
    # A custom editor with read-only fallback can restore a deleted list.
    # A token from the old page cannot override a new list restriction.
    member(isActive=True, customRoleId=role_id, isReadOnly=True)
    assert request('DELETE', path, token=tokens['other'])[0] == 200
    [deleted] = find('lists', dict(_id=column))
    assert deleted['deleteBatchId']

    agent = 'shared-http-test'
    session = signed_in(request('POST', '/sign-in', dict(username='other', password='test-password'), agent=agent))

    def restore_forms():
        code, _, body = request('GET', '/board?id='+board_id+'&view=all&sessionId='+session, agent=agent)
        assert code == 200, (code, body[:100])
        page = Forms()
        page.feed(body.decode())
        return [fields for action, fields in page.forms
                if action == '/board/restore-list' and fields.get('listId') == column]

    [fields] = restore_forms()
    rule('custom:' + role_id, False)
    assert not restore_forms()
    assert request('POST', '/board/restore-list', fields, agent=agent)[0] == 403
    assert find('lists', dict(_id=column))[0]['deleteBatchId'] == deleted['deleteBatchId']
    rule('custom:' + role_id, True)
    [fields] = restore_forms()
    assert request('POST', '/board/restore-list', fields, agent=agent)[0] == 302
    assert not find('lists', dict(_id=column))[0].get('deletedAt')
    print('PASS: shared list restoration checks current role exceptions after the form was issued')
    member(isActive=True, customRoleId=role_id, isNormalAssignedOnly=True)
    edit('Assignment restriction', 403)
    member(isActive=True, customRoleId=role_id, isReadAssignedOnly=True)
    edit('Read assignment restriction', 403)
    member(isActive=True, isReadOnly=1)
    edit('Invalid role flag', 403)
    assert client.command({'delete': 'customBoardRoles', 'deletes': [
        dict(q={'_id': role_id}, limit=1)]})['n'] == 1
    member(isActive=True, customRoleId=role_id, isReadOnly=True)
    rule('read-only', True)
    edit('Read-only fallback', 403)
    member(isActive=True, customRoleId=role_id)
    rule('normal', False)
    edit('Normal fallback denied', 403)
    rule('normal', True)
    edit('Normal fallback', 200)
    print('PASS: whole-list access uses live custom capabilities, assigned flags and fallback list exceptions')

    change('boards', board_id, members=members, permission='public', allowsInstanceEditing=True)
    rule('signed-in', True)
    edit('Missing instance setting', 403)
    assert client.command({'insert': 'tableVisibilityModeSettings', 'documents': [
        dict(_id=setting, booleanValue=True)]})['n'] == 1
    try:
        member(isActive=False)
        edit('Removed member', 403)
        member(isActive=True, isReadOnly=True)
        edit('Limited member', 403)
        change('boards', board_id, members=members, permission='private')
        edit('Private board', 403)
        change('boards', board_id, permission='instance', allowsInstanceEditing=False)
        edit('Board opt-out', 403)
        change('boards', board_id, allowsInstanceEditing=True)
        rule('signed-in', False)
        edit('Signed-in denial', 403)
        rule('signed-in', True)
        change('tableVisibilityModeSettings', setting, booleanValue=False)
        edit('Instance opt-out', 403)
        change('tableVisibilityModeSettings', setting, booleanValue=True)
        edit('Instance editor', 200)
        joined = find('boards', dict(_id=board_id))[0]['members']
        [editor] = [m for m in joined if m['userId'] == ids['other']]
        assert editor['isActive'] and not editor.get('isAdmin'), editor
        change('tableVisibilityModeSettings', setting, booleanValue=False)
        edit('Joined editor', 200)
    finally:
        client.command({'delete': 'tableVisibilityModeSettings', 'deletes': [dict(q={'_id': setting}, limit=1)]})
    print('PASS: instance editing needs both grants and cannot override removal or a list denial')
