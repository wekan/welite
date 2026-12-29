"""Native board links, titles and empty/not-found states over real HTTP."""
import base64
import html
import hashlib
import struct
import io
import zipfile
import zlib
import re
import json
import os
from pathlib import Path
import sqlite3
import subprocess
from urllib.parse import urlencode,parse_qs,urlsplit
from homelang import Page
from layout import Forms
root=Path(__file__).resolve().parents[1]
catalog=json.loads((root/'i18n/locales.jsn').read_text())
english=json.loads((root/'i18n/data/en.jsn').read_text())

class BoardPage(Page):
    def __init__(self,body):self.maps=[];self.submits=[];super().__init__(body)
    def handle_starttag(self,tag,attrs):
        if tag=='table' and 'data-board-map' in dict(attrs):self.maps.append(dict(attrs))
        if tag=='input' and dict(attrs).get('type')=='submit':self.submits.append(dict(attrs))
        super().handle_starttag(tag,attrs)

def run(request,database,administrator,member,base):
    with sqlite3.connect(database) as con:
        profile=con.execute("SELECT profile_json FROM users WHERE username='administrator'").fetchone()[0]
        for bid,title in [('boardtxt','Board <user>'),('boardnone','No lanes <user>')]:
            con.execute("INSERT INTO boards(id,title,slug,permission,createdAt) VALUES(?,?,?,'public','now')",(bid,title,bid))
        for lid,order in [('txtlane',20),('txtlane2',30),('txtempty',40)]:
            con.execute("INSERT INTO swimlanes(id,boardId,title,sort,createdAt) VALUES(?,'boardtxt',?,?,'now')",(lid,lid,order))
        con.execute("INSERT INTO pages(id,url,title,doctype,dir,minRole,createdAt,modifiedAt) VALUES('boardtxt','/boardtxt','Configured title','html4','auto','anon','now','now')")
        con.execute("INSERT INTO page_widgets(id,pageId,type,binding,options_json,createdAt,modifiedAt) VALUES('boardtxt','boardtxt','dataview','board',?,'now','now')",(json.dumps({'boardId':'protected'}),))
        for lid,lane,order in [('txtlist','txtlane',10),('txtlist2','txtlane',20),('txtlist3','txtlane2',30),('txtlist4','txtlane2',40)]:
            con.execute("INSERT INTO lists(id,boardId,swimlaneId,title,sort,createdAt) VALUES(?,'boardtxt',?,'List <user>',?,'now')",(lid,lane,order))
        con.execute("UPDATE lists SET collapsed=1 WHERE id='txtlist'")
        con.execute("UPDATE lists SET collapsed=0 WHERE id='txtlist2'")
        author=con.execute("SELECT id FROM users WHERE username='administrator'").fetchone()[0]
        con.execute("INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,dateLastActivity,createdAt,modifiedAt) "
                    "VALUES('txtcard','boardtxt','txtlane','txtlist','Hidden until expanded',?,'now','now','now')",(author,))
        con.execute("UPDATE cards SET spentTime=2.5,isOvertime=1 WHERE id='txtcard'")
        for identity,title,archived in [('txtchild','Subtask <child>',0),('txtoldchild','Archived subtask',1)]:
            con.execute("INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,parentId,archived,dateLastActivity,createdAt,modifiedAt) "
                        "VALUES(?,'boardtxt','txtlane','txtlist',?,?,'txtcard',?,'now','now','now')",
                        (identity,title,author,archived))
        con.execute("INSERT INTO card_dependencies(cardId,targetCardId,type,color,icon) "
                    "VALUES('txtcard','txtchild','blocks','#123456','link')")
        decorations=dict(locations=[dict(_id='pier', name='Pier')],
                         stickers=[dict(icon='star', name='Star')], attachedCardIds=['txtchild'], internalOnly='storage metadata')
        con.execute("UPDATE cards SET extra_json=? WHERE id='txtcard'", (json.dumps(decorations),))
        for relation in ('card_members', 'card_assignees'):
            con.execute(f"INSERT INTO {relation}(cardId,userId) VALUES('txtcard',?)", (author,))
        con.execute("INSERT INTO board_labels(boardId,id,name,color) VALUES "
                    "('boardtxt','port','Port','blue'),('boardtxt','unused','Unused','green')")
        con.execute("INSERT INTO card_labels(cardId,labelId) VALUES('txtcard','port')")
        con.execute("INSERT INTO custom_fields(id,name,type,modifiedAt,dropdownItemsPresent) "
                    "VALUES('port-field','Port field','dropdown','now',1)")
        con.execute("INSERT INTO custom_fields(id,name,type,modifiedAt,dropdownItemsPresent) "
                    "VALUES('unused-field','Unused field','dropdown','now',1)")
        con.execute("INSERT INTO custom_field_boards VALUES('port-field','boardtxt'),('unused-field','boardtxt')")
        con.execute("INSERT INTO custom_field_dropdown_items(customFieldId,id,name,sort) VALUES('unused-field','unassigned','Unassigned',0)")
        con.execute("INSERT INTO custom_field_dropdown_items(customFieldId,id,name,sort) VALUES('port-field','pier','Pier',0)")
        con.execute("INSERT INTO card_custom_field_values VALUES('txtcard','port-field',?)",
                    (json.dumps(['pier']),))
        con.execute("UPDATE cards SET createdAt=?, modifiedAt=?, dateLastActivity=? WHERE boardId='boardtxt'",
                    ('2024-01-01T00:00:00.000Z',) * 3)
        con.execute("UPDATE cards SET dueComplete=1 WHERE id='txtchild'")
        archive_stamp = '2026-10-14T00:00:00.000Z'
        con.execute("UPDATE cards SET archivedAt=? WHERE id='txtoldchild'", (archive_stamp,))
        con.execute("UPDATE lists SET updatedAt=? WHERE id='txtlist'", (archive_stamp,))
        con.execute("UPDATE swimlanes SET updatedAt=? WHERE id='txtlane'", (archive_stamp,))
        con.execute("UPDATE boards SET settings_json=?, color='pumpkin' WHERE id='boardtxt'",
                    (json.dumps(dict(allowsDescriptionTextOnMinicard=True, allowsComments=False,
                                     cardAgingDays1=9, unknownImportSetting=True)),))
        container_dates = ('2023-01-01T00:00:00.000Z', '2023-02-01T00:00:00.000Z')
        con.execute("UPDATE boards SET createdAt=?, modifiedAt=? WHERE id='boardtxt'", container_dates)
        con.execute("UPDATE lists SET createdAt=?, modifiedAt=? WHERE id='txtlist'", container_dates)
        con.execute("UPDATE swimlanes SET createdAt=?, modifiedAt=? WHERE id='txtlane'", container_dates)
        con.execute("UPDATE custom_fields SET sort=4.25, createdAt=?, modifiedAt=? WHERE id='port-field'",
                    container_dates)
    with sqlite3.connect(database) as con:
        limited, = con.execute("SELECT id FROM users WHERE username='member'").fetchone()
        con.execute("INSERT INTO board_members(boardId,userId,isActive,isNormalAssignedOnly) VALUES('boardtxt',?,1,1)", (limited,))
    try:
        for path in ('calendar.ics', 'export', 'exportZip', 'export/csv', 'exportPDF', 'charts/burndown/exportExcel'):
            status, _, body = request('GET', '/api/boards/boardtxt/' + path + '?' + urlencode(dict(token=member)))
            assert status == 403, (path, status, body[:100])
        assert request('GET', '/api/boards/boardtxt/calendar.ics')[0] == 200
    finally:
        with sqlite3.connect(database) as con:
            con.execute("DELETE FROM board_members WHERE boardId='boardtxt' AND userId=?", (limited,))
    print('PASS: public board downloads respect signed-in assigned-only scope')
    for fields in ('dependencies,locations,stickers,people,labels,custom-fields,sort,board-header', 'description'):
        status, _, body = request('GET', '/api/boards/boardtxt/export?' +
                                  urlencode(dict(token=administrator, fields=fields)))
        assert status == 200, body
        options = urlencode(dict(token=administrator, fields=fields))
        status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' + options)
        assert status == 200, archive
        payload = json.loads(body)
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            zipped = json.loads(bundle.read('wekan.json'))
        assert zipped['customFields'] == payload['customFields']
        for exported in (payload, zipped):
            assert exported['title'] == 'Board <user>'
            for collection in ('lists', 'swimlanes'):
                assert all(('sort' in row) == ('sort' in fields.split(',')) for row in exported[collection])
            assert ('settings_json' in exported) == ('board-header' in fields.split(','))
            assert exported.get('color') == ('pumpkin' if 'board-header' in fields.split(',') else None)
            for key in ('description', 'members', 'createdAt', 'modifiedAt'):
                assert (key in exported) == ('board-header' in fields.split(','))
            for collection in ('lists', 'swimlanes', 'customFields'):
                for row in exported[collection]:
                    assert not {'createdAt', 'modifiedAt'}.intersection(row), (collection, row)
        card = next(row for row in payload['cards'] if row['_id'] == 'txtcard')
        zipped_card = next(row for row in zipped['cards'] if row['_id'] == 'txtcard')
        assert ('sort' in card) == ('sort' in zipped_card) == ('sort' in fields.split(','))
        assert 'extra_json' not in card and 'internalOnly' not in card
        if fields.startswith('dependencies'):
            assert {row['_id']: row['name'] for row in payload['labels']} == {'port': 'Port', 'unused': 'Unused'}
            assert card['labelIds'] == ['port']
            assert card['customFields'] == [{'_id': 'port-field', 'value': ['pier']}]
            field = next(row for row in payload['customFields'] if row['_id'] == 'port-field')
            unused = next(row for row in payload['customFields'] if row['_id'] == 'unused-field')
            assert unused['settings']['dropdownItems'] == [{'_id': 'unassigned', 'name': 'Unassigned'}]
            assert field['settings']['dropdownItems'] == [{'_id': 'pier', 'name': 'Pier'}]
            assert card['members'] == card['assignees'] == [author]
            assert card['locations'] == decorations['locations']
            assert card['stickers'] == decorations['stickers']
            assert card['cardDependencies'] == [
                dict(cardId='txtchild', type='blocks', color='#123456', icon='link')]
        else:
            assert payload['customFields'] == [] and 'customFields' not in card
            assert 'labels' not in payload and 'labelIds' not in card
            assert not {'cardDependencies', 'locations', 'stickers', 'members', 'assignees'}.intersection(card)
    with sqlite3.connect(database) as con:
        con.execute("INSERT INTO board_members(boardId,userId,isAdmin) VALUES('boardtxt',?,1)", (author,))
        con.execute("INSERT INTO checklists(id,cardId,boardId,title,sort,createdAt,modifiedAt) VALUES('txtcheck','txtcard','boardtxt','Export checklist',17,'now','now')")
        con.execute("INSERT INTO checklist_items(id,checklistId,cardId,boardId,title,sort,modifiedAt,assigneeId) "
                    "VALUES('txtitem','txtcheck','txtcard','boardtxt','Assigned step',23,'now',?)", (author,))
        con.execute("UPDATE checklists SET dueAt='2026-10-10T00:00:00.000Z', finishedAt='2026-10-12T00:00:00.000Z' WHERE id='txtcheck'")
        con.execute("UPDATE checklist_items SET dueAt='2026-10-11T00:00:00.000Z' WHERE id='txtitem'")
        stamp = '2026-10-13T00:00:00.000Z'
        con.execute("INSERT INTO card_comments(id,boardId,cardId,userId,text,createdAt,modifiedAt) "
                    "VALUES('txtcomment','boardtxt','txtcard',?,'Export comment',?,?)", (author, stamp, stamp))
        con.execute("INSERT INTO activities(id,activityType,boardId,cardId,userId,createdAt,modifiedAt) "
                    "VALUES('txtactivity','addCard','boardtxt','txtcard',?,?,?)", (author, stamp, stamp))
        con.execute("INSERT INTO attachments(id,boardId,cardId,name,userId,createdAt) "
                    "VALUES('txtattachment','boardtxt','txtcard','Export attachment',?,?)", (author, stamp))
    for fields in ('description', 'subtasks', 'dates,sort,people,checklists,comments,attachments,activities',
                   'people,checklists', 'checklists', 'comments,attachments,activities'):
        options = urlencode(dict(token=administrator, boardIds='boardtxt', fields=fields, attachments='false'))
        status, _, json_body = request('GET', '/api/boards/boardtxt/export?' + options)
        assert status == 200, json_body
        status, _, zip_body = request('GET', '/api/boards/boardtxt/exportZip?' + options)
        assert status == 200, zip_body
        status, _, all_zip_body = request('GET', '/api/export-all-boards/wekan?' + options)
        assert status == 200, all_zip_body
        with zipfile.ZipFile(io.BytesIO(zip_body)) as bundle:
            zipped = json.loads(bundle.read('wekan.json'))
        with zipfile.ZipFile(io.BytesIO(all_zip_body)) as bundle:
            name, = bundle.namelist()
            all_zipped = json.loads(bundle.read(name))
        for document in (json.loads(json_body), zipped, all_zipped):
            if 'comments' in fields.split(','):
                for collection, identity, keys in (
                    ('comments', 'txtcomment', ('createdAt', 'modifiedAt')),
                    ('activities', 'txtactivity', ('createdAt', 'modifiedAt')),
                    ('attachments', 'txtattachment', ('createdAt',)),
                ):
                    record = next(row for row in document[collection] if row['_id'] == identity)
                    assert record.get('userId') == (author if 'people' in fields.split(',') else None)
                    if collection == 'attachments' or 'dates' in fields.split(','):
                        assert all(record[key] == stamp for key in keys)
                    else:
                        assert not set(keys).intersection(record)
            for collection, identity, key in (
                ('cards', 'txtoldchild', 'archivedAt'),
                ('lists', 'txtlist', 'updatedAt'),
                ('swimlanes', 'txtlane', 'updatedAt'),
            ):
                record = next(row for row in document[collection] if row['_id'] == identity)
                assert record.get(key) == (archive_stamp if 'dates' in fields.split(',') else None)
            parent_card = next(row for row in document['cards'] if row['_id'] == 'txtcard')
            assert parent_card.get('attachedCardIds') == (
                ['txtchild'] if 'attachments' in fields.split(',') else None
            )
            child = next(row for row in document['cards'] if row['_id'] == 'txtchild')
            parent = next(row for row in document['cards'] if row['_id'] == 'txtcard')
            if 'people' in fields.split(','):
                assert parent['userId'] == child['userId'] == author
                assert parent['members'] == parent['assignees'] == [author]
            else:
                assert not {'userId', 'members', 'assignees'}.intersection(parent)
                assert 'userId' not in child
            if 'checklists' in fields.split(','):
                item, = document['checklistItems']
                assert item['title'] == 'Assigned step'
                checklist, = document['checklists']
                if 'sort' in fields.split(','):
                    assert (checklist['sort'], item['sort']) == (17, 23)
                else:
                    assert 'sort' not in checklist and 'sort' not in item
                if 'dates' not in fields.split(','):
                    assert not {'createdAt', 'modifiedAt'}.intersection(checklist)
                    assert not {'createdAt', 'modifiedAt'}.intersection(item)
                if 'dates' in fields.split(','):
                    assert checklist['dueAt'] == '2026-10-10T00:00:00.000Z'
                    assert checklist['finishedAt'] == '2026-10-12T00:00:00.000Z'
                    assert item['dueAt'] == '2026-10-11T00:00:00.000Z'
                else:
                    assert not {'dueAt', 'finishedAt'}.intersection(checklist) and 'dueAt' not in item
                if 'people' in fields.split(','):
                    assert item['assigneeId'] == author
                else:
                    assert 'assigneeId' not in item
            date_fields = {'createdAt', 'modifiedAt', 'dateLastActivity'}
            if 'dates' in fields.split(','):
                assert all(child[key] == '2024-01-01T00:00:00.000Z' for key in date_fields)
            else:
                assert not date_fields.intersection(child)
            if fields == 'subtasks':
                assert child['parentId'] == 'txtcard' and child['dueComplete']
                assert any(row['_id'] == 'txtchild' for row in document['subtaskItems'])
            else:
                assert not {'parentId', 'parentIds'}.intersection(child)
                assert document['subtaskItems'] == []
    with sqlite3.connect(database) as con:
        con.execute("DELETE FROM attachments WHERE id='txtattachment'")
    for fields in ('attachments,dependencies', 'attachments,dependencies,subtasks'):
        options = urlencode(dict(token=administrator, cardId='txtcard', fields=fields))
        status, _, body = request('GET', '/api/boards/boardtxt/export?' + options)
        assert status == 200, body
        status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' + options)
        assert status == 200, archive
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            exported_zip = json.loads(bundle.read('wekan.json'))
        for document in (json.loads(body), exported_zip):
            card, = document['cards']
            assert card['_id'] == 'txtcard'
            assert card.get('attachedCardIds') == (['txtchild'] if 'subtasks' in fields else None)
            assert card.get('cardDependencies') == (
                [dict(cardId='txtchild', type='blocks', color='#123456', icon='link')]
                if 'subtasks' in fields else None
            )
    options = urlencode(dict(token=administrator, cardId='txtchild', fields='subtasks'))
    status, _, body = request('GET', '/api/boards/boardtxt/export?' + options)
    assert status == 200, body
    status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' + options)
    assert status == 200, archive
    with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
        exported_zip = json.loads(bundle.read('wekan.json'))
    for document in (json.loads(body), exported_zip):
        child, = document['cards']
        assert child['_id'] == 'txtchild' and child['dueComplete']
        assert not {'parentId', 'parentIds'}.intersection(child)
    with sqlite3.connect(database) as con:
        con.execute("UPDATE cards SET extra_json=? WHERE id='txtchild'",
                    (json.dumps(dict(parentIds=['txtcard', 'txtoldchild'])),))
    for archived in ('true', 'false'):
        options = urlencode(dict(token=administrator, cardId='txtcard', fields='subtasks', archived=archived))
        status, _, body = request('GET', '/api/boards/boardtxt/export?' + options)
        assert status == 200, body
        status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' + options)
        assert status == 200, archive
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            exported_zip = json.loads(bundle.read('wekan.json'))
        for document in (json.loads(body), exported_zip):
            child = next(row for row in document['subtaskItems'] if row['_id'] == 'txtchild')
            assert child['parentId'] == 'txtcard'
            assert child['parentIds'] == (['txtcard', 'txtoldchild'] if archived == 'true' else ['txtcard']), (archived, document['subtaskItems'])
    with sqlite3.connect(database) as con:
        con.execute("UPDATE cards SET extra_json='{}' WHERE id='txtchild'")
    with sqlite3.connect(database) as con:
        con.execute("UPDATE swimlanes SET archived=1 WHERE id='txtlane2'")
        con.execute("UPDATE lists SET archived=1 WHERE id='txtlist2'")
        con.executemany(
            "INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,createdAt,modifiedAt,dateLastActivity) "
            "VALUES(?,'boardtxt',?,?,?,?,'now','now','now')",
            [('txtarchlistcard', 'txtlane', 'txtlist2', 'In archived list', author),
             ('txtarchlanecard', 'txtlane2', 'txtlist3', 'In archived lane', author)],
        )
    for archived in ('true', 'false'):
        options = urlencode(dict(token=administrator, archived=archived))
        status, _, body = request('GET', '/api/boards/boardtxt/export?' + options)
        assert status == 200, body
        status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' + options)
        assert status == 200, archive
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            exported_zip = json.loads(bundle.read('wekan.json'))
        for document in (json.loads(body), exported_zip):
            visible = archived == 'true'
            assert any(row['_id'] == 'txtcard' for row in document['cards'])
            for collection, hidden in (
                ('swimlanes', {'txtlane2'}),
                ('lists', {'txtlist2', 'txtlist3', 'txtlist4'}),
                ('cards', {'txtarchlistcard', 'txtarchlanecard'}),
            ):
                ids = {row['_id'] for row in document[collection]}
                assert ids.intersection(hidden) == (hidden if visible else set())
    with sqlite3.connect(database) as con:
        con.execute("UPDATE swimlanes SET archived=0 WHERE id='txtlane2'")
        con.execute("UPDATE lists SET archived=0 WHERE id='txtlist2'")
        con.execute("DELETE FROM cards WHERE id IN ('txtarchlistcard','txtarchlanecard')")
    status, _, full_archive = request('GET', '/api/boards/boardtxt/exportZip?' +
                                      urlencode(dict(token=administrator)))
    assert status == 200, full_archive
    status, _, people_result = request('POST', '/api/import/zip?' +
                                       urlencode(dict(token=administrator, newBoard=1, fields='checklists,people')),
                                       full_archive, content_type='application/zip')
    assert status == 200, people_result
    people_id = json.loads(people_result)['boardId']
    with sqlite3.connect(database) as con:
        assert con.execute(
            "SELECT assigneeId FROM checklist_items WHERE boardId=? AND title='Assigned step'",
            (people_id,),
        ).fetchone() == (author,)
    status, _, selected_result = request('POST', '/api/import/zip?' +
                                         urlencode(dict(token=administrator, newBoard=1, fields='checklists')),
                                         full_archive, content_type='application/zip')
    assert status == 200, selected_result
    selected_id = json.loads(selected_result)['boardId']
    with sqlite3.connect(database) as con:
        assert con.execute("SELECT color,settings_json FROM boards WHERE id=?",
                           (selected_id,)).fetchone() == ('belize', '{}')
        assert con.execute(
            "SELECT json_extract(extra_json,'$.attachedCardIds') FROM cards WHERE boardId=? AND title='Hidden until expanded'",
            (selected_id,),
        ).fetchone() == (None,)
        assert con.execute(
            "SELECT title,sort FROM swimlanes WHERE boardId=? ORDER BY sort", (selected_id,),
        ).fetchall() == [('txtlane', 0), ('txtlane2', 1), ('txtempty', 2)]
        assert con.execute(
            "SELECT sort FROM lists WHERE boardId=? ORDER BY sort", (selected_id,),
        ).fetchall() == [(0,), (1,), (2,), (3,)]
        assert con.execute(
            "SELECT COUNT(*) FROM cards WHERE boardId=? AND COALESCE(parentId,'')<>''",
            (selected_id,),
        ).fetchone() == (0,)
        assert con.execute(
            "SELECT assigneeId, dueAt, sort FROM checklist_items WHERE boardId=? AND title='Assigned step'",
            (selected_id,),
        ).fetchone() == (None, None, 0)
        assert con.execute(
            "SELECT finishedAt, sort FROM checklists WHERE boardId=? AND title='Export checklist'",
            (selected_id,),
        ).fetchone() == (None, 0)
        assert con.execute(
            "SELECT COUNT(*) FROM lists WHERE boardId=? AND createdAt=?",
            (selected_id, container_dates[0]),
        ).fetchone() == (0,)
    for fields in ('custom-fields', 'description'):
        options = urlencode(dict(token=administrator, fields=fields))
        status, _, result = request('GET', '/api/boards/boardtxt/export/jira?' + options)
        assert status == 200, result
        issue = json.loads(result)
        if fields == 'custom-fields':
            key, = [key for key, name in issue['names'].items() if name == 'Port field']
            card = next(row['fields'] for row in issue['issues'] if row['fields']['summary'] == 'Hidden until expanded')
            assert card[key] == 'Pier'
        else:
            assert 'names' not in issue
    with sqlite3.connect(database) as con:
        con.execute("DELETE FROM board_members WHERE boardId='boardtxt' AND userId=?", (author,))
        con.execute("DELETE FROM checklist_items WHERE id='txtitem'")
        con.execute("DELETE FROM checklists WHERE id='txtcheck'")
    status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' +
                                 urlencode(dict(token=administrator, fields='custom-fields,dates,subtasks,board-header')))
    assert status == 200, archive
    status, _, result = request('POST', '/api/import/zip?' +
                                urlencode(dict(token=administrator, newBoard=1)),
                                archive, content_type='application/zip')
    assert status == 200, result
    imported_id = json.loads(result)['boardId']
    with sqlite3.connect(database) as con:
        settings, = con.execute("SELECT settings_json FROM boards WHERE id=?", (imported_id,)).fetchone()
        assert json.loads(settings) == dict(allowsDescriptionTextOnMinicard=True, allowsComments=False,
                                            cardAgingDays1=9)
        assert con.execute("SELECT createdAt,modifiedAt,permission,color FROM boards WHERE id=?",
                           (imported_id,)).fetchone() == (*container_dates, 'private', 'pumpkin')
        assert con.execute(
            "SELECT collapsed FROM lists WHERE boardId=? ORDER BY collapsed DESC", (imported_id,)
        ).fetchall() == [(1,), (0,), (None,), (None,)]
        assert con.execute("SELECT createdAt,modifiedAt FROM lists WHERE boardId=? AND collapsed=1",
                           (imported_id,)).fetchone() == container_dates
        assert con.execute("SELECT createdAt,modifiedAt FROM swimlanes WHERE boardId=? AND title='txtlane'",
                           (imported_id,)).fetchone() == container_dates
        assert con.execute(
            "SELECT f.sort,f.createdAt,f.modifiedAt FROM custom_fields f JOIN custom_field_boards b "
            "ON b.customFieldId=f.id WHERE b.boardId=? AND f.name='Port field'", (imported_id,)
        ).fetchone() == (4.25, *container_dates)
        value, option = con.execute(
            "SELECT v.value,d.name FROM card_custom_field_values v "
            "JOIN cards c ON c.id=v.cardId JOIN custom_fields f ON f.id=v.customFieldId "
            "JOIN custom_field_dropdown_items d ON d.customFieldId=f.id "
            "WHERE c.boardId=? AND f.name='Port field' AND d.id='pier'", (imported_id,)
        ).fetchone()
        assert json.loads(value) == ['pier'] and option == 'Pier'
        assert con.execute("SELECT count(DISTINCT sort) FROM cards WHERE boardId=?",
                           (imported_id,)).fetchone() == (3,)
        assert con.execute(
            "SELECT title,archived,dueComplete,archivedAt FROM cards WHERE boardId=? AND parentId IS NOT NULL ORDER BY title",
            (imported_id,)
        ).fetchall() == [('Archived subtask', 1, 0, archive_stamp), ('Subtask <child>', 0, 1, None)]
    with sqlite3.connect(database) as con:
        con.execute("UPDATE boards SET settings_json='{}' WHERE id='boardtxt'")
        con.execute("UPDATE swimlanes SET sort=(sort-20)/10 WHERE boardId='boardtxt'")
        con.execute("UPDATE lists SET sort=((sort-10)/10)%2 WHERE boardId='boardtxt'")
    status,_,published=request('GET','/boardtxt?lang=fi&sessionId='+administrator)
    assert status==200
    attachment_links=[(attrs['href'],text) for tag,attrs,text in BoardPage(published).items
                      if tag=='a' and urlsplit(attrs['href']).path=='/board/attachments']
    [(attachment_link,caption)]=attachment_links
    assert caption==json.loads((root/'i18n/data/fi.jsn').read_text())['attachments']
    assert parse_qs(urlsplit(attachment_link).query)==dict(id=['protected'],lang=['fi'],sessionId=[administrator])
    status,headers,_=request('GET',attachment_link)
    assert status==200 and headers['Content-Language']=='fi' and 'Set-Cookie' not in headers
    status,_,published=request('GET','/boardtxt?lang=fi')
    assert status==200 and not BoardPage(published).captions('/board/attachments')
    assert request('GET','/board/attachments?id=protected&lang=fi')[0]==404
    print('PASS: published board attachment link preserves viewer language and requires a session')
    card_path='/board/card?id=boardtxt&card=txtcard'
    upload_path='/board/attachment/upload?id=boardtxt&card=txtcard'
    status,_,guest_body=request('GET',card_path)
    assert status==200 and upload_path.split('?')[0].encode() not in guest_body
    with sqlite3.connect(database) as con:
        reader,=con.execute("SELECT id FROM users WHERE username='member'").fetchone()
        con.execute("INSERT INTO board_members(boardId,userId,isReadOnly) VALUES('boardtxt',?,1)",(reader,))
    status,_,reader_body=request('GET',card_path+'&sessionId='+member)
    assert status==200 and upload_path.split('?')[0].encode() not in reader_body
    status,headers,body=request('GET',card_path+'&lang=ar&sessionId='+administrator)
    assert status==200 and headers['Content-Language']=='ar' and 'Set-Cookie' not in headers
    forms=Forms()
    forms.feed(body.decode())
    fields,=[values for action,values in forms.forms if action==upload_path]
    assert fields['lang']=='ar'
    boundary='welite-card-upload-fixture'
    data=b'\x00\x01\xff\n'
    body=b''.join(
        f'--{boundary}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n'.encode()
        for key,value in fields.items())
    body+=f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="native.bin"\r\nContent-Type: application/octet-stream\r\n\r\n'.encode()
    body+=data+f'\r\n--{boundary}--\r\n'.encode()
    def upload(path):
        return request('POST',path,body,content_type='multipart/form-data; boundary='+boundary)
    guest_body=body.replace(fields['sessionId'].encode(),b'invalid-session')
    assert request('POST',upload_path,guest_body,
                   content_type='multipart/form-data; boundary='+boundary)[0]==403
    reader_body=body.replace(fields['sessionId'].encode(),member.encode())
    assert request('POST',upload_path,reader_body,
                   content_type='multipart/form-data; boundary='+boundary)[0]==403
    with sqlite3.connect(database) as con:
        con.execute("DELETE FROM board_members WHERE boardId='boardtxt' AND userId=?",(reader,))
    assert upload(upload_path.replace('card=txtcard','card=txtchild'))[0]==403
    status,headers,body_response=upload(upload_path)
    assert status==303 and 'Set-Cookie' not in headers,(status,body_response)
    assert parse_qs(urlsplit(headers['Location']).query)['lang']==['ar']
    status,headers,body_response=request('GET',headers['Location'])
    assert status==200 and headers['Content-Language']=='ar' and b'dir="rtl"' in body_response
    assert upload(upload_path)[0]==403
    with sqlite3.connect(database) as con:
        identity,=con.execute("SELECT id FROM attachments WHERE cardId='txtcard' AND name='native.bin'").fetchone()
    download='/board/attachment?id=boardtxt&card=txtcard&file='+identity+'&sessionId='+administrator
    status,headers,downloaded=request('GET',download)
    assert status==200 and downloaded==data and 'Set-Cookie' not in headers
    raw_download = '/api/attachment/download/' + identity + '?' + urlencode(dict(token=administrator, raw=1))
    for url in (download, raw_download):
        status, headers, partial = request('GET', url, extra_headers={'Range': 'bytes=1-3'})
        assert status == 206 and partial == data[1:4], (url, status, partial)
        assert headers['Content-Range'] == f'bytes 1-3/{len(data)}'
        assert headers['Accept-Ranges'] == 'bytes'
        status, headers, partial = request('GET', url, extra_headers={'Range': 'bytes=-0'})
        assert status == 416 and not partial
        assert headers['Content-Range'] == f'bytes */{len(data)}'
        status, _, complete = request('GET', url, extra_headers={'Range': 'bytes=1-3', 'If-Range': '"stale"'})
        assert status == 200 and complete == data
    print('PASS: HTML4 and raw REST attachment downloads honor byte ranges')
    print('PASS: native multipart card upload scopes the action, rejects replay and downloads exact bytes')
    original_timestamp = '2023-03-01T01:02:03.000Z'
    with sqlite3.connect(database) as con:
        con.execute("UPDATE attachments SET createdAt=? WHERE id=?", (original_timestamp, identity))
        con.execute("UPDATE cards SET coverId=? WHERE id='txtcard'", (identity,))
    for include_files in ('true', 'false'):
        status, _, archive = request('GET', '/api/boards/boardtxt/exportZip?' +
                                    urlencode(dict(token=administrator, fields='attachments', attachments=include_files)))
        assert status == 200, archive
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            document = json.loads(bundle.read('wekan.json'))
            attachment, = document['attachments']
            assert next(card for card in document['cards'] if card['_id'] == 'txtcard')['coverId'] == identity
            assert attachment['createdAt'] == original_timestamp and attachment['size'] == len(data)
            assert bool(attachment['archivePath']) == (include_files == 'true')
            if attachment['archivePath']:
                assert bundle.read(attachment['archivePath']) == data
        status, _, result = request('POST', '/api/import/zip?' +
                                    urlencode(dict(token=administrator, newBoard=1)),
                                    archive, content_type='application/zip')
        assert status == 200, result
        with sqlite3.connect(database) as con:
            imported_board = json.loads(result)['boardId']
            attachments = con.execute("SELECT id,createdAt,size FROM attachments WHERE boardId=?",
                                      (imported_board,)).fetchall()
            cover, = con.execute("SELECT coverId FROM cards WHERE boardId=? AND title='Hidden until expanded'",
                                 (imported_board,)).fetchone()
        if include_files == 'true':
            new_id, timestamp, size = attachments[0]
            assert (cover, timestamp, size) == (new_id, original_timestamp, len(data))
            assert cover != identity
        else:
            assert not attachments and not cover
    status, _, without_attachments = request('GET', '/api/boards/boardtxt/export?' +
                                             urlencode(dict(token=administrator, fields='description')))
    assert status == 200, without_attachments
    assert all('coverId' not in card for card in json.loads(without_attachments)['cards'])
    incomplete = io.BytesIO()
    with zipfile.ZipFile(incomplete, 'w') as bundle:
        bundle.writestr('wekan.json', json.dumps(dict(
            title='Missing attachment archive entry',
            attachments=[dict(_id='missing', name='missing.bin', archivePath='attachments/missing.bin')],
        )))
    status, _, result = request('POST', '/api/import/zip?' +
                                urlencode(dict(token=administrator, newBoard=1)),
                                incomplete.getvalue(), content_type='application/zip')
    assert status == 400, result
    with sqlite3.connect(database) as con:
        assert con.execute("SELECT count(*) FROM boards WHERE title='Missing attachment archive entry'").fetchone() == (0,)
    status, _, metadata = request('GET', '/api/boards/boardtxt/export?' +
                                  urlencode(dict(token=administrator, attachments='false')))
    assert status == 200, metadata
    payload = json.loads(metadata)
    assert 'file' not in payload['attachments'][0]
    for value, expected in ((None, 200), (False, 400)):
        if value is not None:
            payload['attachments'][0]['file'] = value
        status, _, result = request('POST', '/api/boards/import?' + urlencode(dict(token=administrator)),
                                    json.dumps(dict(board=payload)).encode())
        assert status == expected, result
        if status == 200:
            with sqlite3.connect(database) as con:
                imported = json.loads(result)['_id']
                assert con.execute("SELECT count(*) FROM attachments WHERE boardId=?", (imported,)).fetchone() == (0,)
                assert con.execute("SELECT count(*) FROM cards WHERE boardId=?", (imported,)).fetchone() == (3,)
    with sqlite3.connect(database) as con:
        con.execute("CREATE TABLE IF NOT EXISTS _wl_scrum_sprints(id TEXT PRIMARY KEY, boardId TEXT NOT NULL, document TEXT NOT NULL)")
        for board, sprint in [('boardtxt', 'native-sprint'), ('boardnone', 'foreign-sprint')]:
            con.execute("INSERT INTO _wl_scrum_sprints VALUES(?,?,?)", (sprint, board, json.dumps(dict(
                _id=sprint, boardId=board, name=sprint, state='planned',
                plannedStart=1790812800000, plannedEnd=1791504000000,
                provenance=dict(system='taiga', recordId='original-' + sprint)))))
    try:
        for fields in ('scrum', 'description'):
            status, _, body = request('GET', '/api/boards/boardtxt/export/taiga?' +
                                      urlencode(dict(token=administrator, fields=fields)))
            assert status == 200, body
            milestones = json.loads(body)['milestones']
            assert [(row['name'], row['slug']) for row in milestones] == (
                [('native-sprint', 'original-native-sprint')] if fields == 'scrum' else [])
    finally:
        with sqlite3.connect(database) as con:
            con.execute("DELETE FROM _wl_scrum_sprints WHERE id IN ('native-sprint','foreign-sprint')")
    jira = dict(board=dict(name='Jira issue types'), issues=[
        dict(key='TEST-1', fields=dict(summary='Imported bug', issuetype=dict(name='Bug'),
                                      status=dict(name='In progress', statusCategory=dict(key='indeterminate'))))])
    jira['issues'][0]['fields']['description'] = dict(type='doc', content=[
        dict(type='paragraph', content=[dict(type='text', text='Hello '),
                                       dict(type='mention', attrs=dict(text='@Ana'))]),
        dict(type='bulletList', content=[dict(type='listItem', content=[
            dict(type='paragraph', content=[dict(type='emoji', attrs=dict(text='✓')),
                                           dict(type='hardBreak'),
                                           dict(type='inlineCard', attrs=dict(url='https://example.test'))])])]),
    ])
    jira['issues'][0]['fields']['comment'] = dict(total=2, comments=[
        dict(body='Imported comment', author=dict(displayName='Jira reviewer'),
             created='2026-10-10T12:30:00.000+0200'),
    ])
    jira['issues'][0]['fields']['fixVersions'] = [
        dict(id='10050', name='Released', released=True, releaseDate='2026-10-10', description='Release notes'),
        dict(id='10051', name='Planned', released=False),
        dict(id='10050', name='Released', released=True),
    ]
    query = urlencode(dict(token=administrator, source='jira'))
    for issue_type, expected in [('Bug', 200), ('x' * 101, 400)]:
        jira['issues'][0]['fields']['issuetype']['name'] = issue_type
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(jira).encode())
        assert status == expected, body
        if status == 200:
            imported = json.loads(body)['_id']
            status, _, body = request('GET', '/api/boards/' + imported + '/export/jira?' +
                                      urlencode(dict(token=administrator, fields='scrum')))
            assert status == 200, body
            fields = json.loads(body)['issues'][0]['fields']
            with sqlite3.connect(database) as con:
                comment = con.execute(
                    "SELECT c.text,json_extract(u.profile_json,'$.fullname'),u.loginDisabled "
                    "FROM card_comments c JOIN cards a ON a.id=c.cardId JOIN users u ON u.id=c.userId "
                    "WHERE a.boardId=?", (imported,)).fetchone()
                assert comment == ('Jira reviewer: Imported comment', 'Jira reviewer', 1), comment
                detail, = con.execute('SELECT detail FROM _wl_import_recovery WHERE boardId=?',
                                      (imported,)).fetchone()
                assert 'only part of this issue' in detail
            comment_export = '/api/boards/' + imported + '/export/jira?'
            status, _, comment_body = request('GET', comment_export +
                urlencode(dict(token=administrator, fields='comments,people')))
            assert status == 200, comment_body
            comment_dump = json.loads(comment_body)
            exported_comment = comment_dump['issues'][0]['fields']['comment']['comments'][0]
            assert exported_comment['author']['displayName'] == 'Jira reviewer'
            status, _, body_without_people = request('GET', comment_export +
                urlencode(dict(token=administrator, fields='comments')))
            assert status == 200, body_without_people
            assert json.loads(body_without_people)['issues'][0]['fields']['comment']['comments'][0]['author'] == {}
            status, _, reimport = request('POST', '/api/boards/import?' + query, json.dumps(comment_dump).encode())
            assert status == 200, reimport
            with sqlite3.connect(database) as con:
                text, = con.execute('SELECT c.text FROM card_comments c JOIN cards a ON a.id=c.cardId '
                                    'WHERE a.boardId=?', (json.loads(reimport)['_id'],)).fetchone()
                assert text == 'Jira reviewer: Imported comment'
            status, _, description_body = request('GET', '/api/boards/' + imported + '/export/jira?' +
                urlencode(dict(token=administrator, fields='description')))
            assert status == 200, description_body
            assert json.loads(description_body)['issues'][0]['fields']['description'] == (
                'Hello @Ana\n✓\nhttps://example.test')
            assert fields['issuetype'] == {'name': 'Bug'}
            assert fields['status']['statusCategory'] == {'key': 'indeterminate'}
            assert fields['fixVersions'] == [
                dict(id='10050', name='Released', released=True, releaseDate='2026-10-10', description='Release notes'),
                dict(id='10051', name='Planned', released=False),
            ]
    jira['issues'][0]['fields']['issuetype']['name'] = 'Bug'
    jira['issues'].append(dict(key='TEST-2', fields=dict(summary='Conflicting status',
        status=dict(name='In progress', statusCategory=dict(key='done')))))
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(jira).encode())
    assert status == 400, body
    jira['issues'].pop()
    jira['issues'][0]['fields']['customfield_10016'] = 0
    jira['wekanScrumMapping'] = dict(estimateFieldId='customfield_10016', estimateUnit='hours')
    jira['schema'] = {'customfield_10016': {'type': 'number'}}
    for estimate, expected in [(0, 200), ('0', 400), (-1, 400)]:
        jira['issues'][0]['fields']['customfield_10016'] = estimate
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(jira).encode())
        assert status == expected, body
        if status == 200:
            imported = json.loads(body)['_id']
            status, _, body = request('GET', '/api/boards/' + imported + '/export/jira?' +
                                      urlencode(dict(token=administrator, fields='scrum,custom-fields')))
            assert status == 200, body
            dump = json.loads(body)
            assert dump['wekanScrumMapping'] == jira['wekanScrumMapping']
            assert dump['issues'][0]['fields']['customfield_10016'] == 0
            status, _, body = request('GET', '/api/boards/' + imported + '/export?' +
                                      urlencode(dict(token=administrator, fields='scrum,custom-fields')))
            assert status == 200, body
            board = json.loads(body)
            definition = next(field for field in board['customFields']
                              if field['settings'].get('jiraEstimateFieldId') == 'customfield_10016')
            assert board['scrum'] == dict(enabled=True, estimateSource='customField',
                                         estimateCustomFieldId=definition['_id'], estimateUnit='hours')
            status, _, body = request('GET', '/api/boards/' + imported + '/export?' +
                                      urlencode(dict(token=administrator, fields='description')))
            assert status == 200 and b'estimateCustomFieldId' not in body, body
    jira.pop('wekanScrumMapping')
    jira['issues'][0]['fields']['customfield_10016'] = 0
    story_points = dict(type='number', custom='com.pyxis.greenhopper.jira:jsw-story-points')
    jira['schema']['customfield_10016'] = story_points
    for ambiguous in (False, True):
        if ambiguous:
            jira['schema']['customfield_10017'] = story_points
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(jira).encode())
        assert status == 200, body
        imported = json.loads(body)['_id']
        status, _, body = request('GET', '/api/boards/' + imported + '/export/jira?' +
                                  urlencode(dict(token=administrator, fields='scrum,custom-fields')))
        assert status == 200, body
        dump = json.loads(body)
        if ambiguous:
            assert 'wekanScrumMapping' not in dump
        else:
            assert dump['wekanScrumMapping'] == dict(estimateFieldId='customfield_10016', estimateUnit='points')
            assert dump['issues'][0]['fields']['customfield_10016'] == 0
    ranked = dict(
        schema={'customfield_10020': {'custom': 'com.pyxis.greenhopper.jira:gh-lexo-rank'}},
        names={'customfield_10021': 'Rank'},
        issues=[dict(key='RANK-' + str(i), fields=dict(summary=title, customfield_10020=rank,
                     customfield_10021='ignored'))
                for i, (title, rank) in enumerate([('Last', '0|b:'), ('First', '0|a:'),
                                                  ('Second', '0|a:'), ('Unranked', None)])],
    )
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(ranked).encode())
    assert status == 200, body
    imported = json.loads(body)['_id']
    status, _, body = request('GET', '/api/boards/' + imported + '/export?' +
                              urlencode(dict(token=administrator, fields='scrum')))
    assert status == 200, body
    ranks = {card['title']: card.get('scrum', {}).get('backlogRank') for card in json.loads(body)['cards']}
    assert ranks == {'[RANK-1] First': 1, '[RANK-2] Second': 2, '[RANK-0] Last': 3, '[RANK-3] Unranked': None}
    ranked['names']['customfield_10022'] = 'Sprint'
    ranked['issues'][0]['fields']['customfield_10022'] = [
        dict(id=7, name='Future sprint', state='future', startDate='2026-10-01', endDate='2026-10-09'),
        'Sprint@ae[id=8,state=ACTIVE,name=Active, sprint,startDate=2026-10-10,endDate=2026-10-19]',
        dict(id=9, name='Closed sprint', state='closed'),
        'unrecognized representation',
    ]
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(ranked).encode())
    assert status == 200, body
    imported = json.loads(body)['_id']
    status, _, body = request('GET', '/api/boards/' + imported + '/export/taiga?' +
                              urlencode(dict(token=administrator, fields='scrum')))
    assert status == 200, body
    with sqlite3.connect(database) as con:
        detail, = con.execute('SELECT detail FROM _wl_import_recovery WHERE boardId=?', (imported,)).fetchone()
        assert '/issues/0/customfield_10022: unrecognized Jira sprint skipped' in detail
        assert '/issues/0/customfield_10022: multiple Jira sprint assignments; kept sprint 8' in detail
    dump = json.loads(body)
    assert [row['name'] for row in dump['milestones']] == ['Future sprint', 'Active, sprint']
    assert next(row for row in dump['user_stories'] if row['subject'] == '[RANK-0] Last')['milestone'] == 'Active, sprint'
    status, _, markdown = request('GET', '/api/boards/' + imported + '/export/markdown?' +
                                  urlencode(dict(token=administrator, fields='scrum')))
    assert status == 200, markdown
    assert b'Sprint: Active, sprint <!-- wekan:sprint -->' in markdown, markdown
    status, _, markdown = request('GET', '/api/boards/' + imported + '/export/markdown?' +
                                  urlencode(dict(token=administrator, fields='description')))
    assert status == 200 and b'<!-- wekan:sprint -->' not in markdown, markdown
    with sqlite3.connect(database) as con:
        con.execute("CREATE TABLE IF NOT EXISTS _wl_scrum_releases(id TEXT PRIMARY KEY, boardId TEXT NOT NULL, document TEXT NOT NULL)")
        for release_id, board_id, name, state in (
            ('native-first', imported, 'First', 'planned'),
            ('native-second', imported, 'Second', 'released'),
            ('native-hidden', imported, 'Hidden', 'cancelled'),
            ('native-foreign', 'boardnone', 'Foreign', 'planned'),
        ):
            con.execute("INSERT INTO _wl_scrum_releases VALUES(?,?,?)",
                        (release_id, board_id, json.dumps(dict(_id=release_id, boardId=board_id,
                                                             name=name, state=state))))
        con.execute("UPDATE cards SET extra_json=json_patch(extra_json,?) WHERE boardId=? AND title=?",
                    (json.dumps(dict(scrum=dict(releaseId='native-first', releaseIds=[
                        'native-second', 'native-hidden', 'native-foreign', 'native-first',
                    ]))), imported, '[RANK-0] Last'))
    path = '/api/boards/' + imported + '/export/markdown?'
    for fields in ('scrum', 'description'):
        status, _, markdown = request('GET', path + urlencode(dict(token=administrator, fields=fields)))
        assert status == 200, markdown
        releases = [line.strip() for line in markdown.splitlines() if b'<!-- wekan:release -->' in line]
        assert releases == ([b'Release: First <!-- wekan:release -->', b'Release: Second <!-- wekan:release -->']
                            if fields == 'scrum' else []), markdown
    for fields in ('scrum', 'description'):
        status, _, body = request('GET', '/api/boards/' + imported + '/export/gitlab?' +
                                  urlencode(dict(token=administrator, fields=fields)))
        assert status == 200, body
        issue = next(row for row in json.loads(body) if row['title'] == '[RANK-0] Last')
        if fields == 'scrum':
            assert issue['iteration']['title'] == 'Active, sprint'
            assert issue['iteration']['start_date'] == '2026-10-10'
        else:
            assert 'iteration' not in issue

    def jira_export(board, fields):
        status, _, body = request('GET', '/api/boards/' + board + '/export/jira?' +
                                  urlencode(dict(token=administrator, fields=fields)))
        assert status == 200, body
        return json.loads(body)

    jira = jira_export(imported, 'scrum')
    sprint_key, = [key for key, schema in jira['schema'].items()
                   if schema.get('custom') == 'com.pyxis.greenhopper.jira:gh-sprint']
    assert jira['names'][sprint_key] == 'Sprint'
    rank_key, = [key for key, schema in jira['schema'].items()
                 if schema.get('custom') == 'com.pyxis.greenhopper.jira:gh-lexo-rank']
    exported_ranks = {issue['fields']['summary']: issue['fields'].get(rank_key) for issue in jira['issues']}
    assert exported_ranks == {'[RANK-1] First': '0|000001:', '[RANK-2] Second': '0|000002:',
                              '[RANK-0] Last': '0|000003:', '[RANK-3] Unranked': None}

    assigned, = next(issue['fields'][sprint_key] for issue in jira['issues']
                     if issue['fields']['summary'] == '[RANK-0] Last')
    assert (assigned['id'], assigned['name'], assigned['state']) == ('8', 'Active, sprint', 'future')
    assert assigned['startDate'].startswith('2026-10-10')
    assert assigned['endDate'].startswith('2026-10-19')
    omitted = jira_export(imported, 'description')
    assert sprint_key not in omitted.get('schema', {})
    assert all(sprint_key not in issue['fields'] for issue in omitted['issues'])
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(jira).encode())
    assert status == 200, body
    reloaded = jira_export(json.loads(body)['_id'], 'scrum')
    assert any(issue['fields'].get(sprint_key) == [assigned] for issue in reloaded['issues'])
    links = dict(issues=[
        dict(key='LINK-1', fields=dict(summary='Source', issuelinks=[
            dict(type=dict(name='Blocks'), inwardIssue=dict(id='42')),
            dict(type=dict(name='Fixes'), outwardIssue=dict(key='LINK-3')),
            dict(type=dict(name='Relates'), outwardIssue=dict(key='OTHER-1')),
            dict(type=dict(name='Duplicate'), outwardIssue=dict(key='LINK-2')),
        ])),
        dict(id='42', key='LINK-2', fields=dict(summary='Blocker', issuelinks=[
            dict(type=dict(name='Blocks'), outwardIssue=dict(key='LINK-1')),
        ])),
        dict(key='LINK-3', fields=dict(summary='Fix target')),
    ])
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(links).encode())
    assert status == 200, body
    linked_board = json.loads(body)['_id']
    expected_links = {'Blocks': ('inwardIssue', '[LINK-2] Blocker'), 'Fixes': ('outwardIssue', '[LINK-3] Fix target'),
                      'Duplicate': ('outwardIssue', '[LINK-2] Blocker')}

    def assert_jira_links(board):
        transfer = jira_export(board, 'dependencies')
        issues = transfer['issues']
        by_key = {issue['key']: issue['fields']['summary'] for issue in issues}
        exported = [(link['type']['name'], direction, by_key[link[direction]['key']])
                    for issue in issues for link in issue['fields'].get('issuelinks', [])
                    for direction in ('inwardIssue', 'outwardIssue') if direction in link]
        assert len(exported) == 3
        assert {name: (direction, target) for name, direction, target in exported} == expected_links
        assert all('issuelinks' not in issue['fields']
                   for issue in jira_export(board, 'description')['issues'])
        return transfer

    with sqlite3.connect(database) as con:
        detail, = con.execute('SELECT detail FROM _wl_import_recovery WHERE boardId=?',
                              (linked_board,)).fetchone()
        assert '/issues/0/fields/issuelinks/2: linked issue is outside this import' in detail
    status, _, body = request('POST', '/api/boards/import?' + query,
                              json.dumps(assert_jira_links(linked_board)).encode())
    assert status == 200, body
    assert_jira_links(json.loads(body)['_id'])
    ranked['names']['customfield_10023'] = 'Epic Link'
    ranked['issues'][0]['fields']['customfield_10023'] = 'RANK-1'
    ranked['issues'][1]['id'] = 'numeric-source-id'
    ranked['issues'][2]['fields']['customfield_10023'] = 'RANK-99'
    ranked['issues'][3]['fields']['customfield_10023'] = 'RANK-3'
    ranked['issues'].extend([
        dict(key='RANK-4', fields=dict(summary='Parent by ID', parent=dict(id='numeric-source-id'),
                                      customfield_10023='RANK-0')),
        dict(key='RANK-5', fields=dict(summary='Parent by key', parent=dict(key='RANK-4'))),
        dict(key='RANK-6', fields=dict(summary='Missing parent', parent=dict(key='RANK-999'))),
    ])
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(ranked).encode())
    assert status == 200, body
    reply = json.loads(body)
    with sqlite3.connect(database) as con:
        report, = con.execute('SELECT detail FROM _wl_import_recovery WHERE boardId=?',
                              (reply['_id'],)).fetchone()
        assert '"RANK-99"' in report, report
        assert 'circular Jira parent link' in report, report
        assert '"RANK-999"' in report, report
        cards = {title: (identity, parent) for identity, title, parent in
                 con.execute('SELECT id,title,parentId FROM cards WHERE boardId=?', (reply['_id'],))}
    assert cards['[RANK-0] Last'][1] == cards['[RANK-1] First'][0]
    assert cards['[RANK-4] Parent by ID'][1] == cards['[RANK-1] First'][0]
    assert cards['[RANK-5] Parent by key'][1] == cards['[RANK-4] Parent by ID'][0]
    assert not cards['[RANK-6] Missing parent'][1]
    assert not cards['[RANK-2] Second'][1] and not cards['[RANK-3] Unranked'][1]
    status, _, body = request('GET', '/api/boards/' + reply['_id'] + '/export?' +
                              urlencode(dict(token=administrator, fields='custom-fields')))
    assert status == 200, body
    assert [field['name'] for field in json.loads(body)['customFields']] == ['Rank']

    export_path = '/api/boards/' + reply['_id'] + '/export/jira?'
    for fields in ('subtasks', 'description'):
        status, _, body = request('GET', export_path + urlencode(dict(token=administrator, fields=fields)))
        assert status == 200, body
        dump = json.loads(body)
        issues = {issue['fields']['summary']: issue for issue in dump['issues']}
        if fields == 'description':
            assert all('parent' not in issue['fields'] for issue in issues.values())
            continue
        assert issues['[RANK-5] Parent by key']['fields']['parent']['key'] == issues['[RANK-4] Parent by ID']['key']
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(dump).encode())
        assert status == 200, body
        with sqlite3.connect(database) as con:
            reimported = {title: (identity, parent) for identity, title, parent in
                          con.execute('SELECT id,title,parentId FROM cards WHERE boardId=?',
                                      (json.loads(body)['_id'],))}
        assert reimported['[RANK-0] Last'][1] == reimported['[RANK-1] First'][0]
        assert reimported['[RANK-4] Parent by ID'][1] == reimported['[RANK-1] First'][0]
        assert reimported['[RANK-5] Parent by key'][1] == reimported['[RANK-4] Parent by ID'][0]

    timed = dict(issues=[
        dict(key='TIME-1', fields=dict(summary='Tracked', updated='2026-10-09T12:30:00.000+0200', resolutiondate='2026-10-10T12:30:00.000+0200', timetracking=dict(timeSpentSeconds=5400, originalEstimateSeconds=7200),
                                       timespent=1, timeestimate=0)),
        dict(key='TIME-2', fields=dict(summary='Zero', timetracking=dict(timeSpentSeconds=None), timespent=0)),
    ])
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(timed).encode())
    assert status == 200, body
    status, _, body = request('GET', '/api/boards/' + json.loads(body)['_id'] + '/export/jira?' +
                              urlencode(dict(token=administrator, fields='dates')))
    assert status == 200, body
    tracked = next(issue['fields'] for issue in json.loads(body)['issues'] if issue['fields']['summary'] == '[TIME-1] Tracked')
    assert tracked['updated'] == '2026-10-09T10:30:00.000Z'
    assert tracked['resolutiondate'] == '2026-10-10T10:30:00.000Z'
    assert {issue['fields']['summary']: issue['fields']['timetracking']['timeSpentSeconds']
            for issue in json.loads(body)['issues']} == {'[TIME-1] Tracked': 5400, '[TIME-2] Zero': 0}
    status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(timed).encode())
    assert status == 200, body
    status, _, body = request('GET', '/api/boards/' + json.loads(body)['_id'] + '/export/jira?' +
                              urlencode(dict(token=administrator, fields='custom-fields')))
    assert status == 200, body
    estimates = {issue['fields']['summary']: issue['fields'].get('timetracking')
                 for issue in json.loads(body)['issues']}
    assert estimates == {'[TIME-1] Tracked': dict(originalEstimateSeconds=7200, remainingEstimateSeconds=0), '[TIME-2] Zero': None}
    for invalid in ('5400', -1, 1.5):
        timed['issues'][0]['fields']['timetracking']['timeSpentSeconds'] = invalid
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(timed).encode())
        assert status == 400, body

    bmp = (
        struct.pack('<2sIHHI', b'BM', 58, 0, 0, 54)
        + struct.pack('<IiiHHIIiiII', 40, 1, 1, 1, 24, 0, 4, 0, 0, 0, 0)
        + bytes((0, 0, 255, 0))
    )
    bmp32 = (
        struct.pack('<2sIHHI', b'BM', 58, 0, 0, 54)
        + struct.pack('<IiiHHIIiiII', 40, 1, -1, 1, 32, 0, 4, 0, 0, 0, 0)
        + bytes((0, 132, 255, 255))
    )
    bmp16 = (
        struct.pack('<2sIHHI', b'BM', 58, 0, 0, 54)
        + struct.pack('<IiiHHIIiiII', 40, 1, 1, 1, 16, 0, 4, 0, 0, 0, 0)
        + struct.pack('<H', 0x8000 | (31 << 10) | (16 << 5)) + bytes(2)
    )
    def indexed_bmp(depth, pixel, palette_count=2):
        palette = bytes((0, 0, 0, 0, 0, 132, 255, 0))
        return (struct.pack('<2sIHHI', b'BM', 66, 0, 0, 62)
                + struct.pack('<IiiHHIIiiII', 40, 1, 1, 1, depth, 0, 4, 0, 0, palette_count, 0)
                + palette + bytes((pixel, 0, 0, 0)))

    bmp1, bmp4, bmp8 = indexed_bmp(1, 0x80, 0), indexed_bmp(4, 0x10), indexed_bmp(8, 1)
    def masked_bmp(depth, masks, pixel):
        return (struct.pack('<2sIHHI', b'BM', 70, 0, 0, 66)
                + struct.pack('<IiiHHIIiiII', 40, 1, 1, 1, depth, 3, 4, 0, 0, 0, 0)
                + struct.pack('<IIII', *masks, pixel))

    bmp565 = masked_bmp(16, (0xf800, 0x07e0, 0x001f), 0xf800 | (33 << 5))
    bmp32_masks = masked_bmp(32, (0x000000ff, 0x0000ff00, 0x00ff0000), 0x000084ff)
    def alpha_bmp(dib_size, alpha_mask=0xff000000):
        pixel_offset = 14 + dib_size
        return (struct.pack('<2sIHHI', b'BM', pixel_offset + 4, 0, 0, pixel_offset)
                + struct.pack('<IiiHHIIiiII', dib_size, 1, 1, 1, 32, 3, 4, 0, 0, 0, 0)
                + struct.pack('<IIII', 0xff0000, 0xff00, 0xff, alpha_mask)
                + bytes(dib_size - 56) + bytes((0, 0, 255, 96)))

    bmp_v4, bmp_v5 = alpha_bmp(108), alpha_bmp(124)
    bmp_core24 = (struct.pack('<2sIHHI', b'BM', 30, 0, 0, 26)
                  + struct.pack('<IHHHH', 12, 1, 1, 1, 24) + bytes((0, 132, 255, 0)))
    bmp_core1 = (struct.pack('<2sIHHI', b'BM', 36, 0, 0, 32)
                 + struct.pack('<IHHHH', 12, 1, 1, 1, 1) + bytes((0, 0, 0, 0, 132, 255, 0x80, 0, 0, 0)))
    def rle_bmp(depth, width, pixels):
        palette = bytes((0, 0, 0, 0, 0, 132, 255, 0))
        return (struct.pack('<2sIHHI', b'BM', 62 + len(pixels), 0, 0, 62)
                + struct.pack('<IiiHHIIiiII', 40, width, 1, 1, depth, 1 if depth == 8 else 2,
                              len(pixels), 0, 0, 2, 0)
                + palette + pixels)

    bmp_rle8 = rle_bmp(8, 1, bytes((1, 1, 0, 1)))
    bmp_rle4 = rle_bmp(4, 1, bytes((1, 0x10, 0, 0, 0, 1)))
    tga = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, 1, 1, 24, 32) + bytes((0, 0, 255))
    tga_rle_header = struct.pack('<BBBHHBHHHHBB', 0, 0, 10, 0, 0, 0, 0, 0, 3, 1, 24, 32)
    tga_rle = tga_rle_header + bytes((0x81, 0, 0, 255, 0x00, 0, 255, 0))
    tga_alpha_header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, 1, 1, 32, 40)
    tga_alpha = tga_alpha_header + bytes((0, 0, 255, 96))
    tga_alpha_rle = tga_alpha_header[:2] + bytes((10,)) + tga_alpha_header[3:] + bytes((0x80, 0, 0, 255, 96))
    tga_gray_header = struct.pack('<BBBHHBHHHHBB', 0, 0, 3, 0, 0, 0, 0, 0, 1, 1, 8, 32)
    tga_gray = tga_gray_header + bytes((123,))
    tga_gray_rle = tga_gray_header[:2] + bytes((11,)) + tga_gray_header[3:] + bytes((0x80, 123))
    tga_gray_alpha_header = tga_gray_header[:-2] + bytes((16, 40))
    tga_gray_alpha = tga_gray_alpha_header + bytes((123, 96))
    tga_gray_alpha_rle = tga_gray_alpha_header[:2] + bytes((11,)) + tga_gray_alpha_header[3:] + bytes((0x80, 123, 96))
    tga_555_header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, 1, 1, 15, 32)
    tga_555 = tga_555_header + struct.pack('<H', (31 << 10) | (16 << 5))
    tga_555a_rle = struct.pack('<BBBHHBHHHHBB', 0, 0, 10, 0, 0, 0, 0, 0, 1, 1, 16, 33) + b'\x80' + tga_555[-2:]
    tga_indexed_header = struct.pack('<BBBHHBHHHHBB', 0, 1, 1, 17, 1, 24, 0, 0, 1, 1, 8, 32)
    tga_indexed = tga_indexed_header + bytes((0, 132, 255, 17))
    tga_indexed_rle_header = struct.pack('<BBBHHBHHHHBB', 0, 1, 9, 300, 1, 32, 0, 0, 1, 1, 16, 32)
    tga_indexed_rle = tga_indexed_rle_header + bytes((0, 0, 255, 96, 0x80)) + struct.pack('<H', 300)
    from view import has_test_gif, has_test_tiff, load_test_webp, make_tiff
    tiff = make_tiff(bytes((128,)), 1)
    compressed_tiff = make_tiff(zlib.compress(bytes((128,))), 8)
    tiff_preview = int(has_test_tiff())
    gif_preview = has_test_gif()
    gif = bytes.fromhex('47494638396102000100800000ff000000ff00'
                        '21f90401000001002c0000000002000100000202440a003b')
    webp_preview = int(load_test_webp() is not None)
    webp = bytes.fromhex('524946461c000000574542505650384c100000002f000000000750c2fe47ff0311d1ff00')
    qoi_end = bytes(7) + b'\x01'
    qoi_header = struct.pack('>4sIIBB', b'qoif', 1, 1, 4, 0)
    qoi = qoi_header + bytes((0xff, 255, 0, 0, 96)) + qoi_end
    qoi_mixed = (struct.pack('>4sIIBB', b'qoif', 6, 1, 3, 0)
                 + bytes((0xfe, 1, 2, 3, 0x7f, 0xa1, 0x88, 0xc1, 0x17)) + qoi_end)
    def png_chunk(kind, payload):
        return struct.pack('>I', len(payload)) + kind + payload + struct.pack('>I', zlib.crc32(kind + payload))

    icon_png = (b'\x89PNG\r\n\x1a\n'
                + png_chunk(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 6, 0, 0, 0))
                + png_chunk(b'IDAT', zlib.compress(bytes((0, 255, 0, 0, 96))))
                + png_chunk(b'IEND', b''))
    jpeg = base64.b64decode(
        '/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAgEBAQEBAUFBQUFBQYGBgYGBgYGBgYGBgYHBwcICAgHBwcGBgcH'
        'CAgICAkJCQgICAgJCQoKCgwMCwsODg4RERT/xABMAAEBAAAAAAAAAAAAAAAAAAAABwEBAQAAAAAAAAAAAAAAAAAABQcQAQAAAAAAAAAAAAAAAAAA'
        'AAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAEAAgDASIAAhEAAxEA/9oADAMBAAIRAxEAPwCOAL+Lf//Z')
    icon = struct.pack('<HHHBBBBHHII', 0, 1, 1, 1, 1, 0, 0, 1, 32, len(icon_png), 22) + icon_png
    def bitmap_icon(bits, bitmap, mask):
        dib = struct.pack('<IiiHHIIiiII', 40, 1, 2, 1, bits, 0, 0, 0, 0, 0, 0)
        entry = dib + bitmap + mask
        return struct.pack('<HHHBBBBHHII', 0, 1, 1, 1, 1, 0, 0, 1, bits, len(entry), 22) + entry

    icon_bgra = bitmap_icon(32, bytes((0, 0, 255, 96)), bytes(4))
    icon_masked = bitmap_icon(24, bytes((0, 0, 255, 0)), bytes((128, 0, 0, 0)))
    icon_opaque = bitmap_icon(32, bytes((0, 0, 255, 0)), bytes(4))
    cursor_bgra = icon_bgra[:2] + b'\x02' + icon_bgra[3:10] + bytes(4) + icon_bgra[14:]
    icon_no_mask = bitmap_icon(24, bytes((0, 0, 255, 0)), b'')
    def pcx_header(planes, encoding, height=1, stride=2, bits=8):
        header = bytearray(128)
        header[:4] = bytes((10, 5, encoding, bits))
        header[65] = planes
        struct.pack_into('<H', header, 10, height - 1)
        struct.pack_into('<H', header, 66, stride)
        return bytes(header)

    pcx_rgb = pcx_header(3, 1) + bytes((0xc2, 255, 0xc2, 132, 0xc2, 0))
    pcx_palette = bytes((12, 255, 132, 0)) + bytes(255 * 3)
    pcx_indexed = pcx_header(1, 0) + bytes(2) + pcx_palette
    def pcx_legacy(bits, planes, index, row):
        header = bytearray(pcx_header(planes, 0, bits=bits))
        palette_offset = 16 + index * 3
        header[palette_offset:palette_offset + 3] = bytes((255, 132, 0))
        return bytes(header) + bytes(row)

    pcx_mono = pcx_legacy(1, 1, 1, (0x80, 0))
    pcx_packed2 = pcx_legacy(2, 1, 2, (0x80, 0))
    pcx_packed4 = pcx_legacy(4, 1, 11, (0xb0, 0))
    pcx_planar = pcx_legacy(1, 4, 5, (0x80, 0, 0, 0, 0x80, 0, 0, 0))
    xbm = (b'#define sample_width 1\n#define sample_height 1\n'
           b'static unsigned char sample_bits[] = { /* pixel */ 0x01 };')
    xbm_x10 = (b'#define sample_width 17\n#define sample_height 2\n'
               b'static short sample_bits[] = { 0x8001, 0xffff, 0x0000, 0x0001 };')
    opaque_rgb_samples = (tga_555, tga_indexed, bmp32, bmp16, bmp1, bmp4, bmp8, bmp565,
                          bmp32_masks, bmp_core24, bmp_core1, bmp_rle8, bmp_rle4, webp, pcx_rgb, pcx_indexed,
                          pcx_mono, pcx_packed2, pcx_packed4, pcx_planar)
    exact_samples = opaque_rgb_samples + (tga_alpha, tga_alpha_rle, tga_gray, tga_gray_rle,
                                          tga_gray_alpha, tga_gray_alpha_rle, tga_555a_rle,
                                          tga_indexed_rle, bmp_v4, bmp_v5, qoi, xbm, icon, icon_bgra, cursor_bgra, icon_masked, icon_opaque)
    digest = hashlib.sha256(identity.encode()).hexdigest()
    segments = [digest[i:i+8] for i in range(0, len(digest), 8)]
    stored = Path(database).parent.parent.joinpath('attachme', *segments[:-1], segments[-1] + '.bin')
    try:
        for mime, contents, expected in (
            ('image/x-ms-bmp', bmp, 1),
            ('Image/X-MS-BMP; name=preview.bmp', bmp, 1),
            ('image/bmp', bmp32, 1),
            ('image/bmp', bmp16, 1),
            ('image/x-ms-bmp', bmp16[:-1], 0),
            ('image/bmp', bmp1, 1),
            ('image/bmp', bmp4, 1),
            ('image/x-ms-bmp', bmp8, 1),
            ('image/bmp', indexed_bmp(8, 2), 0),
            ('image/bmp', indexed_bmp(8, 1, 3), 0),
            ('image/bmp', bmp565, 1),
            ('image/x-ms-bmp', bmp32_masks, 1),
            ('image/bmp', masked_bmp(16, (0xf800, 0x0fe0, 0x001f), 0), 0),
            ('image/bmp', masked_bmp(32, (0x000000f5, 0xff00, 0xff0000), 0), 0),
            ('image/bmp', bmp565[:65], 0),
            ('image/bmp', bmp_v4, 1),
            ('image/x-ms-bmp', bmp_v5, 1),
            ('image/bmp', alpha_bmp(108, 0xff0000), 0),
            ('image/bmp', bmp_v5[:137], 0),
            ('image/bmp', bmp_core24, 1),
            ('image/x-ms-bmp', bmp_core1, 1),
            ('image/bmp', bmp_core1[:31], 0),
            ('image/bmp', bmp_rle8, 1),
            ('image/x-ms-bmp', bmp_rle4, 1),
            ('image/bmp', rle_bmp(4, 5, bytes((0, 5, 0x10, 0x10, 0x10, 0, 0, 1))), 1),
            ('image/bmp', rle_bmp(8, 3, bytes((0, 3, 1, 0, 1, 0, 0, 1))), 1),
            ('image/bmp', rle_bmp(8, 1, bytes((0, 2, 2, 0, 0, 1))), 0),
            ('image/bmp', rle_bmp(8, 1, bytes((1, 2, 0, 1))), 0),
            ('image/bmp', bmp_rle8[:-1], 0),
            ('image/x-ms-bmp', bmp32[:-1], 0),
            ('image/tiff', tiff, tiff_preview),
            ('image/x-tiff', compressed_tiff, tiff_preview),
            ('image/tiff', tiff[:-1], 0),
            ('image/x-xbitmap', xbm, 1),
            ('image/x-xbm', xbm, 1),
            ('image/x-xbitmap', xbm_x10, 1),
            ('image/x-xbitmap', xbm_x10.replace(b', 0x0001', b''), 0),
            ('image/x-xbitmap', xbm_x10.replace(b'0xffff', b'0x10000'), 0),
            ('image/x-xbitmap', xbm.replace(b'0x01', b''), 0),
            ('image/x-xbitmap', xbm.replace(b'width 1', b'width 16000001'), 0),
            ('image/vnd.zbrush.pcx', pcx_rgb, 1),
            ('image/x-pcx', pcx_indexed, 1),
            ('image/x-pcx', pcx_mono, 1),
            ('image/x-pcx', pcx_packed2, 1),
            ('image/x-pcx', pcx_packed4, 1),
            ('image/x-pcx', pcx_planar, 1),
            ('image/x-pcx', pcx_planar[:-1], 0),
            ('image/x-pcx', pcx_header(5, 0, bits=1) + bytes(10), 0),
            ('image/pcx', pcx_indexed[:-1], 0),
            ('image/x-pcx', pcx_header(3, 1) + bytes((0xc7, 255)), 0),
            ('image/x-pcx', pcx_header(3, 1, height=32768, stride=65534) + b'\x00', 0),
            ('image/webp', webp, webp_preview),
            ('image/webp', webp[:-1], 0),
            ('image/x-win-bitmap', cursor_bgra, 1),
            ('image/vnd.microsoft.icon', icon, 1),
            ('image/x-icon', icon[:-1], 0),
            ('image/x-icon', icon_bgra, 1),
            ('image/x-icon', icon_masked, 1),
            ('image/x-icon', icon_opaque, 1),
            ('image/x-icon', icon_no_mask, 0),
            ('image/qoi', qoi, 1),
            ('image/x-qoi', qoi_mixed, 1),
            ('image/qoi', qoi[:-1], 0),
            ('image/qoi', qoi_header + b'\xc1' + qoi_end, 0),
            ('image/qoi', qoi_header + b'\xff\x01' + qoi_end, 0),
            ('image/x-tga', tga, 1),
            ('image/x-targa', tga, 1),
            ('image/x-tga', tga[:-1], 0),
            ('image/x-tga', tga_rle, 1),
            ('image/x-tga', tga_alpha, 1),
            ('image/x-targa', tga_alpha_rle, 1),
            ('image/x-targa', tga_alpha_rle[:-1], 0),
            ('image/x-tga', tga_gray, 1),
            ('image/x-targa', tga_gray_rle, 1),
            ('image/x-targa', tga_gray_rle[:-1], 0),
            ('image/x-tga', tga_gray_alpha, 1),
            ('image/x-targa', tga_gray_alpha_rle, 1),
            ('image/x-targa', tga_gray_alpha_rle[:-1], 0),
            ('image/x-tga', tga_indexed, 1),
            ('image/x-targa', tga_indexed_rle, 1),
            ('image/x-tga', tga_indexed[:-1] + bytes((18,)), 0),
            ('image/x-targa', tga_indexed_rle_header + bytes((0, 0)), 0),
            ('image/x-tga', tga_555, 1),
            ('image/x-targa', tga_555a_rle, 1),
            ('image/x-targa', tga_555a_rle[:-1], 0),
            ('image/x-targa', tga_rle[:-1], 0),
            ('image/x-tga', tga_rle_header + bytes((0x83, 0, 0, 255)), 0),
            ('image/x-portable-bitmap', b'P1\n1 1\n1\n', 1),
            ('image/x-portable-graymap', b'P2\n1 1\n255\n128\n', 1),
            ('image/x-portable-pixmap', b'P3\n1 1\n255\n255 0 0\n', 1),
            ('image/x-portable-bitmap', b'P4\n1 1\n\x80', 1),
            ('image/x-portable-graymap', b'P5\n1 1\n65535\n\x80\x00', 1),
            ('image/x-portable-anymap', b'P5\n1 1\n65536\n\x80\x00', 0),
            ('image/x-portable-pixmap', b'P6\n1 1\n255\n\xff\x00\x00', 1),
            ('image/x-portable-pixmap', b'P6\n999999 999999\n255\n', 0),
        ):
            stored.write_bytes(contents)
            with sqlite3.connect(database) as con:
                con.execute("UPDATE attachments SET type=?,size=? WHERE id=?", (mime, len(contents), identity))
            status, _, workbook = request('GET', '/api/boards/boardtxt/exportExcel?' +
                                          urlencode(dict(token=administrator, fields='card-details,attachments')))
            assert status == 200, workbook
            with zipfile.ZipFile(io.BytesIO(workbook)) as bundle:
                images = [name for name in bundle.namelist() if name.startswith('xl/media/')]
                assert len(images) == expected
                for image in images:
                    png = bundle.read(image)
                    assert png.startswith(bytes.fromhex('89504e470d0a1a0a'))
                    if contents == xbm_x10:
                        assert struct.unpack_from('>II', png, 16) == (17, 2)
                    if contents in exact_samples or contents == xbm_x10:
                        offset, chunks, transparent = 8, [], None
                        while offset < len(png):
                            length, kind = struct.unpack_from('>I4s', png, offset)
                            if kind == b'IDAT':
                                chunks.append(png[offset + 8:offset + 8 + length])
                            elif kind == b'tRNS':
                                transparent = png[offset + 8:offset + 8 + length]
                            offset += 12 + length
                        depth, color_type = png[24:26]
                        assert depth in (8, 16)
                        if contents == xbm_x10:
                            channels = {0: 1, 2: 3, 4: 2, 6: 4}[color_type]
                            pixel_bytes = channels * (depth // 8)
                            rows = zlib.decompress(b''.join(chunks))
                            stride = 1 + 17 * pixel_bytes
                            for row, black_pixels in enumerate(((0, 15, 16), (16,))):
                                start = row * stride
                                assert rows[start] == 0
                                for column in range(17):
                                    offset = start + 1 + column * pixel_bytes
                                    assert rows[offset] == (0 if column in black_pixels else 255)
                            continue
                        if contents in (tga_gray, tga_gray_rle):
                            expected = {0: (123,), 2: (123, 123, 123),
                                        4: (123, 255), 6: (123, 123, 123, 255)}[color_type]
                        elif contents in (tga_gray_alpha, tga_gray_alpha_rle):
                            expected = {4: (123, 96), 6: (123, 123, 123, 96)}[color_type]
                        elif contents == xbm:
                            expected = {0: (0,), 2: (0, 0, 0), 4: (0, 255), 6: (0, 0, 0, 255)}[color_type]
                        elif contents in opaque_rgb_samples:
                            rgb = (255, 134 if contents == bmp565 else 132, 0)
                            expected = {2: rgb, 6: (*rgb, 255)}[color_type]
                        elif contents == tga_555a_rle and color_type == 2:
                            expected = (255, 132, 0)
                            scale = 257 if depth == 16 else 1
                            assert transparent == struct.pack('>HHH', *(value * scale for value in expected))
                        elif contents in (icon_masked, icon_opaque):
                            alpha = 0 if contents == icon_masked else 255
                            expected = {2: (255, 0, 0), 6: (255, 0, 0, alpha)}[color_type]
                            if color_type == 2 and alpha == 0:
                                scale = 257 if depth == 16 else 1
                                assert transparent == struct.pack('>HHH', 255 * scale, 0, 0)
                        else:
                            assert color_type == 6
                            expected = (255, 132, 0, 0) if contents == tga_555a_rle else (255, 0, 0, 96)
                        if depth == 16:
                            expected = tuple(sample for value in expected for sample in (value, value))
                        assert zlib.decompress(b''.join(chunks))[1:] == bytes(expected)
    finally:
        stored.write_bytes(data)
        with sqlite3.connect(database) as con:
            con.execute("UPDATE attachments SET type='application/octet-stream',size=? WHERE id=?", (len(data), identity))
    forms=Forms()
    forms.feed(body_response.decode())
    delete_path='/board/attachment/delete?id=boardtxt&card=txtcard&file='+identity
    delete_fields,=[values for action,values in forms.forms if action==delete_path]
    delete_fields.pop('confirm',None)
    rename_path='/board/attachment/rename?id=boardtxt&card=txtcard&file='+identity
    rename_fields,=[values for action,values in forms.forms if action==rename_path]
    def submit(path,fields):
        return request('POST',path,urlencode(fields).encode(),
                       content_type='application/x-www-form-urlencoded')
    arabic=json.loads((root/'i18n/data/ar.jsn').read_text())
    for path,fields,key in ((delete_path,delete_fields,'attachmentDeletePopup-title'),
                            (rename_path,dict(rename_fields,name='bad/name'),'invalid-file')):
        status,headers,rejected=submit(path,fields)
        assert status==400 and headers['Content-Language']=='ar' and 'Set-Cookie' not in headers
        assert b'dir="rtl"' in rejected and html.escape(arabic[key],quote=False).encode() in rejected
    assert submit(delete_path.replace('card=txtcard','card=txtchild'),dict(delete_fields,confirm='1'))[0]==403
    assert request('GET',download)[2]==data
    assert submit(delete_path,dict(delete_fields,confirm='1'))[0]==303
    assert request('GET',download)[0]==404
    with sqlite3.connect(database) as con:
        assert con.execute('SELECT count(*) FROM attachments WHERE id=?',(identity,)).fetchone()==(0,)
        assert con.execute("SELECT count(*) FROM cards WHERE id='txtcard'").fetchone()==(1,)
    print('PASS: native attachment deletion checks confirmation and card scope without deleting the card')

    bitmap = (b'#define sample_width 9\n#define sample_height 2\n'
              b'static char sample_bits[] = { 0x01, 0x01, 0x00, 0x01 };')
    pam = b'P7\nWIDTH 1\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n' + bytes((255, 0, 0, 128))
    for filename, payload, expected_type, dimensions in (
        ('valid.xbm', bitmap, 'image/x-xbitmap', (9, 2)),
        ('valid-X10.XBM', xbm_x10, 'image/x-xbitmap', (17, 2)),
        ('truncated-x10.xbm', xbm_x10.replace(b', 0x0001', b''), 'application/octet-stream', None),
        ('out-of-range-x10.xbm', xbm_x10.replace(b'0xffff', b'0x10000'), 'application/octet-stream', None),
        ('truncated.xbm', bitmap.replace(b'0x00, 0x01', b'0x00'), 'application/octet-stream', None),
        ('fake.xbm', b'not a bitmap', 'application/octet-stream', None),
        ('valid.PCX', pcx_mono, 'image/vnd.zbrush.pcx', (1, 1)),
        ('truncated.pcx', pcx_mono[:-1], 'application/octet-stream', None),
        ('fake.pcx', b'not a bitmap', 'application/octet-stream', None),
        ('valid.QOI', qoi, 'image/qoi', (1, 1)),
        ('truncated.qoi', qoi[:-1], 'application/octet-stream', None),
        ('fake.qoi', b'not a QOI image', 'application/octet-stream', None),
        ('valid.WBMP', bytes((0, 0, 9, 1, 0x80, 0x80)), 'image/vnd.wap.wbmp', (9, 1)),
        ('truncated.wbmp', bytes((0, 0, 9, 1, 0x80)), 'application/octet-stream', None),
        ('fake.wbmp', b'not a wireless bitmap', 'application/octet-stream', None),
        ('valid.TGA', tga_555, 'image/x-tga', (1, 1)),
        ('truncated.tga', tga_555[:-1], 'application/octet-stream', None),
        ('fake.tga', b'not a Targa image', 'application/octet-stream', None),
        ('truncated-rle.tga', tga_rle[:-1], 'application/octet-stream', None),
        ('bitmap.cur', cursor_bgra, 'image/x-win-bitmap', (1, 1)),
        ('valid.CUR', icon[:2] + b'\x02' + icon[3:], 'image/x-win-bitmap', (1, 1)),
        ('truncated.cur', icon[:2] + b'\x02' + icon[3:-1], 'application/octet-stream', None),
        ('mislabeled.cur', icon, 'application/octet-stream', None),
        ('valid.ICO', icon, 'image/vnd.microsoft.icon', (1, 1)),
        ('truncated.ico', icon[:-1], 'application/octet-stream', None),
        ('fake.ico', b'not an icon', 'application/octet-stream', None),
        ('valid.ff', b'farbfeld' + struct.pack('>II4H', 1, 1, 65535, 0, 0, 32768), 'image/farbfeld', (1, 1)),
        ('truncated.farbfeld', b'farbfeld' + struct.pack('>II', 1, 1), 'application/octet-stream', None),
        ('oversized.ff', b'farbfeld' + struct.pack('>II', 0xffffffff, 1), 'application/octet-stream', None),
        ('valid.PBM', b'P1\n2 1\n0 1\n', 'image/x-portable-bitmap', (2, 1)),
        ('valid.pgm', b'P5\n1 1\n255\n\x80', 'image/x-portable-graymap', (1, 1)),
        ('valid.ppm', b'P6\n1 1\n255\n\xff\x00\x00', 'image/x-portable-pixmap', (1, 1)),
        ('valid.pnm', b'P4\n2 1\n\x80', 'image/x-portable-bitmap', (2, 1)),
        ('truncated.ppm', b'P6\n1 1\n255\n\xff', 'application/octet-stream', None),
        ('oversized.pbm', b'P4\n999999999 2\n\x80', 'application/octet-stream', None),
        ('wrong.pgm', b'P1\n1 1\n0\n', 'application/octet-stream', None),
        ('valid.PAM', pam, 'image/x-portable-arbitrarymap', (1, 1)),
        ('truncated.pam', pam[:-1], 'application/octet-stream', None),
        ('oversized.pam', pam.replace(b'WIDTH 1', b'WIDTH 999999999'), 'application/octet-stream', None),
        ('valid.WEBP', webp, 'image/webp' if webp_preview else 'application/octet-stream',
         (1, 1) if webp_preview else None),
        ('truncated.webp', webp[:26], 'application/octet-stream', None),
        ('fake.webp', b'not a WebP image', 'application/octet-stream', None),
        ('valid.GIF', gif, 'image/gif' if gif_preview else 'application/octet-stream',
         (2, 1) if gif_preview else None),
        ('truncated.gif', gif[:30], 'application/octet-stream', None),
        ('valid.TIF', tiff, 'image/tiff' if tiff_preview else 'application/octet-stream',
         (1, 1) if tiff_preview else None),
        ('truncated.tiff', tiff[:-1], 'application/octet-stream', None),
        ('valid.PNG', icon_png, 'image/png', (1, 1)),
        ('truncated.png', icon_png[:-1], 'application/octet-stream', None),
        ('valid.JPG', jpeg, 'image/jpeg', (8, 4)),
        ('fake.jpeg', b'not a JPEG', 'application/octet-stream', None),
        ('valid.BMP', bmp, 'image/bmp', (1, 1)),
        ('truncated.bmp', bmp[:-1], 'application/octet-stream', None),
        ('truncated-header.bmp', bmp[:14], 'application/octet-stream', None),
    ):
        status, _, page = request('GET', card_path+'&sessionId='+administrator)
        assert status == 200
        forms = Forms()
        forms.feed(page.decode())
        bitmap_fields, = [values for action, values in forms.forms if action == upload_path]
        bitmap_body = b''.join(
            f'--{boundary}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n'.encode()
            for key, value in bitmap_fields.items())
        bitmap_body += (f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{filename}"\r\n'
                        'Content-Type: application/octet-stream\r\n\r\n').encode()
        bitmap_body += payload + f'\r\n--{boundary}--\r\n'.encode()
        status, headers, reply = request('POST', upload_path, bitmap_body,
                                         content_type='multipart/form-data; boundary='+boundary)
        assert status == 303, (filename, status, reply)
        with sqlite3.connect(database) as con:
            bitmap_id, mime = con.execute("SELECT id,type FROM attachments WHERE cardId='txtcard' AND name=?",
                                          (filename,)).fetchone()
            assert mime == expected_type
        bitmap_download = download.replace(identity, bitmap_id)
        assert request('GET', bitmap_download)[2] == payload
        if dimensions is not None:
            status, _, workbook = request('GET', '/api/boards/boardtxt/exportExcel?' +
                                          urlencode(dict(token=administrator, fields='card-details,attachments')))
            assert status == 200
            with zipfile.ZipFile(io.BytesIO(workbook)) as bundle:
                image, = [name for name in bundle.namelist() if name.startswith('xl/media/')]
                assert struct.unpack_from('>II', bundle.read(image), 16) == dimensions
        with sqlite3.connect(database) as con:
            con.execute('DELETE FROM attachments WHERE id=?', (bitmap_id,))
    print('PASS: generic legacy image uploads preserve downloads and embed valid Excel previews')

    minicard='/board?id=boardtxt&expand=txtlist'
    def card_page(session):
        status,_,html=request('GET',minicard+'&sessionId='+session)
        assert status==200
        return html
    with sqlite3.connect(database) as con:
        con.execute("UPDATE boards SET settings_json=? WHERE id='boardtxt'",(json.dumps({'allowsCustomFieldsOnMinicard':True}),))
        con.executemany("INSERT INTO custom_fields(id,name,type,adminOnly,showLabelOnMiniCard,modifiedAt) VALUES(?,?,'text',?,1,'now')",
                        [('native-mini-field','Original field',0),('native-mini-private','Private field',1)])
        con.executemany("INSERT INTO custom_field_boards VALUES(?,'boardtxt')",
                        [('native-mini-field',),('native-mini-private',)])
        con.executemany("INSERT INTO card_custom_field_values(cardId,customFieldId,value) VALUES('txtcard',?,?)",
                        [('native-mini-field','Visible <value>'),('native-mini-private','Hidden value')])
        con.execute("INSERT INTO board_members(boardId,userId,isReadOnly) VALUES('boardtxt',?,1)",(reader,))
        con.execute("INSERT INTO custom_fields(id,name,type,showLabelOnMiniCard,dropdownItemsPresent,modifiedAt) "
                    "VALUES('native-mini-dropdown','Choice','dropdown',1,1,'now'),"
                    "('native-mini-multi','Choices','dropdownMultiSelect',1,1,'now')")
        con.executemany("INSERT INTO custom_field_boards VALUES(?,'boardtxt')",
                        [('native-mini-dropdown',),('native-mini-multi',)])
        con.executemany("INSERT INTO custom_field_dropdown_items(customFieldId,id,name) VALUES(?,?,?)",[
            ('native-mini-dropdown','option-key','Original option'),
            ('native-mini-dropdown','alternate','Alternate option'),
            ('native-mini-multi','one','First option'),('native-mini-multi','two','Second option')])
        con.executemany("INSERT INTO card_custom_field_values(cardId,customFieldId,value) VALUES('txtcard',?,?)",[
            ('native-mini-dropdown','option-key'),('native-mini-multi',json.dumps(['two','one']))])
        con.execute("INSERT INTO custom_fields(id,name,type,showLabelOnMiniCard,modifiedAt) "
                    "VALUES('native-mini-check','Confirmed','checkbox',1,'now')")
        con.execute("INSERT INTO custom_field_boards VALUES('native-mini-check','boardtxt')")
        con.execute("INSERT INTO card_custom_field_values VALUES('txtcard','native-mini-check','false')")
        con.execute("INSERT INTO board_members(boardId,userId,isAdmin) VALUES('boardtxt',?,1)",(author,))
    status,_,french=request('GET',minicard+'&lang=fr&sessionId='+member)
    assert status==200 and b'Confirmed: Non' in french
    visible=card_page(member)
    assert b'Original field: Visible &lt;value&gt;' in visible and b'Private field' not in visible and b'Hidden value' not in visible
    assert b'Private field: Hidden value' in card_page(administrator)
    assert b'Choice: Original option' in visible and b'Choices: Second option, First option' in visible
    dropdown='/api/boards/boardtxt/custom-fields/native-mini-dropdown/dropdown-items/option-key?token='+administrator
    status,_,body=request('PUT',dropdown,dict(name='Updated <option>'))
    assert status==200,(status,body)
    assert b'Choice: Updated &lt;option&gt;' in card_page(member)
    status,_,detail=request('GET',card_path+'&lang=ar&sessionId='+administrator)
    assert status==200 and b'class="card-custom-fields"' in detail
    assert b'Choice: Updated &lt;option&gt;' in detail
    assert b'<option value="option-key" selected>Updated &lt;option&gt;</option>' in detail
    forms=Forms()
    forms.feed(detail.decode())
    path,fields=next((action,values) for action,values in forms.forms
                     if action.startswith('/board/card/dropdown?'))
    status,headers,rejected=request('POST',path,dict(fields,option='missing'))
    assert status==404 and headers['Content-Language']=='ar' and 'Set-Cookie' not in headers
    assert b'dir="rtl"' in rejected and b'lang=ar' in rejected and b'/b/boardtxt/boardtxt/txtcard?' in rejected, rejected  # the card route (wlroutes)
    status,headers,_=request('POST',path,dict(fields,option='alternate'))
    assert status==303 and 'Set-Cookie' not in headers
    assert b'<option value="alternate" selected>Alternate option</option>' in request('GET',headers['Location'])[2]
    assert request('POST',path,dict(fields,option='option-key'))[0]==403
    with sqlite3.connect(database) as con:
        con.execute("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsCustomFields',json('false')) WHERE id='boardtxt'")
    status,_,detail=request('GET',card_path+'&sessionId='+administrator)
    assert status==200 and b'class="card-custom-fields"' not in detail
    endpoint='/api/boards/boardtxt/custom-fields/native-mini-field?token='+administrator
    status,_,body=request('PUT',endpoint,dict(name='Updated <field>'))
    assert status==200,(status,body)
    visible=card_page(member)
    assert b'Updated &lt;field&gt;: Visible &lt;value&gt;' in visible and b'Original field' not in visible
    with sqlite3.connect(database) as con:
        con.execute("DELETE FROM card_custom_field_values WHERE cardId='txtcard'")
        con.execute("DELETE FROM custom_field_boards WHERE boardId='boardtxt'")
        con.execute("DELETE FROM custom_field_dropdown_items WHERE customFieldId IN ('native-mini-dropdown','native-mini-multi')")
        con.execute("DELETE FROM custom_fields WHERE id IN ('native-mini-field','native-mini-private','native-mini-dropdown','native-mini-multi','native-mini-check')")
        con.execute("DELETE FROM board_members WHERE boardId='boardtxt' AND userId=?",(reader,))
        con.execute("DELETE FROM board_members WHERE boardId='boardtxt' AND userId=?",(author,))
        con.execute("UPDATE boards SET settings_json='{}' WHERE id='boardtxt'")
    print('PASS: native minicard shows the renamed field and escapes values while hiding admin-only data')

    for pattern, flags, capture, value, expected in [
        ('^(?<last>a{2}){1200}!$', 'i', 'last', 'a' * 2398 + 'AA!', 'AA'),
        ('^(?:(?<inner>a{600})?){1,10000}!$', '', 'inner', 'a' * 600 + '!', 'a' * 600),
        (r'^始(?<run>\.{2}){600}終$', '', 'run', '始' + '.' * 1200 + '終', '..'),
    ]:
        template = '$' + json.dumps(dict(regex=pattern, flags=flags, replace='Matched [$<' + capture + '>]'))
        with sqlite3.connect(database) as con:
            con.execute("UPDATE boards SET settings_json=? WHERE id='boardtxt'",
                        (json.dumps(dict(allowsCustomFieldsOnMinicard=True)),))
            con.execute("INSERT INTO custom_fields(id,name,type,showOnCard,showLabelOnMiniCard,stringtemplateFormat,modifiedAt) "
                        "VALUES('wide-template','Wide template','stringtemplate',1,1,?,'now')", (template,))
            con.execute("INSERT INTO custom_field_boards VALUES('wide-template','boardtxt')")
            con.execute("INSERT INTO card_custom_field_values VALUES('txtcard','wide-template',?)", (json.dumps([value]),))
        try:
            assert ('Matched [' + expected + ']').encode() in card_page(administrator)
            status, _, detail = request('GET', card_path + '&sessionId=' + administrator)
            assert status == 200 and ('Matched [' + expected + ']').encode() in detail, detail
        finally:
            with sqlite3.connect(database) as con:
                con.execute("DELETE FROM card_custom_field_values WHERE customFieldId='wide-template'")
                con.execute("DELETE FROM custom_field_boards WHERE customFieldId='wide-template'")
                con.execute("DELETE FROM custom_fields WHERE id='wide-template'")
                con.execute("UPDATE boards SET settings_json='{}' WHERE id='boardtxt'")
    print('PASS: native card and minicard HTML render wide String Template captures')

    def content_state():
        with sqlite3.connect(database) as con:
            return [con.execute('SELECT * FROM '+table+' WHERE '+condition+' ORDER BY id').fetchall()
                    for table,condition in [('boards',"id IN ('boardtxt','boardnone')"),
                                            ('swimlanes',"boardId='boardtxt'"),('lists',"boardId='boardtxt'")]]
    before=content_state()
    def check(tag,session='',query=None,header='en',board='boardtxt'):
        row=next(row for row in catalog if row['tag']==tag)
        local=json.loads((root/'i18n/data'/row['file']).read_text())
        words={key:local.get(key) or value for key,value in english.items()}
        fields=dict(id=board,view='all');fields.update(query or {})
        if session:fields['sessionId']=session
        status,headers,body=request('GET','/board?'+urlencode(fields),extra_headers={'Accept-Language':header})
        assert headers['Content-Language']==tag.replace('_','-')
        assert 'Accept-Language' in headers['Vary'] and 'Set-Cookie' not in headers
        assert ('<title>'+html.escape(words['board'],quote=False)+'</title>').encode() in body,(tag,'title')
        if board in ('missing-txt','protected'):
            assert status==404 and html.escape(words['board-not-found'],quote=False).encode() in body
            assert b'Board &lt;user&gt;' not in body
            return
        assert status==200
        page=BoardPage(body)
        assert page.captions('/')==[words['all-boards']],(tag,'all-boards',page.items)
        assert len(page.maps)==1 and page.maps[0]['summary']==words['board']+' / '+words['view'],(tag,page.maps)
        assert page.maps[0]['data-board-map']==board
        # The minimap names its tiles by coordinates (a6649f1, c7d1009) and the
        # joystick beside it moves the view (dca8ab6): no legend, no arrow links.
        if board=='boardtxt':assert b'data-map-columns=' in body and b'name="view_map"' in body,(tag,'map tiles')
        arrows={attrs['name']:attrs['value'] for attrs in page.submits if attrs.get('name','').startswith('move_')}
        assert {'move_up','move_down','move_left','move_right'}<=set(arrows),(tag,arrows)
        assert all(attrs.get('dir')=='ltr' for attrs in page.submits if attrs.get('name','').startswith('move_'))

        all_captions=[text for name,attrs,text in page.items if name=='a' and 'data-list-toggle' not in attrs and parse_qs(urlsplit(attrs['href']).query).get('view')==['all']]
        assert all_captions==[words['view-all']],(tag,'view-all',all_captions)
        assert html.escape(words['no-items-message'],quote=False).encode() in body,(tag,'empty')
        assert b'Board <user>' not in body and b'List <user>' not in body
        actions={attrs['name']:attrs['value'] for attrs in page.submits if attrs.get('name','').startswith('action_')}
        if session==administrator:
            expected={'action_edit':words['edit'],'action_delete':words['r-delete-selected'],
                      'action_clear':words['r-unselect-all'],'action_export':words['r-export-selected'],
                      'action_clone':words['copySelectionPopup-title']}
            assert actions==expected,(tag,actions,expected)
            summary=words['multi-selection']+': '+words['swimlanes']+' 0; '+words['lists']+' 0; '+words['cards']+' 0'
            assert html.escape(summary,quote=False).encode() in body,(tag,'selection summary')
        else:assert not actions,(tag,'anonymous actions')

    try:
        for row in catalog:
            check(row['tag'],query={'lang':row['tag']})
            check(row['tag'],administrator,{'lang':row['tag']})
        for tag in ('en','fi','ar','he'):
            check(tag,query={'lang':tag},board='boardnone')
            check(tag,query={'lang':tag},board='missing-txt')
            check(tag,query={'lang':tag},board='protected')
            status,headers,body=request('GET','/boardtxt?'+urlencode({'lang':tag}))
            local=json.loads((root/'i18n/data'/(tag+'.jsn')).read_text())
            assert status==200 and headers['Content-Language']==tag
            assert html.escape(local['board-not-found'],quote=False).encode() in body
            assert b'Card &lt;test&gt;' not in body

        # Empty lanes still occupy one navigable map position and allow vertical
        # escape: the joystick posts the move to the viewport (viewport_only).
        def moved(board,x,y,tag,**fields):
            query=urlencode(dict(id=board,x=x,y=y,lang=tag,rows=1))
            status,_,body=request('POST','/board?'+query,dict(viewport_only='1',lang=tag,**fields))
            assert status==200,(status,body[:300])
            found=re.search(rb'<span>X (\d+) Y (\d+)</span>',body)
            return (int(found.group(1)),int(found.group(2))),body
        for tag in ('fi','ar'):
            status,_,body=request('GET','/board?'+urlencode(dict(id='boardtxt',x=999,y=3,lang=tag)))
            # X clamps to the widest lane of the board (2 lists), even on an empty lane.
            assert status==200 and b'X 2 Y 3' in body,(tag,'empty position',re.findall(rb'<span>X.{0,30}',body))
            assert moved('boardtxt',999,3,tag,move_down='v')[0][1]==3,(tag,'no lane below the last')
            assert moved('boardtxt',999,3,tag,move_up='^')[0]==(2,2)
            # The empty lane is a map tile of its own, and selecting it lands on it.
            position,body=moved('boardtxt',1,1,tag,view_map='1:3')
            assert position==(1,3) and b'value="1:3"' in body
            status,_,body=request('GET','/board?'+urlencode(dict(id='boardnone',x=999,y=999,lang=tag)))
            assert status==200 and b'X 1 Y 1' in body
            assert moved('boardnone',999,999,tag,move_down='v')[0]==(1,1)
        # A middle empty lane must expose both vertical neighbors as well.
        with sqlite3.connect(database) as con:con.execute("UPDATE swimlanes SET sort=0.5 WHERE id='txtempty'")
        for tag in ('fi','ar'):
            status,_,body=request('GET','/board?'+urlencode(dict(id='boardtxt',x=999,y=2,lang=tag)))
            assert status==200 and b'X 2 Y 2' in body
            for field,target in [('move_up',1),('move_down',3)]:
                assert moved('boardtxt',999,2,tag,**{field:'^'})[0][1]==target,(tag,field)
        with sqlite3.connect(database) as con:con.execute("UPDATE swimlanes SET sort=2 WHERE id='txtempty'")
        check('fi',header='fi')
        with sqlite3.connect(database) as con:con.execute("UPDATE users SET profile_json=? WHERE username='administrator'",(json.dumps({'language':'ar'}),))
        check('ar',administrator,header='fi')
        check('fi',administrator,{'lang':'fi'},'he')
        check('fi','invalid',header='fi')
        if os.environ.get('WELITE_UI')=='1':
            subprocess.run([os.environ.get('NODE','node'),str(root/'tests/boardtxt.js'),base,administrator],check=True)
        status,_,body=request('GET','/board?id=boardtxt&x=1&y=1&lang=en')
        assert status==200 and b'Hidden until expanded' not in body
        status,_,body=request('GET','/board?id=boardtxt&x=1&y=1&lang=en&expand=txtlist')
        assert status==200 and b'Hidden until expanded' in body
        assert b'Overtime (hours): 2.5' in body
        with sqlite3.connect(database) as con:
            con.execute("""UPDATE boards SET settings_json='{"allowsSpentTimeOnMinicard":false}' WHERE id='boardtxt'""")
        status,_,body=request('GET','/board?id=boardtxt&x=1&y=1&lang=en&expand=txtlist')
        assert status==200 and b'Overtime (hours): 2.5' not in body
        with sqlite3.connect(database) as con:
            con.execute("UPDATE boards SET settings_json='{}' WHERE id='boardtxt'")

        if os.environ.get('WELITE_DILLO_TOOLS'):
            from dillo import run as check_dillo
            check_dillo(base)
        check('en',header='en')
        assert content_state()==before,'Viewport/map navigation changed board content'
    finally:
        with sqlite3.connect(database) as con:
            con.execute("DELETE FROM page_widgets WHERE pageId='boardtxt'")
            con.execute("DELETE FROM pages WHERE id='boardtxt'")
            con.execute("DELETE FROM cards WHERE boardId='boardtxt'")
            con.execute("DELETE FROM lists WHERE boardId='boardtxt'")
            con.execute("DELETE FROM swimlanes WHERE boardId='boardtxt'")
            con.execute("DELETE FROM boards WHERE id IN ('boardtxt','boardnone')")
            con.execute("UPDATE users SET profile_json=? WHERE username='administrator'",(profile,))
    print('PASS: all installed native board link/title/empty captions, translated no-lane/not-found states, profile/query/header selection and escaped user titles')
