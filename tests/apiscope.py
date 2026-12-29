"""Called by admin.py against its isolated running server."""
import json
import re
from pathlib import Path
import sqlite3
from layout import Forms

def run(request, db, token):
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO boards(id,title,slug,createdAt) VALUES('otherboard','Other','other','now')")
        con.execute("INSERT INTO swimlanes(id,boardId,title,sort,createdAt) VALUES('foreignlane','otherboard','Foreign lane',0,'now')")
        con.execute("INSERT INTO lists(id,boardId,swimlaneId,title,createdAt) VALUES('foreignlist','otherboard','foreignlane','Foreign list','now')")
        con.execute("INSERT INTO cards(id,boardId,listId,swimlaneId,userId,createdAt,modifiedAt,dateLastActivity) VALUES('foreigncard','otherboard','foreignlist','foreignlane','u','now','now','now')")
        for cid, card, board in [('check','card','protected'), ('foreigncheck','foreigncard','otherboard')]:
            con.execute("INSERT INTO checklists(id,cardId,boardId,sort,createdAt,modifiedAt) VALUES(?,?,?,0,'now','now')", (cid,card,board))
        con.execute("INSERT INTO checklist_items(id,checklistId,cardId,boardId,title,sort,modifiedAt) VALUES('foreignitem','foreigncheck','foreigncard','otherboard','Secret item',0,'now')")
        con.execute("INSERT INTO card_comments(id,boardId,cardId,userId,text,createdAt,modifiedAt) VALUES('foreigncomment','otherboard','foreigncard','u','Secret comment','now','now')")
        con.execute("INSERT INTO custom_fields(id,name,type,modifiedAt) VALUES('foreignfield','Secret field','text','now')")
        con.execute("INSERT INTO custom_field_boards(customFieldId,boardId) VALUES('foreignfield','otherboard')")
    cases = [
        ('GET','/lists/foreignlist/cards'),
        ('POST','/lists/foreignlist/cards'),
        ('DELETE','/lists/foreignlist'),
        ('GET','/lists/todo/cards/foreigncard'),
        ('PUT','/lists/todo/cards/foreigncard'),
        ('DELETE','/lists/todo/cards/foreigncard'),
        ('POST','/lists/todo/cards/foreigncard/archive'),
        ('POST','/lists/todo/cards/foreigncard/members/u'),
        ('DELETE','/lists/todo/cards/foreigncard/members/u'),
        ('POST','/lists/todo/cards/foreigncard/assignees/u'),
        ('DELETE','/lists/todo/cards/foreigncard/assignees/u'),
        ('GET','/lists/foreignlist/cards_count'),
        ('GET','/swimlanes/foreignlane/cards'),
        ('DELETE','/swimlanes/foreignlane'),
        ('POST','/swimlanes/foreignlane/move'),
        ('POST','/lists/foreignlist/move'),
        ('GET','/cards/foreigncard/dependencies'),
        ('GET','/cards/foreigncard/history'),
        ('POST','/cards/foreigncard/dependencies'),
        ('PUT','/cards/foreigncard/dependencies/card'),
        ('DELETE','/cards/foreigncard/dependencies/card'),
        ('GET','/cards/foreigncard/checklists'),
        ('POST','/cards/foreigncard/checklists'),
        ('GET','/cards/card/checklists/foreigncheck'),
        ('DELETE','/cards/card/checklists/foreigncheck'),
        ('POST','/cards/card/checklists/foreigncheck/items'),
        ('GET','/cards/card/checklists/check/items/foreignitem'),
        ('PUT','/cards/card/checklists/check/items/foreignitem'),
        ('DELETE','/cards/card/checklists/check/items/foreignitem'),
        ('GET','/cards/foreigncard/comments'),
        ('POST','/cards/foreigncard/comments'),
        ('GET','/cards/card/comments/foreigncomment'),
        ('DELETE','/cards/card/comments/foreigncomment'),
        ('GET','/custom-fields/foreignfield'),
        ('POST','/lists/todo/cards/card/customFields/foreignfield'),
    ]
    # Guard every resource-chain route in source too, so another handler cannot omit it.
    source = (Path(__file__).resolve().parents[1]/'src/wlapi.pas').read_text().split('implementation', 1)[1]
    handlers = re.split(r'(?=^(?:procedure|function) )', source, flags=re.M)
    checked = 0
    for handler in handlers:
        name = re.search(r'^procedure (Api\w+)', handler, re.M)
        if name is None:
            continue
        if name.group(1) in {'ApiBoardCopy', 'ApiUserBoards'}:
            continue  # Copy only reads its source board; UserBoards uses a user route.
        if name.group(1) == 'ApiDependencies':
            assert 'SourceScope:=CardScope(Source)' in handler and 'Guard:=EditableCard(Source,SourceScope)' in handler
            assert 'EditableCard(Target,TargetScope)' in handler
            assert 'Result:=CanEdit(Card)' in handler and 'ParentListCondition(T.Db,UserId,' in handler
            assert 'AfterWrite:=Guard+' in handler
            assert "SELECT CASE WHEN '+Guard+" in handler
            checked += 1
            continue  # Dependencies allow narrower write roles and guard their card scope directly.
        if name.group(1) == 'ApiCardFieldHistory':
            assert "CardFieldHistory(T.Db, UserId, aRequest.RouteParams['boardId'], aRequest.RouteParams['cardId']" in handler
            checked += 1
            continue  # The read helper checks board/card scope before reading history.
        if name.group(1) in {'ApiSwimlaneMove', 'ApiListMove'}:
            for board in ('Source', 'Board'):
                assert f'if not ApiAuthBoard(T,aResponse,UserId,{board},True)' in handler, name.group(1)
            if name.group(1) == 'ApiSwimlaneMove':
                assert "' AND boardId='+QuotedStr(Source)" in handler
            else:
                assert 'MoveRESTList(T.Db,UserId,Source,Board,ListId,' in handler
            checked += 1
            continue
        if name.group(1) == 'ApiBulkCards':
            assert 'if not ApiAuthBoard(' in handler and "FROM lists WHERE '+Guard" in handler
            continue  # The static bulk route has no card ID and checks the list directly.
        if any("RouteParams['"+key+"']" in handler for key in ['cardId','listId','swimlaneId','customField','checklistId','commentId','item']):
            guard = 'BoardDownloadAccess' if name.group(1) == 'ApiBoardDocument' else 'ApiBoardGuard'
            if name.group(1) in {'ApiCardComments','ApiCardComment'}:
                guard = 'ApiCommentReadGuard'
                assert 'CanCommentOnCard(' in handler and 'ApiChildrenBelong(' in handler
            assert f'if not {guard}(' in handler, name.group(1)
            checked += 1
    assert checked >= 20, checked
    with sqlite3.connect(db) as con:
        before = '\n'.join(con.iterdump())
    for method, suffix in cases:
        data = {'title':'attack','text':'attack','value':'attack'} if method in ['POST','PUT'] else None
        if suffix.endswith('/move'):
            data = b'{}'

        status, _, body = request(method, '/api/boards/protected'+suffix+'?token='+token, data)
        assert status == 404, (method, suffix, status, body)
    assert request('POST', '/api/boards/protected/lists/todo/cards?token='+token, {'title':'attack','swimlaneId':'foreignlane'})[0] == 400
    assert request('POST','/api/boards/protected/lists/foreignlist/cards/bulk?token='+token,
                   {'cards':[{'title':'Cross-board bulk card'}]})[0]==400
    status, _, body = request('POST', '/api/attachment/upload?token='+token, json.dumps(dict(boardId='protected', swimlaneId='foreignlane', listId='foreignlist', cardId='foreigncard', fileData='eA==')).encode())
    assert status == 400, (status,body)
    with sqlite3.connect(db) as con:
        assert '\n'.join(con.iterdump()) == before, 'Rejected requests changed the database'
    with sqlite3.connect(db) as con:
        current_list = con.execute("SELECT listId FROM cards WHERE id='card'").fetchone()[0]
    assert request('GET', '/api/boards/protected/lists/'+current_list+'/cards/card?token='+token)[0] == 200
    print(f'PASS: {len(cases)} API cross-board/parent attempts rejected without database changes; valid card still readable')
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO checklist_items(id,checklistId,cardId,boardId,title,sort,modifiedAt) VALUES('deleteitem','check','card','protected','Item',0,'now')")
        con.execute("CREATE TRIGGER reject_check_delete AFTER DELETE ON checklists BEGIN SELECT RAISE(FAIL,'test'); END")
    # A change in the parent state during a batch must roll back both writes.
    labels_url='/api/boards/protected/cards/labels?token='+token
    label_change=json.dumps(dict(cardIds=['card'],addLabelIds=['guard-test'])).encode()
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO board_labels(boardId,id,color) VALUES('protected','guard-test','green')")
        con.execute("CREATE TRIGGER invalidate_parent AFTER INSERT ON card_labels WHEN NEW.labelId='guard-test' "
                    "BEGIN UPDATE lists SET deletedAt='changed' WHERE id=(SELECT listId FROM cards WHERE id=NEW.cardId); END")
    try:
        assert request('POST',labels_url,label_change)[0]==500
        with sqlite3.connect(db) as con:
            assert not con.execute("SELECT 1 FROM card_labels WHERE labelId='guard-test'").fetchall()
            assert con.execute("SELECT deletedAt FROM lists WHERE id=?",(current_list,)).fetchone()==(None,)
    finally:
        with sqlite3.connect(db) as con:
            con.execute('DROP TRIGGER invalidate_parent')
    assert request('POST',labels_url,label_change)[0]==200
    with sqlite3.connect(db) as con:
        con.execute("DELETE FROM card_labels WHERE labelId='guard-test'")
        con.execute("DELETE FROM board_labels WHERE id='guard-test'")
    print('PASS: bulk labels roll back a concurrent parent change and retry cleanly')

    path = '/api/boards/protected/cards/card/checklists/check?token='+token
    def read():
        status, _, body = request('GET',path)
        assert status == 200, (status,body)
        return json.loads(body)
    def update(data):
        return request('PUT',path,json.dumps(data).encode())[0]
    assert read()['dueAt'] is None
    for change in [{}, {'title':' '}, {'title':'Rejected','dueAt':'2026-02-30T00:00:00Z'},
                   {'dueAt':42}, {'dueAt':'2026-11-18T09:30:00'}]:
        assert update(change) == 400, change
    assert read()['title'] == 'Checklist' and read()['dueAt'] is None
    assert update({'title':'Renamed','dueAt':'2026-11-18T09:30:00+02:00'}) == 200
    assert (read()['title'],read()['dueAt']) == ('Renamed','2026-11-18T07:30:00.000Z')
    assert request('PUT',path,{'title':'Kept deadline'})[0] == 200
    assert read()['dueAt'] == '2026-11-18T07:30:00.000Z'
    assert update({'dueAt':None}) == 200
    assert (read()['title'],read()['dueAt']) == ('Kept deadline',None)
    print('PASS: checklist PUT validates deadline and title atomically and preserves omitted properties')
    assert request('DELETE',path)[0] == 500
    with sqlite3.connect(db) as con:
        assert con.execute("SELECT id FROM checklist_items WHERE id='deleteitem'").fetchone() == ('deleteitem',)
        con.execute('DROP TRIGGER reject_check_delete')
    status, _, body = request('DELETE',path)
    assert status == 200 and json.loads(body) == dict(_id='check'), (status,body)
    status, _, body = request('DELETE',path)
    assert status == 404 and json.loads(body) == dict(error='Checklist not found or does not belong to the specified card'), (status,body)
    with sqlite3.connect(db) as con:
        assert con.execute("SELECT id FROM checklist_items WHERE id IN ('deleteitem','foreignitem')").fetchall() == [('foreignitem',)]
    print('PASS: checklist DELETE cascades to its items and rolls back on failure')

    base = '/api/boards/protected/cards/card/checklists'
    def create(data):
        return request('POST',base+'?token='+token,json.dumps(data).encode())

    with sqlite3.connect(db) as con:
        before = '\n'.join(con.iterdump())
    for payload in [{'items':['first',20]}, {'dueAt':'tomorrow'}, {'title':None}]:
        assert create(payload)[0] == 400, payload
    with sqlite3.connect(db) as con:
        assert '\n'.join(con.iterdump()) == before
        con.execute("CREATE TRIGGER reject_initial_item AFTER INSERT ON checklist_items WHEN NEW.title='second' BEGIN SELECT RAISE(FAIL,'test'); END")
    payload = dict(title='Initial items',dueAt='2026-11-18T09:30:00.123+02:00',items=['first','second'])
    assert create(payload)[0] == 500
    with sqlite3.connect(db) as con:
        con.execute('DROP TRIGGER reject_initial_item')
        assert '\n'.join(con.iterdump()) == before
    status, _, body = create(payload)
    assert status == 200, (status,body)
    status, _, body = request('GET',base+'/'+json.loads(body)['_id']+'?token='+token)
    assert status == 200, (status,body)
    checklist = json.loads(body)
    assert checklist['dueAt'] == '2026-11-18T07:30:00.123Z', checklist
    assert [item['title'] for item in checklist['items']] == ['first','second'], checklist
    status, _, body = request('GET',base+'?token='+token)
    assert status == 200 and checklist in json.loads(body), (status,body)
    status, _, body = request('GET','/api/boards/protected/lists/'+current_list+'/cards/card?token='+token)
    assert status == 200 and checklist in json.loads(body)['checklists'], (status,body)
    print('PASS: checklist creation stores its deadline and ordered initial items or rolls back everything')

    items_path = base+'/'+checklist['_id']+'/items'
    def item_request(method,path,data=None):
        return request(method,path+'?token='+token,json.dumps(data).encode() if data is not None else None)
    status, _, body = item_request('POST',items_path,dict(title='Deadline item',dueAt='2026-11-18T09:30:00+02:00'))
    assert status == 200, (status,body)
    item_id = json.loads(body)['_id']
    item_path = items_path+'/'+item_id
    def read_item():
        status, _, body = item_request('GET',item_path)
        assert status == 200, (status,body)
        return json.loads(body)
    before_item = read_item()
    assert before_item['dueAt'] == '2026-11-18T07:30:00.000Z'
    assert item_request('PUT',item_path,dict(title='Rejected',dueAt='tomorrow'))[0] == 400
    assert read_item() == before_item
    status, _, body = item_request('PUT',item_path,dict(isFinished=True))
    assert status == 200 and json.loads(body) == dict(_id=item_id), (status,body)
    assert read_item() == dict(before_item,isFinished=True)
    assert item_request('PUT',item_path,dict(dueAt=None))[0] == 200
    assert read_item() == dict(before_item,isFinished=True,dueAt=None)
    print('PASS: checklist item API stores, preserves and clears deadlines with atomic validation')

    scoped_card = '/api/boards/protected/lists/'+current_list+'/cards/'
    status, _, body = request('GET',scoped_card+'missing?token='+token)
    assert status == 404 and json.loads(body) == dict(error='Card not found'), (status,body)
    with sqlite3.connect(db) as con:
        other_list, = con.execute("SELECT id FROM lists WHERE boardId='protected' AND id<>? LIMIT 1",(current_list,)).fetchone()
    status, _, body = request('GET','/api/boards/protected/lists/'+other_list+'/cards/card?token='+token)
    assert status == 404 and json.loads(body) == dict(error='Card not found'), (status,body)
    with sqlite3.connect(db) as con:
        con.execute("UPDATE cards SET archived=1 WHERE id='card'")
    try:
        status, _, body = request('GET',scoped_card+'card?token='+token)
        assert status == 404 and json.loads(body) == dict(error='Card not found'), (status,body)
        status, _, body = request('GET','/api/cards/card?token='+token)
        assert status == 200 and checklist['_id'] in {entry['_id'] for entry in json.loads(body)['checklists']}, (status,body)
        status, _, body = request('GET','/api/cards/missing?token='+token)
        assert status == 404 and json.loads(body) == dict(error='Card not found'), (status,body)
        assert request('GET','/api/cards/card')[0] == 401
    finally:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE cards SET archived=0 WHERE id='card'")
    card_path=scoped_card+'card'
    for action, archived in [('archive',True),('unarchive',False)]:
        status, _, body = request('POST',card_path+'/'+action+'?token='+token)
        assert status == 200 and json.loads(body)['archived'] is archived, (status,body)
        with sqlite3.connect(db) as con:
            state = con.execute("SELECT archived,archivedAt,modifiedAt FROM cards WHERE id='card'").fetchone()
        assert state[0] == int(archived) and bool(state[1]) is archived, state
        status, _, body = request('POST',card_path+'/'+action+'?token='+token)
        assert status == 404 and json.loads(body) == dict(error='Card not found'), (status,body)
        with sqlite3.connect(db) as con:
            assert con.execute("SELECT archived,archivedAt,modifiedAt FROM cards WHERE id='card'").fetchone() == state
    print('PASS: archive and unarchive change state once and reject repeated requests without writes')
    print('PASS: global card GET includes archived cards and checklists and requires authentication')

    def current_revision(path):
        status, headers, body = request('GET', path)
        assert status == 200 and headers.get('ETag'), (path, status, body)
        return {'If-Match': headers['ETag']}

    wrong_list_path='/api/boards/protected/lists/'+other_list+'/cards/card?token='+token
    for archived in [True,False]:
        status, _, body = request('PUT',wrong_list_path,json.dumps(dict(archive=archived)).encode(),
                                  extra_headers=current_revision('/api/cards/card?token='+token))
        assert status == 200, (status,body)
        with sqlite3.connect(db) as con:
            assert con.execute("SELECT archived FROM cards WHERE id='card'").fetchone() == (int(archived),)
            before = '\n'.join(con.iterdump())
        assert request('PUT',wrong_list_path,json.dumps(dict(archive=archived)).encode(),
                                  extra_headers=current_revision('/api/cards/card?token='+token))[0] == 200
        with sqlite3.connect(db) as con:
            assert '\n'.join(con.iterdump()) == before
    assert request('PUT',wrong_list_path,json.dumps(dict(archive=True,title='Rejected')).encode())[0] == 404
    print('PASS: archive-only PUT works without the current list and preserves state on repeated requests')

    list_path='/api/boards/protected/lists/'+current_list
    for list_type in ['list','template-list']:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE lists SET type=? WHERE id=?",(list_type,current_list))
        for action, archived in [('archive',True),('unarchive',False)]:
            url=list_path+'/'+action+'?token='+token
            status, _, body = request('POST',url)
            assert status == 200 and json.loads(body) == dict(_id=current_list,archived=archived), (status,body)
            with sqlite3.connect(db) as con:
                assert con.execute('SELECT archived FROM lists WHERE id=?',(current_list,)).fetchone() == (int(archived),)
                assert con.execute("SELECT archived FROM cards WHERE id='card'").fetchone() == (int(archived and list_type=='template-list'),)
                before='\n'.join(con.iterdump())
            status, _, body = request('POST',url)
            assert status == 404 and json.loads(body) == dict(error='List not found'), (status,body)
            with sqlite3.connect(db) as con:
                assert '\n'.join(con.iterdump()) == before
    with sqlite3.connect(db) as con:
        con.execute("UPDATE lists SET type='list' WHERE id=?",(current_list,))
    print('PASS: list archive and restore reject repeated writes and cascade for template lists')

    def edit_list(data):
        url = list_path+'?token='+token
        return request('PUT', url, json.dumps(data).encode(), extra_headers=current_revision(url))
    with sqlite3.connect(db) as con:
        before=con.execute('SELECT title,color,starred FROM lists WHERE id=?',(current_list,)).fetchone()
    assert edit_list(dict(title='Rejected',color='#abc'))[0] == 400
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT title,color,starred FROM lists WHERE id=?',(current_list,)).fetchone() == before
    status, _, body=edit_list(dict(title='Renamed list',color='#Aa01fF',starred=True))
    assert status == 200 and json.loads(body) == dict(_id=current_list), (status,body)
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT title,color,starred FROM lists WHERE id=?',(current_list,)).fetchone() == ('Renamed list','#Aa01fF',1)
        admin_id,=con.execute("SELECT id FROM users WHERE username='administrator'").fetchone()
        con.execute("INSERT OR IGNORE INTO board_members(boardId,userId,isAdmin) VALUES('protected',?,0)",(admin_id,))
        con.execute("UPDATE board_members SET isAdmin=0 WHERE boardId='protected' AND userId=?",(admin_id,))
    wip=dict(value=3,enabled=True,soft=False)
    assert edit_list(dict(title='Rejected',wipLimit=wip))[0] == 403
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT title FROM lists WHERE id=?',(current_list,)).fetchone() == ('Renamed list',)
        con.execute("UPDATE board_members SET isAdmin=1 WHERE boardId='protected' AND userId=?",(admin_id,))
    status, _, body=edit_list(dict(wipLimit=wip))
    assert status == 200, (status,body)
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT wip_value,wip_enabled,wip_soft FROM lists WHERE id=?',(current_list,)).fetchone() == (3,1,0)
    print('PASS: list PUT validates color atomically and restricts WIP edits to board administrators')

    def read_list(path=list_path):
        return request('GET',path+'?token='+token)
    status, _, body=read_list()
    assert status == 200, (status,body)
    result=json.loads(body)
    assert result['title']=='Renamed list' and result['color']=='#Aa01fF' and result['starred'] is True
    assert result['wipLimit']==wip and result['boardId']=='protected', result
    assert request('POST',list_path+'/archive?token='+token)[0]==200
    try:
        for absent in [list_path,'/api/boards/protected/lists/foreignlist','/api/boards/protected/lists/missing']:
            status, _, body=read_list(absent)
            assert status==404 and json.loads(body)==dict(error='List not found'), (status,body)
    finally:
        assert request('POST',list_path+'/unarchive?token='+token)[0]==200
    print('PASS: list GET returns edit metadata and rejects archived, missing and foreign lists')

    with sqlite3.connect(db) as con:
        card_dates=con.execute("SELECT modifiedAt,dateLastActivity,archived FROM cards WHERE id='card'").fetchone()
        con.execute("UPDATE cards SET modifiedAt='2026-01-01T00:00:00Z',dateLastActivity='2026-01-02T09:30:00+02:00',archived=1 WHERE id='card'")
    try:
        status, _, body=request('GET','/api/boards/protected/lists?token='+token)
        assert status==200, (status,body)
        by_id={entry['_id']:entry for entry in json.loads(body)}
        assert by_id[current_list]['cardsModifiedAt']=='2026-01-02T07:30:00.000Z', by_id[current_list]
        assert by_id[current_list]['modifiedAt'] is not None
        assert by_id[other_list]['cardsModifiedAt'] is None, by_id[other_list]
        assert 'foreignlist' not in by_id
    finally:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE cards SET modifiedAt=?,dateLastActivity=?,archived=? WHERE id='card'",card_dates)
    print('PASS: list collection reports list and card change dates, including archived cards')

    lists_path='/api/boards/protected/lists?token='+token
    def create_list(**data):
        return request('POST',lists_path,json.dumps(data).encode())
    with sqlite3.connect(db) as con:
        count,=con.execute("SELECT count(*) FROM lists WHERE boardId='protected' AND archived=0").fetchone()
        first_lane,=con.execute("SELECT id FROM swimlanes WHERE boardId='protected' ORDER BY archived,sort,id LIMIT 1").fetchone()
        con.execute("INSERT INTO swimlanes(id,boardId,title,sort,createdAt) VALUES('api-lane','protected','API lane',99,'now')")
        before='\n'.join(con.iterdump())
    assert create_list(title='Foreign swimlane',swimlaneId='foreignlane')[0]==400
    assert create_list(title=' ')[0]==400
    with sqlite3.connect(db) as con:
        assert '\n'.join(con.iterdump())==before
    created_lists=[]
    for index,(data,lane) in enumerate([(dict(title='Explicit lane',swimlaneId='api-lane'),'api-lane'),
                                       (dict(title='Default lane'),first_lane)]):
        status, _, body=create_list(**data)
        assert status==200, (status,body)
        identity=json.loads(body)['_id']
        created_lists.append(identity)
        with sqlite3.connect(db) as con:
            assert con.execute('SELECT swimlaneId,sort FROM lists WHERE id=?',(identity,)).fetchone()==(lane,count+index)
    print('PASS: list POST honors explicit and default swimlanes and appends in board order')

    delete_path='/api/boards/protected/lists/'+identity+'?token='+token
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO cards(id,boardId,listId,swimlaneId,title,userId,createdAt,modifiedAt,dateLastActivity) "
                    "SELECT 'soft-delete-card',boardId,?,swimlaneId,'Soft deletion fixture',userId,createdAt,modifiedAt,dateLastActivity "
                    "FROM cards WHERE id='card'",(identity,))
        con.execute("CREATE TRIGGER fail_soft_delete AFTER UPDATE OF deletedAt ON lists BEGIN SELECT RAISE(FAIL,'test'); END")
        before='\n'.join(con.iterdump())
    assert request('DELETE',delete_path)[0]==500
    with sqlite3.connect(db) as con:
        assert '\n'.join(con.iterdump())==before
        con.execute('DROP TRIGGER fail_soft_delete')
    status, _, body=request('DELETE',delete_path)
    assert status==200 and json.loads(body)==dict(_id=identity),(status,body)
    with sqlite3.connect(db) as con:
        markers=con.execute('SELECT deletedAt,deletedBy,deleteBatchId FROM lists WHERE id=?',(identity,)).fetchone()
        assert all(markers)
        assert con.execute("SELECT deletedAt,deletedBy,deleteBatchId FROM cards WHERE id='soft-delete-card'").fetchone()==markers
    assert request('DELETE',delete_path)[0]==404
    assert request('GET',delete_path)[0]==404
    assert request('GET','/api/cards/soft-delete-card?token='+token)[0]==404
    status, _, body=request('DELETE','/api/boards/protected/cards/bulk?token='+token,
                             json.dumps(dict(cardIds=['soft-delete-card','foreigncard'])).encode(),
                             content_type='application/json')
    assert status==200 and json.loads(body)==dict(deleted=[],notFound=['soft-delete-card','foreigncard']),(status,body)
    with sqlite3.connect(db) as con:
        assert con.execute("SELECT deleteBatchId FROM cards WHERE id='soft-delete-card'").fetchone()==(markers[2],)
        assert not con.execute("SELECT 1 FROM activities WHERE activityType='deleteCard' AND cardId='soft-delete-card'").fetchone()
    status, _, body=request('GET',lists_path)
    assert status==200 and identity not in {row['_id'] for row in json.loads(body)},(status,body)
    status, _, body=request('GET','/board?id=protected&view=all&sessionId='+token)
    assert status==200 and b'Soft deletion fixture' not in body and ('data-list="'+identity+'"').encode() not in body,(status,body)
    print('PASS: list DELETE marks list and cards together and hides retained rows from REST and board HTML')

    forms=Forms()
    forms.feed(body.decode())
    restore, = [fields for action,fields in forms.forms if action=='/board/restore-list' and fields.get('listId')==identity]
    assert request('POST','/board/restore-list',dict(restore,listId='foreignlist'))[0]==403
    assert request('POST','/board/restore-list',dict(restore,deleteBatchId='wrong'))[0]==403
    with sqlite3.connect(db) as con:
        con.execute("UPDATE lists SET deleteBatchId='later-delete' WHERE id=?",(identity,))
    assert request('POST','/board/restore-list',restore)[0]==409
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT deleteBatchId FROM lists WHERE id=?',(identity,)).fetchone()==('later-delete',)
        assert con.execute("SELECT deleteBatchId FROM cards WHERE id='soft-delete-card'").fetchone()==(markers[2],)
        con.execute("UPDATE lists SET deleteBatchId=? WHERE id=?",(markers[2],identity))
    status, _, body=request('GET','/board?id=protected&view=all&sessionId='+token)
    assert status==200, (status,body)
    forms=Forms()
    forms.feed(body.decode())
    restore, = [fields for action,fields in forms.forms if action=='/board/restore-list' and fields.get('listId')==identity]
    assert request('POST','/board/restore-list',restore)[0]==302
    assert request('POST','/board/restore-list',restore)[0]==403
    assert request('GET',delete_path)[0]==200
    assert request('GET','/api/cards/soft-delete-card?token='+token)[0]==200
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT deletedAt,deletedBy,deleteBatchId FROM lists WHERE id=?',(identity,)).fetchone()==(None,None,None)
        assert con.execute("SELECT deletedAt,deletedBy,deleteBatchId FROM cards WHERE id='soft-delete-card'").fetchone()==(None,None,None)
    print('PASS: HTML list restore clears matching batch markers without JavaScript or cookies')

    with sqlite3.connect(db) as con:
        records=[json.loads(row[0]) for row in con.execute(
            "SELECT _ferretdb_sjson FROM _wl_position_history "
            "WHERE json_extract(_ferretdb_sjson,'$.entityId')=? ORDER BY rowid",(identity,))]
    delete_record, restore_record = records
    assert [entry['actionType'] for entry in records] == ['delete','restore'], records
    assert all(entry['boardId']=='protected' and entry['userId']==markers[1] and
               entry['batchId']==markers[2] for entry in records), records
    assert restore_record['previousState']==delete_record['newState'], records
    assert restore_record['newState']==dict(deletedAt=None), records
    assert delete_record['$s']['p']['createdAt']['t']=='date', delete_record
    assert delete_record['$s']['p']['newState']['$s']['p']['deletedAt']['t']=='date', delete_record
    print('PASS: native list lifecycle history records typed delete and restore state for one batch')

    with sqlite3.connect(db) as con:
        lifecycle=[json.loads(row[0]) for row in con.execute(
            "SELECT document FROM _wl_change_history WHERE json_extract(document,'$.listId')=? ORDER BY rowid",(identity,))]
    deleted, restored = lifecycle
    assert [event['changeType'] for event in lifecycle]==['removed','added'], lifecycle
    assert restored['previousHash']==deleted['integrityHash'], lifecycle
    assert all(event['batchId']==markers[2] for event in lifecycle), lifecycle
    assert deleted['newContent']==restored['previousContent'], lifecycle
    assert deleted['newContent']['deleted'] is True and restored['newContent']['deleted'] is False
    assert deleted['$s']['p']['newContent']['$s']['p']['deletedAt']['t']=='date', deleted
    print('PASS: native list change history links delete and restore with typed lifecycle records')
    with sqlite3.connect(db) as con:
        con.execute("DELETE FROM cards WHERE id='soft-delete-card'")
        con.executemany('DELETE FROM lists WHERE id=?',[(key,) for key in created_lists])
        con.execute("DELETE FROM swimlanes WHERE id='api-lane'")
