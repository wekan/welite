"""History mutations and their undo flags must commit together."""
import json
import sqlite3
import time

import view


def run(request, auth, board, lane, list_id, card, database, cookie_value):
    user = json.loads(request('GET', '/api/user', headers=auth)[2])['_id']
    login = request('POST', '/sign-in', {'username': 'owner', 'password': 'test-password'})
    cookie = 'meteor_login_token='+cookie_value(login[3], 'meteor_login_token')

    url = ('/api/attachment/upload?boardId='+board+'&swimlaneId='+lane+
           '&listId='+list_id+'&cardId='+card+'&fileName=test.png&fileType=image/png')
    image = (view.ROOT/'public/achr192.png').read_bytes()
    status, _, reply, _ = request('POST', url, image, headers={**auth, 'Content-Type': 'image/png'})
    assert status == 200, reply
    cover = json.loads(reply)['attachmentId']

    source_id = 'fixture'

    def replay(action, expected):
        status, _, reply, _ = request('POST', '/_methods/changeHistory.'+action,
                                      [source_id if action == 'restore' else board],
                                      cookie=cookie, as_json=True)
        assert status == expected, (field, action, status, reply)
        if expected == 403:
            assert json.loads(reply)['error'] == 'not-authorized'
        elif expected == 409:
            assert json.loads(reply)['error'] == 'history-conflict'
        else:
            assert json.loads(reply)['result'][{'undoLast': 'undone', 'redoLast': 'redone',
                                                'restore': 'restored'}[action]]

    def fixture(field, group, old, new, kind='card', identity=None, batch=None, removed=None):
        row = dict(_id='fixture', boardId=board, cardId='' if kind in ('list', 'board', 'swimlane') else card,
                   entityId=identity or (card if kind == 'card' else board), entityType=kind,
                   userId=user, group=group, listId=list_id, swimlaneId=lane, changeType='edited',
                   createdAt=int(time.time()*1000), undone=False, superseded=False, isCheckpoint=False,
                   previousContent=dict(field=field, value=old), newContent=dict(field=field, value=new))
        if field in ('vote.end', 'poker.end'):
            row['newContent']['isDate'] = row['previousContent']['isDate'] = True
        if removed is not None:
            row.update(changeType='removed', previousContent=dict(document=removed), newContent=None)
        if batch is not None:
            row['newContent'].update(batch)
        if group == 'position':
            row.update(previousContent=old, newContent=new)
        row['$s'] = view.schema(row)['$s']
        with sqlite3.connect(database) as db:
            db.execute('CREATE TABLE IF NOT EXISTS _wl_change_history(id TEXT PRIMARY KEY, boardId TEXT '
                       'NOT NULL,userId TEXT NOT NULL,integrityHash TEXT NOT NULL,document TEXT NOT NULL)')
            db.execute('DELETE FROM _wl_change_history')
            db.execute('INSERT INTO _wl_change_history(id,boardId,userId,integrityHash,document) '
                       'VALUES(?,?,?,?,?)', ('fixture', board, user, '0'*64, json.dumps(row)))

    def blocked_history(action, mode):
        with sqlite3.connect(database) as db:
            before = db.execute("SELECT document FROM _wl_change_history WHERE id='fixture'").fetchone()
            db.execute("CREATE TRIGGER blocked_history BEFORE UPDATE ON _wl_change_history "
                       "WHEN OLD.id='fixture' BEGIN SELECT RAISE("+mode+"); END")
        try:
            replay(action, 409)
            with sqlite3.connect(database) as db:
                assert db.execute("SELECT document FROM _wl_change_history WHERE id='fixture'").fetchone() == before
        finally:
            with sqlite3.connect(database) as db:
                db.execute('DROP TRIGGER blocked_history')

    def failed_replay(action, trigger, saved):
        def history(db):
            return db.execute('SELECT id,document FROM _wl_change_history ORDER BY id').fetchall()
        before = saved()
        with sqlite3.connect(database) as db:
            entries = history(db)
            db.execute('CREATE TRIGGER blocked_replay '+trigger)
        try:
            replay(action, 409)
            assert saved() == before, (field, action)
            with sqlite3.connect(database) as db:
                assert history(db) == entries
        finally:
            with sqlite3.connect(database) as db:
                db.execute('DROP TRIGGER blocked_replay')

    def check_restore(saved, expected, revoke):
        for failure in ('IGNORE', "ABORT,'history unavailable'"):
            failed_replay('restore', 'BEFORE INSERT ON _wl_change_history BEGIN SELECT RAISE('+failure+'); END', saved)
        failed_replay('restore', 'AFTER INSERT ON _wl_change_history BEGIN '
                      'DELETE FROM _wl_change_history WHERE id=NEW.id; END', saved)
        failed_replay('restore', 'AFTER INSERT ON _wl_change_history BEGIN '+revoke+' END', saved)
        replay('restore', 200)
        assert saved() == expected, (field, saved(), expected)
        with sqlite3.connect(database) as db:
            [(row,)] = db.execute("SELECT document FROM _wl_change_history WHERE id<>'fixture'").fetchall()
            history = json.loads(row)
            assert history['changeType'] == 'restored' and history['restoredFromId'] == 'fixture', history
            assert history['previousContent'] != history['newContent']

    for field, group, old, new in [
            ('title', 'title', 'Old', 'Current'),
            ('description', 'description', 'Previous', 'Current'),
            ('color', 'title', 'green', 'red'),
            ('showListOnMinicard', 'title', False, True),
            ('isOvertime', 'dates', False, True),
            ('dueComplete', 'dates', False, True),
            ('spentTime', 'dates', 1.25, 2.75),
            ('archived', 'lifecycle', False, True),
            ('vote', 'customFields', {'question': 'Old'}, {'question': 'Current'}),
            ('poker', 'customFields', {'estimation': 3}, {'estimation': 8}),
            ('coverId', 'attachments', '', cover)]:
        meta = field in ('vote', 'poker')
        column = 'extra_json' if meta else field
        fixture(field, group, old, new)
        with sqlite3.connect(database) as db:
            db.execute('UPDATE cards SET archived=0,archivedAt=NULL WHERE id=?', (card,))
            db.execute('UPDATE cards SET '+column+'=? WHERE id=?',
                       (json.dumps({field: new, 'keep': True}) if meta else new, card))

        def verify(value, undone):
            with sqlite3.connect(database) as db:
                current, location = db.execute('SELECT '+column+',listId FROM cards WHERE id=?',
                                               (card,)).fetchone()
                assert location == list_id
                assert (json.loads(current) == {field: value, 'keep': True} if meta else current == value)
                assert db.execute("SELECT json_extract(document,'$.undone') FROM _wl_change_history "
                                  "WHERE id='fixture'").fetchone() == (undone,)

        def conflict(action, value, undone):
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER move_on_replay AFTER UPDATE OF '+column+' ON cards '
                           "BEGIN UPDATE cards SET listId='moved' WHERE id=NEW.id; END")
            try:
                replay(action, 409)
                verify(value, undone)
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER move_on_replay')

        blocked_history('undoLast', "ABORT,'history unavailable'")
        verify(new, False)
        conflict('undoLast', new, False)
        replay('undoLast', 200)
        verify(old, True)
        conflict('restore', old, True)
        def current_field():
            with sqlite3.connect(database) as db:
                return db.execute('SELECT '+column+',listId FROM cards WHERE id=?', (card,)).fetchone()
        failed_replay('restore', 'BEFORE INSERT ON _wl_change_history BEGIN SELECT RAISE(IGNORE); END',
                      current_field)
        failed_replay('restore', 'BEFORE UPDATE OF '+column+' ON cards BEGIN SELECT RAISE(IGNORE); END',
                      current_field)
        failed_replay('restore', "AFTER INSERT ON _wl_change_history BEGIN UPDATE cards SET listId='moved'; END",
                      current_field)
        failed_replay('redoLast', 'BEFORE UPDATE OF '+column+' ON cards BEGIN SELECT RAISE(IGNORE); END',
                      current_field)
        blocked_history('redoLast', 'IGNORE')
        verify(old, True)
        conflict('redoLast', old, True)
        replay('redoLast', 200)
        verify(new, False)
        replay('undoLast', 200)
        replay('restore', 200)
        verify(new, True)
        with sqlite3.connect(database) as db:
            assert db.execute("SELECT count(*) FROM _wl_change_history WHERE id!='fixture' "
                              "AND json_extract(document,'$.entityId')=?", (card,)).fetchone() == (1,), field
        print('PASS: history checks the current list for', field)


    for field in ('vote.end', 'poker.end'):
        fixture(field, 'customFields', 1704067200000, 1704153600000)
        with sqlite3.connect(database) as db:
            db.execute("UPDATE cards SET extra_json=json_set(extra_json,?,?) WHERE id=?",
                       ('$.'+field, '2024-01-01T00:00:00.000Z', card))

        def deadline():
            with sqlite3.connect(database) as db:
                return db.execute('SELECT json_extract(extra_json,?) FROM cards WHERE id=?',
                                  ('$.'+field, card)).fetchone()[0]

        check_restore(deadline, '2024-01-02T00:00:00.000Z', "UPDATE cards SET listId='moved';")
        print('PASS: atomic deadline restore for', field)

    field = 'position'
    old_position = dict(boardId=board, listId='earlier-list', swimlaneId=lane, sort=1)
    new_position = dict(boardId=board, listId=list_id, swimlaneId=lane, sort=2)
    fixture(field, field, old_position, new_position)
    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO lists(id,boardId,swimlaneId,title,createdAt) "
                   "VALUES('earlier-list',?,?,'Earlier',datetime('now'))", (board, lane))
        db.execute('UPDATE cards SET sort=2 WHERE id=?', (card,))

    def position():
        with sqlite3.connect(database) as db:
            return db.execute('SELECT listId,sort FROM cards WHERE id=?', (card,)).fetchone()

    blocked_history('undoLast', 'IGNORE')
    assert position() == (list_id, 2)
    with sqlite3.connect(database) as db:
        db.execute("CREATE TRIGGER change_head AFTER UPDATE OF listId ON cards BEGIN "
                   "UPDATE _wl_change_history SET document=json_set(document,'$.superseded',json('true')); END")
    replay('undoLast', 409)
    assert position() == (list_id, 2)
    with sqlite3.connect(database) as db:
        db.execute('DROP TRIGGER change_head')
    replay('undoLast', 200)
    assert position() == ('earlier-list', 1)
    blocked_history('redoLast', 'IGNORE')
    assert position() == ('earlier-list', 1)
    replay('redoLast', 200)
    assert position() == (list_id, 2)
    print('PASS: a changed history head or skipped flag update rolls back the card move')

    field = 'backgroundImageURL'
    url = '/cdn/storage/attachments/'+cover
    fixture(field, 'attachments', '', url, 'board')
    with sqlite3.connect(database) as db:
        db.execute("UPDATE cards SET coverId='' WHERE id=?", (card,))
        db.execute('UPDATE boards SET backgroundImageURL=?,backgroundImageId=? WHERE id=?', (url, cover, board))
    blocked_history('undoLast', 'IGNORE')
    with sqlite3.connect(database) as db:
        db.execute('CREATE TRIGGER demote AFTER UPDATE OF backgroundImageURL ON boards BEGIN '
                   'UPDATE users SET isAdmin=0; UPDATE board_members SET isAdmin=0; END')
    replay('undoLast', 409)
    with sqlite3.connect(database) as db:
        assert db.execute('SELECT backgroundImageURL,backgroundImageId FROM boards WHERE id=?',
                          (board,)).fetchone() == (url, cover)
        db.execute('DROP TRIGGER demote')
    replay('undoLast', 200)
    replay('redoLast', 200)
    replay('undoLast', 200)

    def background():
        with sqlite3.connect(database) as db:
            return db.execute('SELECT backgroundImageURL,backgroundImageId FROM boards WHERE id=?', (board,)).fetchone()

    check_restore(background, (url, cover), "UPDATE users SET isAdmin=0; UPDATE board_members SET isAdmin=0;")
    with sqlite3.connect(database) as db:
        db.execute("UPDATE boards SET backgroundImageURL='',backgroundImageId='' WHERE id=?", (board,))
    print('PASS: history checks board administration during background changes')

    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO checklists(id,boardId,cardId,title,sort,createdAt,modifiedAt) "
                   "VALUES('steps',?,?,'Steps',1,datetime('now'),datetime('now'))", (board, card))
        db.execute("INSERT INTO checklist_items(id,boardId,cardId,checklistId,title,sort,modifiedAt) "
                   "VALUES('step',?,?,'steps','Step',1,datetime('now'))", (board, card))
        db.execute("INSERT INTO card_comments(id,boardId,cardId,userId,text,createdAt,modifiedAt) "
                   "VALUES('note',?,?,?,'Note',datetime('now'),datetime('now'))", (board, card, user))

    for kind, group, table, identity, field in [
            ('list', 'title', 'lists', list_id, 'title'),
            ('swimlane', 'title', 'swimlanes', lane, 'title'),
            ('comment', 'comments', 'card_comments', 'note', 'text'),
            ('checklist', 'checklists', 'checklists', 'steps', 'title'),
            ('checklistItem', 'checklists', 'checklist_items', 'step', 'title'),
            ('attachment', 'attachments', 'attachments', cover, 'name')]:
        def saved():
            with sqlite3.connect(database) as db:
                return db.execute('SELECT '+field+' FROM '+table+' WHERE id=?', (identity,)).fetchone()[0]

        current = saved()
        fixture(field, group, 'Earlier', current, kind, identity)
        blocked_history('undoLast', 'IGNORE')
        assert saved() == current, kind
        replay('undoLast', 200)
        assert saved() == 'Earlier', kind
        blocked_history('redoLast', "ABORT,'history unavailable'")
        assert saved() == 'Earlier', kind
        replay('redoLast', 200)
        assert saved() == current, kind
        if kind in ('comment', 'checklist', 'checklistItem'):
            replay('undoLast', 200)
            failed_replay('restore', 'BEFORE UPDATE ON '+table+' BEGIN SELECT RAISE(IGNORE); END', saved)
            check_restore(saved, current, "UPDATE cards SET listId='moved';")
        print('PASS: history flags and field edits commit together for', kind)

    revoke = 'UPDATE users SET isAdmin=0; UPDATE board_members SET isAdmin=0,isActive=0;'
    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO board_labels(boardId,id,color) VALUES(?,'testid','blue')", (board,))
        db.execute("INSERT INTO cards(id,boardId,listId,swimlaneId,userId,dateLastActivity,createdAt,modifiedAt) "
                   "VALUES('edge-target',?,?,?,?,'now','now','now')", (board, list_id, lane, user))
    for field, group, table, key, item in [
            ('members', 'members', 'card_members', 'userId', user),
            ('assignees', 'assignees', 'card_assignees', 'userId', user),
            ('labelIds', 'labels', 'card_labels', 'labelId', 'testid'),
            ('requesters', 'members', None, None, user),
            ('assigners', 'assignees', None, None, user),
            ('cardDependencies', 'dependencies', 'card_dependencies', 'targetCardId', 'edge-target')]:
        with sqlite3.connect(database) as db:
            if table:
                db.execute('DELETE FROM '+table+' WHERE cardId=?', (card,))
            else:
                db.execute("UPDATE cards SET extra_json=json_remove(extra_json,?) WHERE id=?", ('$.'+field, card))
        value = [item] if field != 'cardDependencies' else [dict(cardId=item, type='blocks')]
        fixture(field, group, [], value)

        def saved_ids():
            with sqlite3.connect(database) as db:
                if table:
                    return [row[0] for row in db.execute('SELECT '+key+' FROM '+table+' WHERE cardId=?', (card,))]
                return json.loads(db.execute('SELECT extra_json FROM cards WHERE id=?', (card,)).fetchone()[0]).get(field, [])

        assert saved_ids() == []
        ignored = 'INSERT ON '+table if table else 'UPDATE OF extra_json ON cards'
        failed_replay('restore', 'BEFORE '+ignored+' BEGIN SELECT RAISE(IGNORE); END', saved_ids)
        invalid = "UPDATE cards SET listId='moved';"
        if field == 'cardDependencies':
            invalid = "UPDATE cards SET archived=1 WHERE id='edge-target';"
        if field in ('requesters', 'assigners'):
            invalid = 'UPDATE boards SET settings_json=\'{"allowsRequestedBy":false,"allowsAssignedBy":false}\';'
        check_restore(saved_ids, [item], invalid)
        fixture(field, group, [], value)
        failed_replay('undoLast', 'AFTER UPDATE ON _wl_change_history BEGIN '+revoke+' END', saved_ids)
        replay('undoLast', 200)
        assert not saved_ids()
        replay('redoLast', 200)
        assert saved_ids() == [item]
        replay('undoLast', 200)
        print('PASS: atomic restore, undo and redo for', field)

    for kind, table, identity, field in [('list', 'lists', list_id, 'title'),
                                         ('list', 'lists', list_id, 'color'),
                                         ('swimlane', 'swimlanes', lane, 'title'),
                                         ('list', 'lists', list_id, 'wipLimit')]:
        wip = field == 'wipLimit'
        columns = 'wip_value,wip_enabled,wip_soft' if wip else field
        old, new = (dict(value=2, enabled=True, soft=False), dict(value=4, enabled=True, soft=True)) if wip else (
            ('blue', 'green') if field == 'color' else ('Old title', 'New title'))
        def read_container():
            with sqlite3.connect(database) as db:
                result = db.execute('SELECT '+columns+' FROM '+table+' WHERE id=?', (identity,)).fetchone()
                return dict(zip(('value', 'enabled', 'soft'), result)) if wip else result[0]

        fixture(field, 'title', old, new, kind, identity)
        with sqlite3.connect(database) as db:
            if wip:
                db.execute('UPDATE lists SET wip_value=4,wip_enabled=1,wip_soft=1 WHERE id=?', (identity,))
            else:
                db.execute('UPDATE '+table+' SET '+field+'=? WHERE id=?', (new, identity))
        failed_replay('undoLast', 'BEFORE UPDATE ON '+table+' BEGIN SELECT RAISE(IGNORE); END', read_container)
        failed_replay('undoLast', 'AFTER UPDATE ON _wl_change_history BEGIN '+revoke+' END', read_container)
        replay('undoLast', 200)
        assert read_container() == old
        blocked_history('redoLast', 'IGNORE')
        check_restore(read_container, new, revoke)
        print('PASS: atomic restore, live permissions and history flags for', kind, field)

    field = 'archived'
    for kind, table, identity, children in [('list', 'lists', list_id, []),
                                            ('swimlane', 'swimlanes', lane, []),
                                            ('swimlane', 'swimlanes', lane, ['earlier-list'])]:
        with sqlite3.connect(database) as db:
            db.execute("UPDATE lists SET type=? WHERE id=?", ('template-list' if kind == 'list' else 'list', list_id))
            if children:
                db.execute("UPDATE swimlanes SET type='template-swimlane' WHERE id=?", (lane,))
        batch = dict(archiveLists=children, archiveCards=[card])
        fixture(field, 'lifecycle', False, True, kind, identity, batch)

        def archived():
            with sqlite3.connect(database) as db:
                states = [db.execute('SELECT archived,archivedAt FROM '+name+' WHERE id=?', (item,)).fetchone()
                          for name, item in [(table, identity), ('cards', card)] + [('lists', c) for c in children]]
                assert len(set(states)) == 1, states
                flag, timestamp = states[0]
                assert bool(flag) == bool(timestamp), states
                return flag

        assert archived() == 0
        failed_replay('restore', 'BEFORE UPDATE OF archived ON cards BEGIN SELECT RAISE(IGNORE); END', archived)
        if children:
            failed_replay('restore', 'BEFORE UPDATE OF archived ON lists BEGIN SELECT RAISE(IGNORE); END', archived)
        check_restore(archived, 1, revoke)
        fixture(field, 'lifecycle', False, True, kind, identity, batch)
        failed_replay('undoLast', 'AFTER UPDATE ON _wl_change_history BEGIN '+revoke+' END', archived)
        replay('undoLast', 200)
        assert archived() == 0
        replay('redoLast', 200)
        assert archived() == 1
        replay('undoLast', 200)
        assert archived() == 0
    with sqlite3.connect(database) as db:
        db.execute("UPDATE swimlanes SET type='swimlane' WHERE id=?", (lane,))
    print('PASS: list, swimlane and template archive batches roll back with their history records')

    field = 'customFields'
    old = [dict(_id='fixture-field', value='Earlier')]
    new = [dict(_id='fixture-field', value='Current')]
    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO custom_fields(id,name,type,modifiedAt) VALUES('fixture-field','Test','text','now')")
        db.execute("INSERT INTO custom_field_boards(customFieldId,boardId) VALUES('fixture-field',?)", (board,))
        db.execute("DELETE FROM card_custom_field_values WHERE cardId=?", (card,))
        db.execute("INSERT INTO card_custom_field_values VALUES(?,'fixture-field','Current')", (card,))

    def read_fields():
        with sqlite3.connect(database) as db:
            assert db.execute('SELECT listId FROM cards WHERE id=?', (card,)).fetchone() == (list_id,)
            return db.execute('SELECT customFieldId,value FROM card_custom_field_values WHERE cardId=?', (card,)).fetchall()

    fixture(field, field, old, new, identity='wrong-card')
    replay('restore', 403)
    assert read_fields() == [('fixture-field', 'Current')]
    fixture(field, field, old, new)
    move = ("UPDATE cards SET listId='earlier-list' WHERE id=(SELECT cardId "
            "FROM card_custom_field_values WHERE customFieldId='fixture-field');")
    failed_replay('undoLast', 'AFTER UPDATE ON _wl_change_history BEGIN '+move+' END', read_fields)
    failed_replay('undoLast', "AFTER UPDATE ON _wl_change_history BEGIN DELETE FROM custom_field_boards WHERE customFieldId='fixture-field'; END", read_fields)
    failed_replay('undoLast', 'BEFORE INSERT ON card_custom_field_values BEGIN SELECT RAISE(IGNORE); END', read_fields)
    replay('undoLast', 200)
    assert read_fields() == [('fixture-field', 'Earlier')]
    blocked_history('redoLast', 'IGNORE')
    check_restore(read_fields, [('fixture-field', 'Current')], move)
    print('PASS: custom field restore checks current list and field grants through history insertion')

    field = 'document'
    base = dict(boardId=board, cardId=card)
    child = dict(base, _id='restored-child', checklistId='restored-list', sort=1, title='Nested step')
    for kind, table, group, document in [
            ('comment', 'card_comments', 'comments', dict(base, _id='restored-comment', userId=user, text='Note')),
            ('checklistItem', 'checklist_items', 'checklists',
             dict(base, _id='restored-step', checklistId='steps', sort=2, title='Step')),
            ('checklist', 'checklists', 'checklists',
             dict(base, _id='restored-list', title='Restored', sort=3, items=[child]))]:
        identity = document['_id']
        fixture(field, group, None, None, kind, identity, removed=document)

        def child_state():
            with sqlite3.connect(database) as db:
                rows = db.execute('SELECT id FROM '+table+' WHERE cardId=? AND id=?', (card, identity)).fetchall()
                if kind == 'checklist':
                    rows += db.execute('SELECT id FROM checklist_items WHERE cardId=? AND checklistId=?',
                                       (card, identity)).fetchall()
                return [r[0] for r in rows]

        expected = [identity]
        if kind == 'checklist':
            expected.append(child['_id'])
            failed_replay('restore', 'BEFORE INSERT ON checklist_items BEGIN SELECT RAISE(IGNORE); END', child_state)
        failed_replay('restore', 'BEFORE INSERT ON '+table+' BEGIN SELECT RAISE(IGNORE); END', child_state)
        check_restore(child_state, expected, revoke)
        fixture(field, group, None, None, kind, identity, removed=document)
        with sqlite3.connect(database) as db:
            db.execute("UPDATE _wl_change_history SET document=json_set(document,'$.undone',json('true'))")
        failed_replay('redoLast', 'BEFORE DELETE ON '+table+' BEGIN SELECT RAISE(IGNORE); END', child_state)
        replay('redoLast', 200)
        assert not child_state()
        replay('undoLast', 200)
        assert child_state() == expected
        print('PASS: deleted', kind, 'and history commit together')

    field = 'checklistCard'
    fixture(field, 'checklists', 'original-card', card, 'checklist', 'steps')
    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO cards(id,boardId,listId,swimlaneId,userId,dateLastActivity,createdAt,modifiedAt) "
                   "SELECT 'original-card',boardId,listId,swimlaneId,userId,dateLastActivity,createdAt,modifiedAt "
                   "FROM cards WHERE id=?", (card,))

    def checklist_owner(expected):
        with sqlite3.connect(database) as db:
            assert db.execute("SELECT cardId FROM checklists WHERE id='steps'").fetchone() == (expected,)
            assert db.execute("SELECT cardId FROM checklist_items WHERE id='step'").fetchone() == (expected,)
            assert db.execute("SELECT listId FROM cards WHERE id='original-card'").fetchone() == (list_id,)

    blocked_history('undoLast', 'IGNORE')
    checklist_owner(card)
    with sqlite3.connect(database) as db:
        db.execute("CREATE TRIGGER switch_list AFTER UPDATE OF cardId ON checklists BEGIN "
                   "UPDATE cards SET listId='earlier-list' WHERE id=NEW.cardId; END")
    replay('undoLast', 409)
    checklist_owner(card)
    with sqlite3.connect(database) as db:
        db.execute('DROP TRIGGER switch_list')
    replay('undoLast', 200)
    checklist_owner('original-card')
    blocked_history('redoLast', 'IGNORE')
    checklist_owner('original-card')
    replay('redoLast', 200)
    checklist_owner(card)
    replay('undoLast', 200)

    def transfer_state():
        with sqlite3.connect(database) as db:
            return (db.execute("SELECT cardId FROM checklists WHERE id='steps'").fetchone()[0],
                    db.execute("SELECT cardId FROM checklist_items WHERE id='step'").fetchone()[0])

    for table in ('checklists', 'checklist_items'):
        failed_replay('restore', 'BEFORE UPDATE ON '+table+' BEGIN SELECT RAISE(IGNORE); END', transfer_state)
    check_restore(transfer_state, (card, card), "UPDATE cards SET listId='moved' WHERE id='original-card';")
    checklist_owner(card)
    with sqlite3.connect(database) as db:
        db.execute("INSERT INTO checklists(id,boardId,cardId,title,sort,createdAt,modifiedAt) "
                   "VALUES('other-steps',?,'original-card','Other steps',1,datetime('now'),datetime('now'))", (board,))
    field = 'checklistPosition'
    original = dict(cardId='original-card', checklistId='other-steps', sort=2.5)
    destination = dict(cardId=card, checklistId='steps', sort=1)
    fixture(field, 'checklists', original, destination, 'checklistItem', 'step')

    def item_state():
        with sqlite3.connect(database) as db:
            return db.execute("SELECT cardId,checklistId,sort FROM checklist_items WHERE id='step'").fetchone()

    replay('undoLast', 200)
    assert item_state() == ('original-card', 'other-steps', 2.5)
    failed_replay('restore', 'BEFORE UPDATE ON checklist_items BEGIN SELECT RAISE(IGNORE); END', item_state)
    check_restore(item_state, (card, 'steps', 1), "UPDATE checklists SET cardId='moved' WHERE id='steps';")
    print('PASS: checklist transfers recheck both cards and commit the undo flag with all items')

    # Start a real history chain after the synthetic field fixtures.
    with sqlite3.connect(database) as db:
        db.execute('DELETE FROM _wl_change_history')
    assert request('DELETE', '/api/attachment/delete/'+cover, headers=auth)[0] == 200
    with sqlite3.connect(database) as db:
        removed = db.execute("SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                              "AND json_extract(document,'$.changeType')='removed'", (cover,)).fetchone()
        assert removed, db.execute('SELECT document FROM _wl_change_history').fetchall()
        removed, = removed
    source_id = removed
    def attachment_state():
        with sqlite3.connect(database) as db:
            assert db.execute('SELECT listId FROM cards WHERE id=?', (card,)).fetchone() == (list_id,)
            return tuple(db.execute('SELECT count(*) FROM '+table+' WHERE id=?', (cover,)).fetchone()[0]
                         for table in ('attachments', '_wl_removed_attachments'))

    assert attachment_state() == (0, 1)
    for trigger in ["AFTER INSERT ON attachments BEGIN UPDATE cards SET listId='moved' WHERE id=NEW.cardId; END",
                    'BEFORE INSERT ON attachments BEGIN SELECT RAISE(IGNORE); END',
                    'BEFORE DELETE ON _wl_removed_attachments BEGIN SELECT RAISE(IGNORE); END',
                    'BEFORE INSERT ON _wl_change_history BEGIN SELECT RAISE(IGNORE); END']:
        failed_replay('restore', trigger, attachment_state)
        assert request('GET', '/api/attachment/download/'+cover, headers=auth)[0] == 404
    replay('restore', 200)
    assert attachment_state() == (1, 0)
    assert request('GET', '/api/attachment/download/'+cover, headers=auth)[0] == 200
    source_id = 'fixture'
    print('PASS: a list change rolls back attachment restoration and allows retry')

    field = 'position'
    target = json.loads(request('POST', '/api/boards', dict(title='Destination', owner=user),
                                headers=auth, as_json=True)[2])
    dest = target['_id']
    dest_lane = target['defaultSwimlaneId']
    dest_list = json.loads(request('POST', '/api/boards/'+dest+'/lists', dict(title='Done'),
                                   headers=auth, as_json=True)[2])['_id']

    def move_state():
        with sqlite3.connect(database) as db:
            location = db.execute("SELECT boardId,swimlaneId,listId,sort,json_extract(extra_json,'$.lastMoveReason') "
                                  "FROM cards WHERE id=?", (card,)).fetchone()
            attachment = db.execute('SELECT boardId,swimlaneId,listId FROM attachments WHERE id=?', (cover,)).fetchone()
            fields = db.execute('SELECT customFieldId,value FROM card_custom_field_values WHERE cardId=?',
                                (card,)).fetchall()
            return location, attachment, fields

    for dest_board, swimlane, column in [(board, lane, 'earlier-list'), (dest, dest_lane, dest_list)]:
        here, _, fields = move_state()
        assert fields
        previous = dict(boardId=here[0], swimlaneId=here[1], listId=here[2], sort=here[3],
                        lastMoveReason=here[4] or '')
        restored = dict(boardId=dest_board, swimlaneId=swimlane, listId=column, sort=7.5, lastMoveReason='Done')
        fixture(field, field, previous, restored)
        failed_replay('restore', 'BEFORE UPDATE ON attachments BEGIN SELECT RAISE(IGNORE); END', move_state)
        failed_replay('restore', 'BEFORE UPDATE OF listId ON cards BEGIN SELECT RAISE(IGNORE); END', move_state)
        failed_replay('restore', 'AFTER INSERT ON _wl_change_history BEGIN UPDATE cards SET sort=99; END', move_state)
        location = (dest_board, swimlane, column)
        check_restore(move_state, (location+(7.5, 'Done'), location, fields if dest_board == board else []), revoke)
        with sqlite3.connect(database) as db:
            record = json.loads(db.execute("SELECT document FROM _wl_change_history WHERE id<>'fixture'").fetchone()[0])
        assert record['isCheckpoint'] and record['boardId'] == dest_board
        assert record['listId'] == column and record['swimlaneId'] == swimlane
        assert record['previousContent'] == previous and record['newContent'] == restored, record
    print('PASS: position restores commit the card, attachment, field cleanup and checkpoint together')

    field = 'deleted'
    base = '/api/boards/'+board+'/lists'
    deleted_list = json.loads(request('POST', base, dict(title='Delete'), headers=auth, as_json=True)[2])['_id']
    path = base+'/'+deleted_list
    def create_card(title):
        return json.loads(request('POST', path+'/cards', dict(title=title, authorId=user, swimlaneId=lane),
                                  headers=auth, as_json=True)[2])['_id']

    deleted_card = create_card('In this batch')
    unrelated = create_card('Already removed')
    with sqlite3.connect(database) as db:
        db.execute("UPDATE cards SET deletedAt=createdAt,deleteBatchId='older' WHERE id=?", (unrelated,))
    assert request('DELETE', path, headers=auth)[0] == 200
    with sqlite3.connect(database) as db:
        source_id, = db.execute("SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                                "AND json_extract(document,'$.changeType')='removed'", (deleted_list,)).fetchone()

    def deleted():
        with sqlite3.connect(database) as db:
            assert db.execute('SELECT deleteBatchId FROM cards WHERE id=?', (unrelated,)).fetchone() == ('older',)
            states = [db.execute('SELECT deletedAt,deletedBy,deleteBatchId FROM '+table+' WHERE id=?',
                                 (item,)).fetchone() for table, item in [('lists', deleted_list), ('cards', deleted_card)]]
            assert states[0] == states[1], states
            return states[0]

    markers = deleted()
    assert all(markers)
    for table in ('lists', 'cards'):
        failed_replay('restore', 'BEFORE UPDATE OF deletedAt ON '+table+' BEGIN SELECT RAISE(IGNORE); END', deleted)
    failed_replay('restore', 'BEFORE INSERT ON _wl_change_history BEGIN SELECT RAISE(IGNORE); END', deleted)
    failed_replay('restore', 'AFTER INSERT ON _wl_change_history BEGIN '+revoke+' END', deleted)
    replay('restore', 200)
    assert deleted() == (None, None, None)
    with sqlite3.connect(database) as db:
        [row] = db.execute("SELECT document FROM _wl_change_history WHERE json_extract(document,'$.restoredFromId')=?",
                           (source_id,)).fetchall()
        restored = json.loads(row[0])
        assert restored['batchId'] == markers[2] and restored['changeType'] == 'added'
    replay('undoLast', 200)
    assert deleted()[2] == markers[2]
    replay('redoLast', 200)
    assert deleted() == (None, None, None)
    print('PASS: list restore and undo/redo preserve other deletion batches and roll back skipped writes')


if __name__ == '__main__':
    view.main(run)
