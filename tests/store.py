"""Attachment upload/download/delete retain metadata while using short digest paths."""
import base64
import io
import json
import sqlite3
import zipfile
from urllib.parse import urlencode
from paths import stored

def run(request,db,session):
    with sqlite3.connect(db) as con:lane,lid=con.execute("SELECT swimlaneId,listId FROM cards WHERE id='card'").fetchone()
    payload=b'bytes\0with\r\nnewlines\xff'
    filename='VeryLongOriginalFileName-日本語.txt'
    body=json.dumps(dict(boardId='protected',swimlaneId=lane,listId=lid,cardId='card',fileName=filename,fileData=base64.b64encode(payload).decode())).encode()
    response=request('POST','/api/attachment/upload?token='+session,body)
    assert response[0]==200,response
    identity=json.loads(response[2])['attachmentId'];path=stored(db,identity)
    assert len(identity)>8 and path.read_bytes()==payload
    downloaded=request('GET','/api/attachment/download/'+identity+'?token='+session)
    assert downloaded[0]==200
    data=json.loads(downloaded[2]);assert data['fileName']==filename and base64.b64decode(data['base64Data'])==payload
    delete_url='/api/attachment/delete/'+identity+'?token='+session
    download_url='/api/attachment/download/'+identity+'?token='+session
    assert request('DELETE',delete_url)[0]==200
    assert request('GET',download_url)[0]==404
    assert path.read_bytes()==payload
    with sqlite3.connect(db) as con:
        removed=con.execute(
            "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
            "AND json_extract(document,'$.changeType')='removed'", (identity,)
        ).fetchone()
    assert removed
    headers={'Cookie':'meteor_login_token='+session}
    history=request('GET','/b/protected/history?card=card&ui=html5',extra_headers=headers)
    assert history[0]==200 and filename.encode() in history[2], history
    restored=request('POST','/_methods/changeHistory.restore',json.dumps([[removed[0]]]).encode(),
                     extra_headers=headers)
    assert restored[0]==200 and json.loads(restored[2])['result']['restored']==1,restored
    downloaded=request('GET',download_url)
    assert downloaded[0]==200 and base64.b64decode(json.loads(downloaded[2])['base64Data'])==payload
    print('PASS: native attachment bytes and Unicode filename survive deletion and History restoration')

    card_url=f'/api/boards/protected/lists/{lid}/cards/card?token={session}'
    def revision(url):
        status, response_headers, body = request('GET', url)
        assert status == 200 and response_headers.get('ETag'), (status, body)
        return {'If-Match': response_headers['ETag']}

    def edit(field, value):
        reply=request('PUT',card_url,json.dumps({field:value}).encode(),extra_headers=revision(card_url))
        assert reply[0]==200,reply

    def replay(method):
        reply=request('POST','/_methods/changeHistory.'+method,json.dumps(['protected']).encode(),
                      extra_headers=headers)
        assert reply[0]==200,reply
        return json.loads(reply[2])['result']

    assert replay('undoLast')['undone']
    assert request('GET', download_url)[0] == 404
    assert path.read_bytes() == payload
    assert replay('redoLast')['redone']
    restored_download = request('GET', download_url)
    assert restored_download[0] == 200
    assert base64.b64decode(json.loads(restored_download[2])['base64Data']) == payload
    print('PASS: native attachment History restore can be undone and redone without losing bytes')

    def value(field):
        with sqlite3.connect(db) as con:
            return con.execute("SELECT "+field+" FROM cards WHERE id='card'").fetchone()[0] or ''

    for field, changed, newer in (
        ('title', 'Native history title', 'New native history title'),
        ('description', 'First line\nSecond line — 日本語', 'Replacement description'),
        ('color', 'red', 'blue'),
    ):
        previous=value(field)
        edit(field,changed)
        assert replay('undoLast')['undone'] and value(field)==previous,field
        assert replay('redoLast')['redone'] and value(field)==changed,field
        assert replay('undoLast')['undone'] and value(field)==previous,field
        edit(field,newer)
        assert not replay('redoLast')['redone'] and value(field)==newer,field
        edit(field,previous)
    print('PASS: native card title, description and color undo/redo, with superseded redo after new edits')

    original_color = value('color')
    edit('color', '#245789')
    edit('color', '')
    with sqlite3.connect(db) as con:
        cleared, = con.execute(
            "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')='card' "
            "AND json_extract(document,'$.newContent.field')='color' "
            "AND json_extract(document,'$.newContent.value')='' ORDER BY rowid DESC LIMIT 1"
        ).fetchone()
    assert replay('undoLast')['undone'] and value('color') == '#245789'
    assert replay('redoLast')['redone'] and value('color') == ''
    edit('color', '#952341')
    restored = request('POST', '/_methods/changeHistory.restore',
                       json.dumps([[cleared]]).encode(), extra_headers=headers)
    assert restored[0] == 200 and json.loads(restored[2])['result']['restored'] == 1, restored
    assert value('color') == ''
    edit('color', original_color)
    print('PASS: native card color clearing can be undone, redone and restored')

    for field, column, changed in (
        ('dueAt', 'dueAt', '2027-01-02T15:04:05Z'),
        ('dueComplete', 'dueComplete', True),
        ('spentTime', 'spentTime', 1.25),
        ('isOverTime', 'isOvertime', True),
    ):
        previous=value(column)
        edit(field,changed)
        recorded=value(column)
        assert recorded!=previous,(field,recorded)
        assert replay('undoLast')['undone'] and value(column)==previous,field
        assert replay('redoLast')['redone'] and value(column)==recorded,field
        assert replay('undoLast')['undone'] and value(column)==previous,field
    print('PASS: native due date, completion, spent time and overtime undo and redo')

    for field in ('receivedAt', 'startAt', 'endAt'):
        previous = value(field)
        edit(field, '2027-01-02T15:04:05Z')
        recorded = value(field)
        assert recorded and recorded != previous, field
        edit(field, None)
        assert value(field) == '', field
        assert replay('undoLast')['undone'] and value(field) == recorded, field
        assert replay('redoLast')['redone'] and value(field) == '', field
        assert replay('undoLast')['undone'] and value(field) == recorded, field
        assert replay('undoLast')['undone'] and value(field) == previous, field
    print('PASS: native received, start and end date set and clear undo/redo')

    for field in ('receivedAt', 'startAt', 'endAt'):
        previous = value(field)
        edit(field, '2027-02-03T15:04:05Z')
        selected = value(field)
        with sqlite3.connect(db) as con:
            row_id, = con.execute(
                "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')='card' "
                "AND json_extract(document,'$.group')='dates' "
                "AND json_extract(document,'$.newContent.field')=? ORDER BY rowid DESC LIMIT 1",
                (field,)).fetchone()
        edit(field, '2027-03-04T15:04:05Z')
        later = value(field)
        assert later != selected, field
        restored = request('POST', '/_methods/changeHistory.restore',
                           json.dumps([[row_id]]).encode(), extra_headers=headers)
        assert restored[0] == 200 and json.loads(restored[2])['result']['restored'] == 1, restored
        assert value(field) == selected, field
        assert replay('undoLast')['undone'] and value(field) == later, field
        assert replay('redoLast')['redone'] and value(field) == selected, field
        edit(field, previous or None)
    print('PASS: native History restores selected card dates after later edits')

    for table, entity_id, columns, field, changed, expected in (
        ('lists', lid, 'title', 'title', 'Native list title', ('Native list title',)),
        ('lists', lid, 'color', 'color', '#123456', ('#123456',)),
        ('lists', lid, 'wip_value,wip_enabled,wip_soft', 'wipLimit',
         dict(value=7, enabled=True, soft=True), (7, 1, 1)),
        ('swimlanes', lane, 'title', 'title', 'Native swimlane title', ('Native swimlane title',)),
    ):
        def container_value():
            with sqlite3.connect(db) as con:
                return con.execute(f'SELECT {columns} FROM {table} WHERE id=?', (entity_id,)).fetchone()

        previous=container_value()
        url=f'/api/boards/protected/{table}/{entity_id}?token={session}'
        reply=request('PUT',url,json.dumps({field:changed}).encode(),extra_headers=revision(url))
        assert reply[0]==200,reply
        assert container_value()==expected,(table,field,container_value())
        assert replay('undoLast')['undone'] and container_value()==previous,(table,field)
        assert replay('redoLast')['redone'] and container_value()==expected,(table,field)
        assert replay('undoLast')['undone'] and container_value()==previous,(table,field)
    print('PASS: native list title, color, WIP limit and swimlane title undo and redo')

    def swimlane_color():
        with sqlite3.connect(db) as con:
            return con.execute("SELECT COALESCE(color,'') FROM swimlanes WHERE id=?", (lane,)).fetchone()[0]

    def set_swimlane_color(**fields):
        result = request('POST', '/b/protected/swimlanes/color',
                         urlencode(dict(lane=lane, **fields)).encode(),
                         content_type='application/x-www-form-urlencoded', extra_headers=headers)
        assert result[0] in (200, 303), result

    original = swimlane_color()
    for fields, expected in ((dict(color='#245789'), '#245789'), (dict(clear='1'), '')):
        previous = swimlane_color()
        set_swimlane_color(**fields)
        assert swimlane_color() == expected
        assert replay('undoLast')['undone'] and swimlane_color() == previous
        assert replay('redoLast')['redone'] and swimlane_color() == expected
    with sqlite3.connect(db) as con:
        cleared_lane, = con.execute(
            "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
            "AND json_extract(document,'$.newContent.field')='color' ORDER BY rowid DESC LIMIT 1",
            (lane,)).fetchone()
    set_swimlane_color(color='#952341')
    restored = request('POST', '/_methods/changeHistory.restore',
                       json.dumps([[cleared_lane]]).encode(), extra_headers=headers)
    assert restored[0] == 200 and json.loads(restored[2])['result']['restored'] == 1, restored
    assert swimlane_color() == ''
    assert replay('undoLast')['undone'] and swimlane_color() == '#952341'
    assert replay('redoLast')['redone'] and swimlane_color() == ''
    if original:
        set_swimlane_color(color=original)
    print('PASS: native swimlane color set, clear and selected restore with undo/redo')

    board_url='/api/boards/protected'
    reply=request('POST',f'{board_url}/custom-fields?token={session}',
                  json.dumps(dict(name='Native history field', type='text')).encode())
    assert reply[0]==200,reply
    field_id=json.loads(reply[2])['_id']
    field_url=f'{board_url}/lists/{lid}/cards/card/customFields/{field_id}?token={session}'

    def custom_value():
        with sqlite3.connect(db) as con:
            return con.execute(
                "SELECT value FROM card_custom_field_values WHERE cardId='card' AND customFieldId=?",
                (field_id,)).fetchone()

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO card_custom_field_values(cardId,customFieldId) VALUES('card',?)", (field_id,))
    assert custom_value() == (None,)
    for text in ('First line\n日本語', 'Second value'):
        previous=custom_value()
        reply=request('POST',field_url,json.dumps(dict(value=text)).encode(),extra_headers=revision(card_url))
        assert reply[0]==200,reply
        expected=custom_value()
        assert expected==(text,),expected
        assert replay('undoLast')['undone'] and custom_value()==previous
        assert replay('redoLast')['redone'] and custom_value()==expected
    with sqlite3.connect(db) as con:
        rows=con.execute(
            "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')='card' "
            "AND json_extract(document,'$.group')='customFields' "
            "AND json_extract(document,'$.changeType')='edited' ORDER BY rowid"
        ).fetchall()
    assert len(rows)==2,rows
    restored=request('POST','/_methods/changeHistory.restore',json.dumps([[rows[0][0]]]).encode(),
                     extra_headers=headers)
    assert restored[0]==200 and json.loads(restored[2])['result']['restored']==1,restored
    assert custom_value()==('First line\n日本語',)
    print('PASS: native custom-field History restore and undo/redo preserve text and absence')

    def save_scrum(kind, identity, changes, revision):
        reply=request('POST','/_methods/scrum.save'+kind,
                      json.dumps(['protected',identity,changes,revision]).encode(),
                      extra_headers=headers)
        return reply[0],json.loads(reply[2])

    status,reply=save_scrum('Sprint',None,dict(name='Native sprint',plannedStart='2026-10-01',plannedEnd='2026-10-15'),None)
    assert status==200,reply
    sprint=reply['result']
    assert sprint['revision']==1 and sprint['plannedStart']=='2026-10-01T00:00:00.000Z',sprint
    status,reply=save_scrum('Sprint',sprint['_id'],dict(name='Updated native sprint'),1)
    assert status==200 and reply['result']['revision']==2,reply
    status,reply=save_scrum('Sprint',sprint['_id'],dict(name='Stale native sprint'),1)
    assert status==409 and reply['error']=='scrum-conflict',reply
    status,reply=save_scrum('Release',None,dict(name='Native release'),None)
    assert status==200 and reply['result']['state']=='planned',reply
    status,reply=save_scrum('Event',None,dict(name='Native review',kind='review',
                            sprintId=sprint['_id'],startsAt='2026-10-01T12:00:00Z',
                            followUpCardIds=['card']),None)
    assert status==200 and reply['result']['followUpCardIds']==['card'],reply
    assigned=request('POST','/_methods/scrum.updateCard',
                     json.dumps(['protected','card',dict(sprintId=sprint['_id']),0]).encode(),extra_headers=headers)
    assert assigned[0]==200,assigned
    assert replay('undoLast')['undone']
    with sqlite3.connect(db) as con:
        card=json.loads(con.execute("SELECT extra_json FROM cards WHERE id='card'").fetchone()[0])
    assert card['scrum']=={} and card['scrumRevision']==2,card
    assert replay('redoLast')['redone']

    started=request('POST','/_methods/scrum.startSprint',
                    json.dumps(['protected',sprint['_id'],2]).encode(),extra_headers=headers)
    assert started[0]==200,started
    active=json.loads(started[2])['result']
    assert active['state']=='active' and active['revision']==3,active
    assert active['startSnapshot']['cards'][0]['cardId']=='card',active
    history_args=json.dumps(['protected',sprint['_id']]).encode()
    daily=request('POST','/_methods/scrum.getDailyHistory',history_args,extra_headers=headers)
    assert daily[0]==200,daily
    measurement,=json.loads(daily[2])['result']['rows']
    assert measurement['scope']['count']==1 and measurement['consistency']=='observed',measurement
    close_args=json.dumps(['protected',sprint['_id'],3,None]).encode()
    with sqlite3.connect(db) as con:
        before=con.execute("SELECT extra_json FROM cards WHERE id='card'").fetchone()[0]
        con.execute("CREATE TRIGGER reject_sprint_close BEFORE UPDATE ON _wl_scrum_sprints "
                    "WHEN json_extract(NEW.document,'$.state')='closed' "
                    "BEGIN SELECT raise(ABORT, 'close rollback test'); END")
    failed=request('POST','/_methods/scrum.closeSprint',close_args,extra_headers=headers)
    assert failed[0]==409,failed
    with sqlite3.connect(db) as con:
        assert con.execute("SELECT extra_json FROM cards WHERE id='card'").fetchone()[0]==before
        assert con.execute("SELECT json_extract(document,'$.state') FROM _wl_scrum_sprints WHERE id=?",
                           (sprint['_id'],)).fetchone()[0]=='active'
        con.execute('DROP TRIGGER reject_sprint_close')
    closed=request('POST','/_methods/scrum.closeSprint',close_args,extra_headers=headers)
    assert closed[0]==200,closed
    closed_result=json.loads(closed[2])['result']
    assert closed_result['state']=='closed' and closed_result['revision']==4,closed_result
    retry=request('POST','/_methods/scrum.closeSprint',close_args,extra_headers=headers)
    assert retry[0]==200 and json.loads(retry[2])['result']==closed_result,retry
    with sqlite3.connect(db) as con:
        card=json.loads(con.execute("SELECT extra_json FROM cards WHERE id='card'").fetchone()[0])
    assert card['scrum']['sprintId'] is None and card['scrum']['pastSprintIds']==[sprint['_id']],card
    assert card['scrumRevision']==4,card
    export=request('GET',f'/api/boards/protected/export?token={session}')
    assert export[0]==200,export
    transfer=json.loads(export[2])['scrumTransfer']
    assert transfer['sprints'][0]['name']=='Updated native sprint',transfer
    assert transfer['events'][0]['followUpCardIds']==['card'],transfer
    assert transfer['sprints'][0]['startSnapshot']['at']==active['startedAt'],transfer
    assert transfer['sprints'][0]['closeSnapshot']['at']==closed_result['completedAt'],transfer
    chart=f'/api/boards/protected/charts/scrumSprint'
    for route in [f'{chart}/exportExcel?sprintId={sprint["_id"]}',
                  '/api/boards/protected/charts/scrumVelocity/exportExcel?']:
        response=request('GET',route+'&token='+session)
        assert response[0]==200,response
        with zipfile.ZipFile(io.BytesIO(response[2])) as book:
            xml=b' '.join(book.read(name) for name in book.namelist() if name.endswith('.xml'))
        assert b'Updated native sprint' in xml and b'dueComplete' in xml,xml[:1000]
    response=request('GET',f'{chart}/exportPDF?sprintId={sprint["_id"]}&token={session}')
    assert response[0]==200 and response[2].startswith(b'%PDF'),response
    daily=request('POST','/_methods/scrum.getDailyHistory',history_args,extra_headers=headers)
    assert daily[0]==200 and json.loads(daily[2])['result']['rows']==[measurement],daily
    observation,=transfer['dailyObservations']
    assert observation['capturedAt']==measurement['capturedAt'],observation
    print('PASS: native Scrum daily capture survives sprint closure and appears in the board export')

    # Equal timestamps can make the undo stack select a checklist before its item.
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,dateLastActivity,createdAt,modifiedAt) "
                    "SELECT 'history-copy-target',boardId,swimlaneId,listId,'Copy target',userId,dateLastActivity,createdAt,modifiedAt FROM cards WHERE id='card'")
        con.execute("INSERT INTO checklists(id,boardId,cardId,title,sort,createdAt,modifiedAt) "
                    "VALUES('history-copy-list','protected','card','Copy checklist',0,'2026-01-02T00:00:00.000Z','now')")
        con.execute("INSERT INTO checklist_items(id,checklistId,boardId,cardId,title,sort,createdAt,modifiedAt) "
                    "VALUES('history-copy-item','history-copy-list','protected','card','Copy item',0,"
                    "'2026-01-02T00:00:00.000Z','now')")
    destination = 'history-copy-target'
    reply = request('POST', '/b/protected/cards/card/checklists/history-copy-list/copy-to',
                    dict(boardId='protected',cardId=destination), extra_headers=headers)
    assert reply[0] in (200,303), reply
    with sqlite3.connect(db) as con:
        copied_checklist, = con.execute('SELECT id FROM checklists WHERE cardId=?', (destination,)).fetchone()
        copied_item, = con.execute('SELECT id FROM checklist_items WHERE cardId=?', (destination,)).fetchone()
        rows = con.execute("SELECT id,json_extract(document,'$.entityId'),json_extract(document,'$.createdAt') "
                           "FROM _wl_change_history WHERE json_extract(document,'$.cardId')=? ORDER BY rowid",
                           (destination,)).fetchall()
        assert [row[1] for row in rows] == [copied_checklist,copied_item], rows
        con.execute("UPDATE _wl_change_history SET document=json_set(document,'$.createdAt',?) WHERE id=?",
                    (rows[0][2],rows[1][0]))

    # A parent change after deletion must roll back both changes and
    # leave the same history entry available for a retry.
    with sqlite3.connect(db) as con:
        previous_list, = con.execute('SELECT listId FROM cards WHERE id=?',(destination,)).fetchone()
        con.execute("CREATE TRIGGER change_history_parent AFTER DELETE ON checklist_items "
                    "WHEN OLD.cardId='history-copy-target' BEGIN UPDATE cards SET listId='moved-during-undo' "
                    "WHERE id=OLD.cardId; END")
    try:
        reply=request('POST','/_methods/changeHistory.undoLast',json.dumps(['protected']).encode(),
                      extra_headers=headers)
        assert reply[0]==409 and b'history-conflict' in reply[2],reply
        with sqlite3.connect(db) as con:
            assert con.execute('SELECT listId FROM cards WHERE id=?',(destination,)).fetchone()==(previous_list,)
            assert con.execute('SELECT id FROM checklist_items WHERE cardId=?',(destination,)).fetchall()==[(copied_item,)]
    finally:
        with sqlite3.connect(db) as con:con.execute('DROP TRIGGER change_history_parent')
    print('PASS: checklist undo rolls back a concurrent parent change and keeps the item')

    for entity_type, identity in [('checklistItem',copied_item),('checklist',copied_checklist)]:
        result = replay('undoLast')
        assert result['undone'] and result['entityType'] == entity_type and result['entityId'] == identity, result
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT id FROM checklists WHERE cardId=?', (destination,)).fetchall() == []
        assert con.execute('SELECT id FROM checklist_items WHERE cardId=?', (destination,)).fetchall() == []
    print('PASS: native History undoes a copied checklist item before its checklist when timestamps tie')
