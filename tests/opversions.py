"""OpenProject target-version assignments through native HTTP import and export."""
import csv
import io
from html import unescape
import re
import json
import sqlite3
import zipfile
from urllib.parse import urlencode


def run(request, token, db):
    def version_link(number):
        return {'href': f'/api/v3/versions/{number}'}

    def sprint(number, name, status):
        return dict(id=number, name=name, description={'raw': 'Sprint goal'},
                    startDate='2026-12-01', finishDate='2026-12-10',
                    _links={'status': {'href': 'urn:openproject-org:api:v3:sprints:status:' + status}})

    checklist = dict(title='Review', items=[dict(title='Done', done=True, due='2026-12-10T12:00:00.000Z'), dict(title='Pending', done=False)])
    empty_checklist = dict(title='Empty checklist', items=[])
    relation = {'_type': 'Relation', 'type': 'duplicates', '_links': {
        'from': {'href': '/api/v3/work_packages/1'}, 'to': {'href': '/api/v3/work_packages/2'}}}
    limit = dict(title='Empty list', value=7.5, enabled=False, soft=True)
    payload = {'description': {'raw': 'Project overview'}, 'wekanBoardLabels': [dict(name='Unused', color='#012345')],
               'wekanListLimits': [limit, dict(title='Review', value=1e20, enabled=True, soft=True)], 'wekanListColors': [dict(title='Empty list', color='#994466')],
               'wekanLists': ['Empty list', 'Review'], 'wekanSwimlanes': ['Empty lane', 'Delivery'],
               'wekanSwimlaneColors': [dict(title='Empty lane', color='#245789')], '_embedded': {
        'sprints': {'elements': [
            sprint(1, 'Unassigned sprint', 'in_planning'),
            sprint(2, 'Completed without snapshots', 'completed'),
        ]},
        'versions': [
            dict(id=1, name='First', status='open', startDate='2026-12-01', endDate='2026-12-31'),
            dict(id=3, name='Ignored', status='open'),
            dict(id=4, name='Second', status='closed'),
        ],
        'elements': [
            dict(id=1, subject='Multiple', wekanSourceBacklogPosition=0.5, wekanCardKind='story', wekanSplitDone=True, wekanBlocked=True, wekanBlockedReason='Waiting for review', spentTime='PT1H30M0.36S', wekanLabels=['Ready', 'priority:High'], wekanLabelColors=[dict(name='Ready', color='#994466')], wekanChecklists=[checklist, empty_checklist], wekanListName='Review', updatedAt='2026-12-01T11:00:00+01:00', dueDate='2026-12-10', wekanDueComplete=True, wekanRecurrence='weekly', wekanSwimlane='Delivery', wekanCardColor='#245789',
                 wekanEndAt='2026-12-02T10:00:00Z', wekanReceivedAt='2026-12-01T10:00:00Z', wekanReminderAt='2026-12-02T09:00:00+01:00', description={'raw': ''},
                 _embedded={'relations': [relation], 'targetVersions': {'elements': [dict(id=2, name='Second', status='locked', sharing='tree')]}}, _links={
                'version': version_link(3),
                'sprint': {'href': '/api/v3/sprints/1'},
                'projectPhase': {'title': 'Delivery'},
                'priority': {'title': 'High'},
                'observedInVersions': [version_link(3)],
                'labels': [{'title': 'Release'}, {'title': 'Release'}],
                'categories': [{'title': 'Platform'}, {'title': 'Platform'}],
                'category': {'title': 'Ignored alias'},
                'targetVersions': [{'title': 'Second'}, version_link(1), version_link(2)],
            }),
            dict(id=2, subject='Cleared', position=2, wekanSourceBacklogPosition=None, spentTime='PT1M2H', wekanRecurrence='yearly', description={'raw': ''}, _links={
                'version': version_link(3), 'targetVersions': [],
                'parent': {'href': '/api/v3/work_packages/1'},
            }),
            dict(id=3, subject='Legacy', spentTime='P' + '1' + '0' * 305 + 'D', description={'raw': ''}, _links={'version': version_link(1)}),
            dict(id=4, subject='Label target', wekanLabels=['version:First'], wekanBlocked=True),
        ],
    }}
    for attempt in range(2):
        query = urlencode(dict(token=token, source='openproject'))
        status, _, body = request('POST', '/api/boards/import?' + query, json.dumps(payload).encode())
        assert status == 200, (attempt, status, body)
        board = json.loads(body)['_id']
        query = urlencode(dict(token=token, fields='scrum,dates,checklists,labels,dependencies,subtasks'))
        status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
        assert status == 200, (attempt, status, body)
        payload = json.loads(body)
        assert payload['wekanSwimlanes'] == ['Empty lane', 'Delivery', 'Default'], payload
        assert payload['wekanLists'] == ['Empty list', 'Review', 'Work packages'], payload
        assert payload['wekanListColors'] == [dict(title='Empty list', color='#994466')], payload
        assert limit in payload['wekanListLimits'], payload
        assert payload['wekanSwimlaneColors'] == [dict(title='Empty lane', color='#245789')], payload
        if attempt == 0:
            with sqlite3.connect(db) as con:
                description, = con.execute('SELECT description FROM boards WHERE id=?', (board,)).fetchone()
                review_limit = con.execute(
                    "SELECT wip_value,wip_enabled,wip_soft FROM lists WHERE boardId=? AND title='Review'",
                    (board,)).fetchone()
                assert review_limit == (1, 0, 0), review_limit
            assert description == 'Project overview', description
            for fields, expected in [('description', {'raw': 'Project overview'}), ('board-header', None)]:
                selection = urlencode(dict(token=token, fields=fields))
                result, _, exported = request('GET', f'/api/boards/{board}/export/openproject?' + selection)
                assert result == 200 and json.loads(exported).get('description') == expected, (fields, result, exported)
                card = next(row for row in json.loads(exported)['_embedded']['elements'] if row['subject'] == 'Multiple')
                assert card['wekanCardKind'] == 'story', card
                assert card['wekanBlocked'] is True and card['wekanBlockedReason'] == 'Waiting for review', card
            print('PASS: OpenProject board descriptions follow HTTP field selection')
            with sqlite3.connect(db) as con:
                watcher, = con.execute("SELECT id FROM users WHERE username='administrator'").fetchone()
                con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.watchers',json(?)) "
                            "WHERE boardId=? AND title='Multiple'", (json.dumps([watcher, watcher]), board))
            for fields, expected in [('people', {'elements': [{'login': 'administrator'}]}), ('description', None)]:
                selection = urlencode(dict(token=token, fields=fields))
                result, _, exported = request('GET', f'/api/boards/{board}/export/openproject?' + selection)
                assert result == 200, (fields, result, exported)
                card = next(row for row in json.loads(exported)['_embedded']['elements'] if row['subject'] == 'Multiple')
                assert card.get('_embedded', {}).get('watchers') == expected, (fields, card)
                result, _, exported = request('GET', f'/api/boards/{board}/export/jira?' + selection)
                assert result == 200, (fields, result, exported)
                issue = next(row for row in json.loads(exported)['issues'] if row['fields']['summary'] == 'Multiple')
                if expected is None:
                    assert 'watchers' not in issue, issue
                else:
                    assert issue['watchers']['watchers'] == [{'name': 'administrator'}], issue
                result, _, exported = request('GET', f'/api/boards/{board}/export?' + selection)
                assert result == 200, (fields, result, exported)
                native = json.loads(exported)
                card = next(row for row in native['cards'] if row['title'] == 'Multiple')
                if expected is None:
                    assert 'watchers' not in card, card
                else:
                    assert card['watchers'] == [watcher, watcher], card
                    assert watcher in {user['_id'] for user in native['users']}, native['users']
            print('PASS: OpenProject watcher exports follow People selection')
            with sqlite3.connect(db) as con:
                con.execute("UPDATE cards SET dueComplete=0 WHERE boardId=? AND title='Cleared'", (board,))
            for fields in ('dates', 'description'):
                selection = urlencode(dict(token=token, fields=fields))
                result, _, exported = request('GET', f'/api/boards/{board}/export/openproject?' + selection)
                assert result == 200, (fields, result, exported)
                rows = {row['subject']: row for row in json.loads(exported)['_embedded']['elements']}
                if fields == 'dates':
                    assert rows['Multiple']['wekanDueComplete'] is True, rows
                    assert rows['Cleared']['wekanDueComplete'] is False, rows
                    assert rows['Multiple']['wekanRecurrence'] == 'weekly', rows
                    assert rows['Multiple']['wekanReminderAt'] == '2026-12-02T08:00:00.000Z', rows
                    assert 'wekanRecurrence' not in rows['Cleared'], rows
                else:
                    assert all('wekanDueComplete' not in row and 'wekanRecurrence' not in row
                               and 'wekanReminderAt' not in row
                               for row in rows.values()), rows
            print('PASS: OpenProject Dates preserves completion and supported recurrence only when selected')
        versions = payload['_embedded']['versions']
        multiple = next(row for row in payload['_embedded']['elements'] if row['subject'] == 'Multiple')
        assert multiple['updatedAt'] == '2026-12-01T11:00:00+01:00', multiple
        with sqlite3.connect(db) as con:
            modified, = con.execute("SELECT modifiedAt FROM cards WHERE boardId=? AND title='Multiple'",
                                    (board,)).fetchone()
        assert modified == '2026-12-01T10:00:00.000Z', modified
        assert multiple['wekanEndAt'] == '2026-12-02T10:00:00.000Z', multiple
        assert multiple['wekanReceivedAt'] == '2026-12-01T10:00:00.000Z', multiple
        assert multiple['wekanDueComplete'] is True, multiple
        assert multiple['wekanRecurrence'] == 'weekly', multiple
        assert multiple['wekanReminderAt'] == '2026-12-02T08:00:00.000Z', multiple
        assert multiple['position'] == 1 and multiple['wekanSourceBacklogPosition'] == 0.5, multiple
        assert multiple['spentTime'] == 'PT1.5001H', multiple
        assert multiple['wekanCardKind'] == 'story' and multiple['wekanSplitDone'] is True, multiple
        assert multiple['wekanBlocked'] is True and multiple['wekanBlockedReason'] == 'Waiting for review', multiple
        relations = multiple['_embedded']['relations']
        cleared = next(row for row in payload['_embedded']['elements'] if row['subject'] == 'Cleared')
        assert 'spentTime' not in cleared and 'position' not in cleared, cleared
        legacy = next(row for row in payload['_embedded']['elements'] if row['subject'] == 'Legacy')
        assert 'spentTime' not in legacy, legacy
        assert cleared['wekanSourceParent'] is None, cleared
        assert cleared['_links']['parent'] == {'href': f"/api/v3/work_packages/{multiple['id']}"}, cleared
        assert relations == [{'_type': 'Relation', 'type': 'duplicates', '_links': {
            'from': {'href': f"/api/v3/work_packages/{multiple['id']}"},
            'to': {'href': f"/api/v3/work_packages/{cleared['id']}"}}}], relations
        assert multiple['wekanCardColor'] == '#245789', multiple
        assert multiple['wekanChecklists'] == [checklist, empty_checklist], multiple
        assert sorted(multiple['wekanLabels']) == ['OpenProject category: Platform', 'OpenProject label: Release', 'OpenProject phase: Delivery', 'Ready', 'observed-in:Ignored', 'priority:High'], multiple
        assert multiple['_links']['projectPhase'] == {'title': 'Delivery'}, multiple
        assert multiple['_links']['priority'] == {'title': 'High'}, multiple
        assert multiple['_links']['categories'] == [{'title': 'Platform'}], multiple
        assert multiple['_links']['category'] == {'title': 'Platform'}, multiple
        assert multiple['_links']['labels'] == [{'title': 'Release'}], multiple
        label_target = next(row for row in payload['_embedded']['elements'] if row['subject'] == 'Label target')
        assert label_target['_links']['targetVersions'][0]['title'] == 'First', label_target
        assert label_target['wekanBlocked'] is True and 'wekanBlockedReason' not in label_target, label_target
        assert multiple['_links']['observedInVersions'] == [{'title': 'Ignored'}], multiple
        assert dict(name='Ready', color='#994466') in multiple['wekanLabelColors'], multiple
        assert dict(name='Unused', color='#012345') in payload['wekanBoardLabels'], payload
        assert multiple['wekanSwimlane'] == 'Delivery', multiple
        assert { (row['status'], row.get('sharing')) for row in versions if row['name'] == 'Second'} == {('locked', 'tree'), ('closed', None)}, versions
        links = {row['subject']: row['_links'] for row in payload['_embedded']['elements']}
        assert [version['title'] for version in links['Multiple']['targetVersions']] == ['Second', 'First'], links
        assert links['Multiple']['version']['title'] == 'Second', links
        assert links['Multiple']['status']['title'] == 'Review', links
        assert 'version' not in links['Cleared'] and 'targetVersions' not in links['Cleared'], links
        status, _, native_body = request('GET', f'/api/boards/{board}/export?' + urlencode(dict(token=token)))
        assert status == 200, (status, native_body)
        native = json.loads(native_body)
        cleared_card = next(row for row in native['cards'] if row['title'] == 'Cleared')
        cleared_scrum = cleared_card.get('scrum', {})
        assert not cleared_scrum.get('releaseId') and not cleared_scrum.get('releaseIds'), cleared_card
        assert links['Legacy']['version']['title'] == 'First', links
    print('PASS: OpenProject target versions survive native HTTP import, export and reimport')
    status, _, body = request('GET', f'/api/boards/{board}/export/gitlab?' + query)
    assert status == 200, (status, body)
    issue = next(row for row in json.loads(body) if row['title'] == 'Multiple')
    assert issue['iteration']['title'] == 'Unassigned sprint', issue
    assert issue['milestone']['title'] == 'Second', issue

    status, _, body = request('GET', f'/api/boards/{board}/export/linear?' + query)
    assert status == 200, (status, body)
    issue = next(row for row in csv.DictReader(io.StringIO(body.decode('utf-8-sig'))) if row['Title'] == 'Multiple')
    assert issue['Cycle Name'] == 'Unassigned sprint', issue
    assert issue['Project Milestone'] == 'Second', issue
    status, _, body = request('GET', f'/api/boards/{board}/export/pivotal?' + query)
    assert status == 200, (status, body)
    story = next(row for row in csv.DictReader(io.StringIO(body.decode('utf-8-sig'))) if row['Title'] == 'Multiple')
    assert story['Iteration'].isdigit() and int(story['Iteration']) > 0, story
    assert (story['Iteration Start'], story['Iteration End']) == ('Dec 1, 2026', 'Dec 10, 2026'), story
    print('PASS: imported OpenProject planning exports to GitLab, Linear and Pivotal Tracker')
    with sqlite3.connect(db) as con:
        con.execute("UPDATE _wl_scrum_sprints SET document=json_set(document,'$.state','cancelled') "
                    "WHERE boardId=? AND json_extract(document,'$.name')='Unassigned sprint'", (board,))
    try:
        status, _, body = request('GET', f'/api/boards/{board}/export/pivotal?' + query)
        assert status == 200, (status, body)
        rows = csv.DictReader(io.StringIO(body.decode('utf-8-sig')))
        assert 'Iteration' not in rows.fieldnames, rows.fieldnames

        status, _, body = request('GET', f'/api/boards/{board}/export/gitlab?' + query)
        assert status == 200, (status, body)
        issue = next(row for row in json.loads(body) if row['title'] == 'Multiple')
        assert not issue.get('iteration'), issue
        assert issue['milestone']['title'] == 'Second', issue

        status, _, body = request('GET', f'/api/boards/{board}/export/linear?' + query)
        assert status == 200, (status, body)
        issue = next(row for row in csv.DictReader(io.StringIO(body.decode('utf-8-sig'))) if row['Title'] == 'Multiple')
        assert not issue.get('Cycle Name'), issue
        assert issue['Project Milestone'] == 'Second', issue

        status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
        assert status == 200, (status, body)
        embedded = json.loads(body)['_embedded']
        assert all(row['name'] != 'Unassigned sprint' for row in embedded.get('sprints', [])), embedded
        package = next(row for row in embedded['elements'] if row['subject'] == 'Multiple')
        assert 'sprint' not in package['_links'], package
    finally:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE _wl_scrum_sprints SET document=json_set(document,'$.state','planned') "
                        "WHERE boardId=? AND json_extract(document,'$.name')='Unassigned sprint'", (board,))
    print('PASS: planning exports omit cancelled sprints')

    with sqlite3.connect(db) as con:
        con.execute("UPDATE _wl_scrum_sprints SET document=json_set(document,'$.state','closed',"
                    "'$.startedAt','2026-12-03T08:30:00.000Z') "
                    "WHERE boardId=? AND json_extract(document,'$.name')='Unassigned sprint'", (board,))
    try:
        status, _, body = request('GET', f'/api/boards/{board}/export/jira?' + query)
        assert status == 200, (status, body)
        jira = json.loads(body)
        sprint_key, = [key for key, name in jira['names'].items() if name == 'Sprint']
        row = next(row for row in jira['issues'] if row['fields']['summary'] == 'Multiple')
        assert row['wekanCardKind'] == 'story' and row['wekanSplitDone'] is True, row
        assert row['wekanBlocked'] is True and row['wekanBlockedReason'] == 'Waiting for review', row
        assert {'name': 'Ready', 'color': '#994466'} in jira['wekanLabelColors'], jira
        assert {'name': 'Unused', 'color': '#012345'} in jira['wekanLabelColors'], jira
        status, _, excluded = request('GET', f'/api/boards/{board}/export/jira?' +
                                      urlencode(dict(token=token, fields='description')))
        assert status == 200 and 'wekanLabelColors' not in json.loads(excluded), excluded
        assert all('wekanChecklists' not in issue and 'subtasks' not in issue['fields']
                   for issue in json.loads(excluded)['issues']), excluded
        assert {check['title'] for check in row['wekanChecklists']} == {'Review', 'Empty checklist'}, row
        assert row['wekanDueComplete'] is True, row
        assert row['wekanCardDates']['reminderAt'] == '2026-12-02T08:00:00.000Z', row
        assert row['wekanCardDates']['recurrence'] == 'weekly', row
        assert row['wekanCardColor'] == '#245789' and row['wekanSwimlane'] == 'Delivery', row
        issue = row['fields']
        assert {item['fields']['summary']: item['fields']['status']['statusCategory']['key']
                for item in issue['subtasks']} == {'Done': 'done', 'Pending': 'new'}, issue
        assigned, = issue[sprint_key]
        assert assigned['state'] == 'closed', assigned
        assert assigned['startDate'] == '2026-12-01T00:00:00.000Z', assigned
        assert assigned['activatedDate'] == '2026-12-03T08:30:00.000Z', assigned
        assert assigned['endDate'].startswith('2026-12-10'), assigned
    finally:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE _wl_scrum_sprints SET document=json_remove(json_set(document,'$.state','planned'),'$.startedAt') "
                        "WHERE boardId=? AND json_extract(document,'$.name')='Unassigned sprint'", (board,))
    print('PASS: Jira exports the actual start date of closed sprints')

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO _wl_scrum_sprints(id,boardId,document) VALUES(?,?,?)",
                    ('jira-history-fixture', board, json.dumps(dict(
                        _id='jira-history-fixture', name='Previous sprint', state='closed',
                        startedAt='2026-11-15T00:00:00.000Z', completedAt='2026-11-25T00:00:00.000Z'))))
        con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.scrum.pastSprintIds',json(?)) "
                    "WHERE boardId=? AND title='Multiple'",
                    (json.dumps(['jira-history-fixture', 'missing', 'jira-history-fixture']), board))
    try:
        status, _, body = request('GET', f'/api/boards/{board}/export/jira?' + query)
        assert status == 200, (status, body)
        jira = json.loads(body)
        sprint_key, = [key for key, name in jira['names'].items() if name == 'Sprint']
        issue = next(row['fields'] for row in jira['issues'] if row['fields']['summary'] == 'Multiple')
        assert [(row['name'], row['state']) for row in issue[sprint_key]] == [
            ('Previous sprint', 'closed'), ('Unassigned sprint', 'future')], issue

        jira_issue = next(row for row in jira['issues'] if row['fields']['summary'] == 'Multiple')
        jira['wekanScrumMapping'] = dict(estimateFieldId='customfield_90099', estimateUnit='hours')
        jira['names']['customfield_90099'] = 'Sprint estimate'
        jira['schema']['customfield_90099'] = dict(type='number')
        jira_issue['fields']['customfield_90099'] = 2.5
        jira_issue['fields']['created'] = '2026-11-14T10:00:00.000Z'
        # Exercise reconstruction from Jira issue history without portable WeKan snapshots.
        previous_id = jira_issue['fields'][sprint_key][0]['id']
        jira['wekanSprintSnapshots'] = [
            row for row in jira.get('wekanSprintSnapshots', []) if str(row['id']) != str(previous_id)
        ]
        jira_issue['fields'][sprint_key][0].update(
            startDate='2026-11-15T02:00:00.000+0200', endDate='2026-11-25T02:00:00.000+0200',
            completeDate='unavailable')

        jira_issue['wekanDueComplete'] = False
        assert jira['wekanTextFormat'] == 'markdown'
        jira_issue['wekanListName'] = 'Original list'
        jira_issue['changelog'] = dict(histories=[
            dict(created='2026-11-20T10:00:00.000+0200', items=[dict(field='Sprint', **{'from': '', 'to': str(previous_id)})]),
            dict(created='2026-11-26T08:00:00.000Z', items=[dict(field='status', fromString='Closed in Jira')]),
        ])
        jira_issue['fields'].setdefault('subtasks', []).append(dict(id='999999'))
        jira['issues'].insert(0, dict(id='999999', wekanChecklists=[None, {'title': 'Missing items'}], fields={
            'subtasks': [
                dict(id='999999', fields=dict(summary='Already imported')),
                dict(fields=dict(summary='Review', status=dict(statusCategory=dict(key='done')))),
            ],
            'summary': 'Status reference',
            'parent': {},
            'status': dict(name='Closed in Jira', statusCategory=dict(key='done')),
            sprint_key: [dict(id=issue[sprint_key][0]['id'], name='Previous sprint', state='closed')],
        }, changelog=dict(histories=[
            dict(created='2026-11-26T09:00:00.000Z', items=[dict(field='Sprint', **{'from': ''})]),
        ])))
        status, _, body = request('POST', '/api/boards/import?' + urlencode(dict(token=token, source='jira')),
                                  json.dumps(jira).encode())
        assert status == 200, (status, body)
        restored_id = json.loads(body)['_id']

        with sqlite3.connect(db) as con:
            document, card_id, list_id = con.execute(
                "SELECT s.document,c.id,c.listId FROM _wl_scrum_sprints s JOIN cards c ON c.boardId=s.boardId "
                "WHERE s.boardId=? AND json_extract(s.document,'$.name')='Previous sprint' AND c.title='Multiple'",
                (restored_id,)).fetchone()
            closed_list_id, = con.execute(
                "SELECT id FROM lists WHERE boardId=? AND title='Closed in Jira'", (restored_id,)).fetchone()
            original_list_id, = con.execute(
                "SELECT id FROM lists WHERE boardId=? AND title='Original list'", (restored_id,)).fetchone()
        assert closed_list_id != list_id and original_list_id == list_id
        sprint = json.loads(document)
        start = sprint['startSnapshot']
        assert start['partial'] and start['missingEstimates'] == 0 and start['cards'] == [], start
        close = sprint['closeSnapshot']
        assert close['unit'] == 'hours' and close['estimateSource'] == 'customField', close
        with sqlite3.connect(db) as con:
            field_id, = con.execute(
                "SELECT f.id FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id "
                "WHERE b.boardId=? AND f.name='Sprint estimate'", (restored_id,)).fetchone()
        assert start['estimateCustomFieldId'] == close['estimateCustomFieldId'] == field_id, sprint

        status, _, body = request('GET', f'/api/boards/{restored_id}/export?' + urlencode(dict(token=token)))
        assert status == 200, (status, body)
        native = json.loads(body)
        restored_card = next(row for row in native['cards'] if row['title'] == 'Multiple')
        assert any(label['name'] == 'Unused' and label['color'] == '#012345'
                   and label['_id'] not in restored_card['labelIds'] for label in native['labels']), native['labels']
        assert any(label['name'] == 'Ready' and label['color'] == '#994466'
                   and label['_id'] in restored_card['labelIds'] for label in native['labels']), native['labels']
        assert restored_card['cardKind'] == 'story' and restored_card['splitDone'] is True, restored_card
        assert any(lane['_id'] == restored_card['swimlaneId'] and lane['title'] == 'Delivery'
                   for lane in native['swimlanes']), restored_card
        assert {check['title'] for check in native['checklists'] if check['cardId'] == restored_card['_id']} == {'Review', 'Empty checklist'}, native['checklists']
        assert not restored_card['dueComplete'], restored_card
        assert restored_card['reminderAt'] == '2026-12-02T08:00:00.000Z', restored_card
        assert restored_card['recurrenceInterval'] == 'weekly', restored_card
        assert restored_card['color'] == '#245789', restored_card
        assert restored_card['flow'] == dict(blocked=True, blockedReason='Waiting for review', splitDoneListId=list_id), restored_card
        fallback = next(row for row in native['cards'] if row['title'] == 'Status reference')
        assert fallback['parentId'] == restored_card['_id'], fallback
        check, = [row for row in native['checklists'] if row['cardId'] == fallback['_id']]
        item, = [row for row in native['checklistItems'] if row['checklistId'] == check['_id']]
        assert item['title'] == 'Review' and item['isFinished'], item
        transfer = native['scrumTransfer']
        exported = next(row for row in transfer['sprints'] if row['name'] == 'Previous sprint')
        for key in ('startSnapshot', 'closeSnapshot'):
            assert exported[key]['workingDays'] == [1, 2, 3, 4, 5], exported[key]
            assert exported[key]['partial'] and exported[key]['unit'] == 'hours', exported[key]
        assert exported['closeSnapshot']['cards'] == close['cards'], exported

        report_query = urlencode(dict(token=token, sprintId=exported['_id']))
        status, _, body = request('GET', f'/api/boards/{restored_id}/charts/scrumSprint/exportExcel?' + report_query)
        assert status == 200, (status, body)
        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
            xml = b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
        assert b'Previous sprint' in xml and b'hours' in xml and any(float(value) == 2.5 for value in re.findall(rb'<v>([^<]+)</v>', xml)), xml
        assert b'partial' in xml.lower() or b'part of the original snapshot' in xml.lower(), xml



        assert close['partial'] and close['missingEstimates'] == 0 and close['totalEstimate'] == 2.5, close
        assert close['cards'] == [
            dict(cardId=card_id, listId=closed_list_id, estimate=2.5, done=True, archived=False)], close

        status, _, body = request('GET', f'/api/boards/{restored_id}/export/jira?' + query)
        assert status == 200, (status, body)
        restored = json.loads(body)
        restored_key, = [key for key, name in restored['names'].items() if name == 'Sprint']
        restored_issue = next(row['fields'] for row in restored['issues'] if row['fields']['summary'] == 'Multiple')
        assert [(row['name'], row['state']) for row in restored_issue[restored_key]] == [
            ('Previous sprint', 'closed'), ('Unassigned sprint', 'future')], restored_issue
        assert restored_issue[restored_key][0]['completeDate'] == '2026-11-25T00:00:00.000Z', restored_issue

        reference = next(row['fields'] for row in restored['issues'] if row['fields']['summary'] == 'Status reference')
        assert [row['name'] for row in reference[restored_key]] == ['Previous sprint'], reference


        with sqlite3.connect(db) as con:
            con.execute("UPDATE cards SET archived=1 WHERE boardId=? AND title='Status reference'", (restored_id,))
        session = {'Cookie': 'meteor_login_token=' + token}
        status, _, page = request('GET', f'/b/{restored_id}/jira-issues?ui=html5', extra_headers=session)
        assert status == 200, (status, page[:200])
        archive_link = re.search(rb'href="([^"]*/export/jira\?archived=true&amp;fields=[^"]*)"', page)
        assert archive_link, page[:300]
        archive_url = unescape(archive_link.group(1).decode())
        for include in ('false', 'true'):
            url = archive_url if include == 'true' else (f'/api/boards/{restored_id}/export/jira?' +
                                                          urlencode(dict(token=token, archived=include)))
            status, _, body = request('GET', url, extra_headers=session)
            assert status == 200, (status, body)
            archive_transfer = json.loads(body)
            cards = [row for row in archive_transfer['issues'] if row['fields']['summary'] == 'Status reference']
            assert len(cards) == (include == 'true'), archive_transfer
            if cards:
                assert cards[0]['wekanArchived'] is True, cards[0]
                status, _, body = request('POST', '/api/boards/import?' + urlencode(dict(token=token, source='jira')),
                                          json.dumps(archive_transfer).encode())
                assert status == 200, (status, body)
                with sqlite3.connect(db) as con:
                    archived, = con.execute("SELECT archived FROM cards WHERE boardId=? AND title='Status reference'",
                                            (json.loads(body)['_id'],)).fetchone()
                assert archived == 1, archived

        ambiguous = {'issues': [
            dict(id=100, key='DEMO-1', fields=dict(summary='First parent', subtasks=[dict(id=102), dict(id=103)])),
            dict(id=101, key='DEMO-2', fields=dict(summary='Second parent', subtasks=[dict(id=102), dict(id=103)])),
            dict(id=102, fields=dict(summary='Ambiguous child')),
            dict(id=103, fields=dict(summary='Explicit child', parent=dict(id=101))),
            dict(id=104, fields=dict(summary='Cycle first', parent=dict(id=105))),
            dict(id=105, fields=dict(summary='Cycle second', parent=dict(id=104))),
            dict(id=106, fields=dict(summary='Outside cycle', parent=dict(id=104))),
        ]}
        status, _, body = request('POST', '/api/boards/import?' + urlencode(dict(token=token, source='jira')),
                                  json.dumps(ambiguous).encode())
        assert status == 200, (status, body)
        ambiguous_id = json.loads(body)['_id']
        status, _, body = request('GET', f'/api/boards/{ambiguous_id}/export?' + urlencode(dict(token=token)))
        assert status == 200, (status, body)
        rows = {card['title']: card for card in json.loads(body)['cards']}
        assert not rows['Ambiguous child'].get('parentId'), rows
        assert rows['Explicit child']['parentId'] == rows['[DEMO-2] Second parent']['_id'], rows
        assert not rows['Cycle first'].get('parentId') and not rows['Cycle second'].get('parentId'), rows
        assert rows['Outside cycle']['parentId'] == rows['Cycle first']['_id'], rows

    finally:
        with sqlite3.connect(db) as con:
            con.execute("DELETE FROM _wl_scrum_sprints WHERE id='jira-history-fixture' AND boardId=?", (board,))
            con.execute("UPDATE cards SET extra_json=json_remove(extra_json,'$.scrum.pastSprintIds') "
                        "WHERE boardId=? AND title='Multiple'", (board,))
    print('PASS: Jira exports closed sprint history before the current assignment')



    with sqlite3.connect(db) as con:
        release_state, = con.execute(
            "SELECT json_extract(document,'$.state') FROM _wl_scrum_releases "
            "WHERE boardId=? AND json_extract(document,'$.name')='Second'", (board,)).fetchone()
        con.execute(
            "UPDATE _wl_scrum_releases SET document=json_set(document,'$.state','cancelled') "
            "WHERE boardId=? AND json_extract(document,'$.name')='Second'", (board,))
    try:
        status, _, body = request('GET', f'/api/boards/{board}/export/gitlab?' + query)
        assert status == 200, (status, body)
        issue = next(row for row in json.loads(body) if row['title'] == 'Multiple')
        assert issue['milestone']['title'] == 'First', issue
        assert issue['iteration']['title'] == 'Unassigned sprint', issue

        status, _, body = request('GET', f'/api/boards/{board}/export/linear?' + query)
        assert status == 200, (status, body)
        issue = next(row for row in csv.DictReader(io.StringIO(body.decode('utf-8-sig'))) if row['Title'] == 'Multiple')
        assert issue['Project Milestone'] == 'First', issue
        assert issue['Cycle Name'] == 'Unassigned sprint', issue

        status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
        assert status == 200, (status, body)
        embedded = json.loads(body)['_embedded']
        assert {row['name'] for row in embedded['versions']} == {'First', 'Ignored'}, embedded
        package = next(row for row in embedded['elements'] if row['subject'] == 'Multiple')
        assert [row['title'] for row in package['_links']['targetVersions']] == ['First'], package
        assert package['_links']['version'] == package['_links']['targetVersions'][0], package
    finally:
        with sqlite3.connect(db) as con:
            con.execute("UPDATE _wl_scrum_releases SET document=json_set(document,'$.state',?) "
                        "WHERE boardId=? AND json_extract(document,'$.name')='Second'",
                        (release_state, board))
    print('PASS: external exports omit cancelled releases and retain other planning assignments')

    with sqlite3.connect(db) as con:
        con.execute("UPDATE cards SET extra_json=json_remove(extra_json,'$.scrum') WHERE boardId=?", (board,))
    status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
    assert status == 200, (status, body)
    export = json.loads(body)['_embedded']
    assert {version['name'] for version in export['versions']} == {'First', 'Second', 'Ignored'}, export
    assert all('version' not in row['_links'] for row in export['elements']), export
    multiple = next(row for row in export['elements'] if row['subject'] == 'Multiple')
    assert multiple['updatedAt'] == '2026-12-01T11:00:00+01:00', multiple
    import_query = urlencode(dict(token=token, source='openproject'))
    status, _, body = request('POST', '/api/boards/import?' + import_query,
                              json.dumps({'_embedded': export}).encode())
    assert status == 200, (status, body)
    board = json.loads(body)['_id']
    status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
    assert status == 200, (status, body)
    restored = json.loads(body)['_embedded']
    assert sorted((row['name'], row['status']) for row in restored['versions']) == sorted(
        (row['name'], row['status']) for row in export['versions'])
    assigned = [row for row in restored['elements'] if 'version' in row['_links']]
    assert [(row['subject'], row['_links']['version']['title']) for row in assigned] == [
        ('Label target', 'First')], restored
    assert [(row['name'], row['description']['raw']) for row in restored['sprints']] == [
        ('Unassigned sprint', 'Sprint goal'),
    ], restored
    assert all('sprint' not in row['_links'] for row in restored['elements']), restored
    planned = restored['sprints'][0]
    assert (planned['startDate'], planned['finishDate']) == ('2026-12-01', '2026-12-10'), planned
    first = next(row for row in restored['versions'] if row['name'] == 'First')
    assert (first['startDate'], first['endDate']) == ('2026-12-01', '2026-12-31'), first
    print('PASS: unassigned OpenProject versions and sprints survive native HTTP export and reimport')

    card = next(row for row in restored['elements'] if row['subject'] == 'Multiple')
    card['wekanChecklists'][0]['items'][0]['assignee'] = 'Checklist reviewer'
    card.setdefault('_embedded', {})['watchers'] = {'elements': [{'login': 'Imported watcher'}]}
    status, _, body = request('POST', '/_methods/importBoard',
                              json.dumps([{'_embedded': restored}, {}, 'openproject', {'membersMode': 'me'}]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    board = json.loads(body)['result']['_id']
    for fields, expected in [('checklists,people,dates', 'administrator'), ('checklists', None)]:
        query = urlencode(dict(token=token, fields=fields))
        status, _, body = request('GET', f'/api/boards/{board}/export/openproject?' + query)
        assert status == 200, (status, body)
        card = next(row for row in json.loads(body)['_embedded']['elements'] if row['subject'] == 'Multiple')
        item = card['wekanChecklists'][0]['items'][0]
        assert item.get('assignee') == expected, item
        assert item.get('due') == ('2026-12-10T12:00:00.000Z' if expected else None), item
        watchers = card.get('_embedded', {}).get('watchers')
        assert watchers == ({'elements': [{'login': expected}]} if expected else None), card
    for fields, expected_assignee, expected_due in [
        ('checklists,people,dates', 'administrator', '2026-12-10T12:00:00.000Z'),
        ('checklists', None, None),
    ]:
        query = urlencode(dict(token=token, fields=fields))
        status, _, body = request('GET', f'/api/boards/{board}/export/jira?' + query)
        assert status == 200, (status, body)
        jira = json.loads(body)
        issue = next(row for row in jira['issues'] if row['fields']['summary'] == 'Multiple')
        item = issue['wekanChecklists'][0]['items'][0]
        assert item.get('assignee') == expected_assignee and item.get('due') == expected_due, item
        if expected_assignee:
            issue['watchers'] = {'watchers': [
                {'name': 'administrator'}, {'name': 'administrator'}, {'accountId': 'jira-reviewer'},
            ]}
            status, _, body = request('POST', '/_methods/importBoard',
                                      json.dumps([jira, {}, 'jira', {'membersMode': 'me'}]).encode(),
                                      extra_headers={'Cookie': 'meteor_login_token=' + token})
            assert status == 200 and 'result' in json.loads(body), (status, body)
            imported_board = json.loads(body)['result']
            with sqlite3.connect(db) as con:
                due, assignee = con.execute(
                    "SELECT dueAt,assigneeId FROM checklist_items WHERE boardId=? AND title='Done'",
                    (imported_board,)).fetchone()
            assert due == expected_due and assignee == watcher, (due, assignee)
            status, _, body = request('GET', f'/api/boards/{imported_board}/export?' + urlencode(dict(token=token)))
            assert status == 200, (status, body)
            imported_card = next(row for row in json.loads(body)['cards'] if row['title'] == 'Multiple')
            assert imported_card['watchers'] == [watcher], imported_card
    print('PASS: OpenProject checklist assignees and watchers follow member mapping and export field selection')

    with sqlite3.connect(db) as con:
        target, = con.execute("SELECT id FROM cards WHERE boardId=? AND title='Multiple'", (board,)).fetchone()
        watcher, = con.execute("SELECT id FROM users WHERE username='administrator'").fetchone()
        outsider, = con.execute("SELECT id FROM users WHERE username='member'").fetchone()
    with sqlite3.connect(db) as con:
        target_list, = con.execute('SELECT listId FROM cards WHERE id=?', (target,)).fetchone()
        con.execute('UPDATE cards SET sort=1000 WHERE id=?', (target,))
    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO swimlanes(id,boardId,title,sort,archived,createdAt) "
                    "VALUES('scoped-archived-lane',?,'Archived first',-100,1,'2026-12-01')", (board,))
        active_lane, = con.execute('SELECT id FROM swimlanes WHERE boardId=? AND archived=0 '
                                   'ORDER BY sort,id LIMIT 1', (board,)).fetchone()
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'listId': target_list}, {
                                  'title': 'Fallback placement',
                                  'cards': [{'_id': 'later', 'title': 'Later fallback card', 'sort': 20},
                                            {'_id': 'fallback', 'title': 'Active fallback card', 'sort': 10}],
                              }, ['board-header', 'sort']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        placement = con.execute("SELECT listId,swimlaneId FROM cards WHERE boardId=? AND title='Active fallback card'",
                                (board,)).fetchone()
    assert placement == (target_list, active_lane), placement
    with sqlite3.connect(db) as con:
        positions = con.execute(
            "SELECT title,sort FROM cards WHERE boardId=? AND listId=? AND swimlaneId=? "
            "AND (id=? OR title IN ('Active fallback card','Later fallback card')) ORDER BY sort",
            (board, target_list, active_lane, target)).fetchall()
    assert positions == [('Multiple', 1000), ('Active fallback card', 1001), ('Later fallback card', 1002)], positions

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'listId': target_list}, {
                                  'cards': [{'_id': 'first', 'title': 'First in file', 'sort': 20},
                                            {'_id': 'second', 'title': 'Second in file', 'sort': 10}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        positions = con.execute(
            "SELECT title,sort FROM cards WHERE boardId=? AND listId=? AND swimlaneId=? "
            "AND title IN ('First in file','Second in file') ORDER BY sort",
            (board, target_list, active_lane)).fetchall()
    assert positions == [('First in file', 1003), ('Second in file', 1004)], positions

    with sqlite3.connect(db) as con:
        board_count, = con.execute('SELECT COUNT(*) FROM boards').fetchone()
    for title_fields in [{}, {'title': '  '}]:
        status, _, body = request('POST', '/api/boards/import?' + urlencode(dict(token=token, source='wekan')),
                                  json.dumps({**title_fields,
                                              'cards': [{'_id': 'untitled', 'title': 'No destination'}]}).encode())
        assert status == 400, (title_fields, status, body)
    with sqlite3.connect(db) as con:
        assert con.execute('SELECT COUNT(*) FROM boards').fetchone() == (board_count,)

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board}, {
                                  'title': 'Sorted containers',
                                  'swimlanes': [{'_id': 'later-lane', 'title': 'Sorted later lane', 'sort': 20},
                                                {'_id': 'first-lane', 'title': 'Sorted first lane', 'sort': 10}],
                                  'lists': [{'_id': 'later-list', 'title': 'Sorted later list', 'sort': 20},
                                            {'_id': 'first-list', 'title': 'Sorted first list', 'sort': 10}],
                              }, ['board-header', 'sort']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        for table, noun in [('lists', 'list'), ('swimlanes', 'lane')]:
            titles = con.execute(f"SELECT title FROM {table} WHERE boardId=? AND title LIKE 'Sorted %' ORDER BY sort",
                                 (board,)).fetchall()
            assert titles == [(f'Sorted first {noun}',), (f'Sorted later {noun}',)], (table, titles)

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board}, {
                                  'title': 'Containers in file order',
                                  'swimlanes': [{'_id': 'first-lane', 'title': 'File first lane', 'sort': 20},
                                                {'_id': 'second-lane', 'title': 'File second lane', 'sort': 10}],
                                  'lists': [{'_id': 'first-list', 'title': 'File first list', 'sort': 20},
                                            {'_id': 'second-list', 'title': 'File second list', 'sort': 10}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        for table, noun in [('lists', 'list'), ('swimlanes', 'lane')]:
            titles = con.execute(f"SELECT title FROM {table} WHERE boardId=? AND title LIKE 'File %' ORDER BY sort",
                                 (board,)).fetchall()
            assert titles == [(f'File first {noun}',), (f'File second {noun}',)], (table, titles)

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO swimlanes(id,boardId,title,sort,archived,createdAt) "
                    "VALUES('scoped-selected-lane',?,'Selected lane',1000,0,'2026-12-01')", (board,))
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'swimlaneId': 'scoped-selected-lane'}, {
                                  'title': 'Swimlane placement',
                                  'lists': [{'_id': 'local-list', 'title': 'Scoped selected list'}],
                                  'cards': [{'_id': 'local-card', 'listId': 'local-list',
                                             'title': 'Scoped selected card'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        placement = con.execute(
            "SELECT l.swimlaneId,c.swimlaneId,l.title FROM cards c JOIN lists l ON l.id=c.listId "
            "WHERE c.boardId=? AND c.title='Scoped selected card'", (board,)).fetchone()
    assert placement == ('scoped-selected-lane', 'scoped-selected-lane', 'Scoped selected list'), placement

    for expected in [1, 0]:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board, 'swimlaneId': 'scoped-selected-lane'}, {
                                      'lists': [{'_id': 'untitled-list', 'title': ''}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and json.loads(body)['result']['lists'] == expected, (status, body)
    with sqlite3.connect(db) as con:
        count, = con.execute("SELECT COUNT(*) FROM lists WHERE boardId=? AND swimlaneId=? AND title='List'",
                             (board, 'scoped-selected-lane')).fetchone()
    assert count == 1, count

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board}, {
                                  'swimlanes': [{'_id': 'missing-title'}, {'_id': 'empty-title', 'title': ''}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and json.loads(body)['result']['swimlanes'] == 2, (status, body)
    with sqlite3.connect(db) as con:
        count, = con.execute("SELECT COUNT(*) FROM swimlanes WHERE boardId=? AND title='Swimlane'",
                             (board,)).fetchone()
    assert count == 2, count

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'swimlaneId': 'scoped-selected-lane'}, {
                                  'title': 'List reuse',
                                  'lists': [{'_id': 'reuse-list', 'title': 'Scoped selected list'}],
                                  'cards': [{'_id': 'reuse-card', 'listId': 'reuse-list', 'title': 'Card in reused list'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and json.loads(body)['result']['lists'] == 0, (status, body)
    with sqlite3.connect(db) as con:
        placements = con.execute(
            "SELECT DISTINCT listId,swimlaneId FROM cards WHERE boardId=? "
            "AND title IN ('Scoped selected card','Card in reused list')", (board,)).fetchall()
        counts = con.execute("SELECT COUNT(*) FROM lists WHERE boardId=? AND title='Scoped selected list'",
                             (board,)).fetchone()
    assert len(placements) == 1 and placements[0][1] == 'scoped-selected-lane' and counts == (1,), (placements, counts)

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO lists(id,boardId,swimlaneId,title,sort,archived,createdAt) "
                    "VALUES('scoped-old-match',?,?,'Scoped selected list',-100,1,'2026-12-01')", (board, active_lane))
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'swimlaneId': active_lane}, {
                                  'title': 'List reuse boundaries',
                                  'lists': [{'_id': 'reuse-list', 'title': 'Scoped selected list'}],
                                  'cards': [{'_id': 'reuse-card', 'listId': 'reuse-list',
                                             'title': 'Card in newly scoped list'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        placement = con.execute(
            "SELECT l.id,l.swimlaneId,l.archived,c.swimlaneId FROM cards c JOIN lists l ON l.id=c.listId "
            "WHERE c.boardId=? AND c.title='Card in newly scoped list'", (board,)).fetchone()
        assert placement is not None, body
        assert placement[0] not in (placements[0][0], 'scoped-old-match'), placement
        assert placement[1:] == (active_lane, 0, active_lane), placement
        con.execute('UPDATE lists SET archived=1 WHERE id=?', (placement[0],))

    with sqlite3.connect(db) as con:
        selected_list, selected_card = con.execute(
            "SELECT listId,id FROM cards WHERE boardId=? AND title='Scoped selected card'", (board,)).fetchone()
    for lane, expected in [('scoped-selected-lane', 200), (active_lane, 404)]:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board, 'listId': selected_list,
                                               'cardId': selected_card, 'swimlaneId': lane}, {
                                      'title': 'Combined destination',
                                      'cards': [{'_id': 'combined', 'title': 'Combined scope card'}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == expected, (status, body)
    with sqlite3.connect(db) as con:
        placements = con.execute("SELECT listId,swimlaneId FROM cards WHERE boardId=? AND title='Combined scope card'",
                                 (board,)).fetchall()
    assert placements == [(selected_list, 'scoped-selected-lane')], placements

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO lists(id,boardId,swimlaneId,title,sort,archived,createdAt) "
                    "VALUES('scoped-old-list',?,?,'Archived first',-100,1,'2026-12-01')", (board, active_lane))
        fallback_list, = con.execute(
            "SELECT id FROM lists WHERE boardId=? AND archived=0 AND deletedAt IS NULL "
            "AND COALESCE(swimlaneId,'') IN ('',?) ORDER BY sort,id LIMIT 1", (board, active_lane)).fetchone()
        list_count, = con.execute('SELECT COUNT(*) FROM lists WHERE boardId=?', (board,)).fetchone()
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board}, {
                                  'title': 'Board placement',
                                  'cards': [{'_id': 'fallback', 'title': 'Board fallback card'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and 'result' in json.loads(body), (status, body)
    with sqlite3.connect(db) as con:
        placement = con.execute("SELECT listId,swimlaneId FROM cards WHERE boardId=? AND title='Board fallback card'",
                                (board,)).fetchone()
        count, = con.execute('SELECT COUNT(*) FROM lists WHERE boardId=?', (board,)).fetchone()
    assert placement == (fallback_list, active_lane) and count == list_count, (placement, count)

    with sqlite3.connect(db) as con:
        con.execute("INSERT INTO swimlanes(id,boardId,title,sort,archived,createdAt) "
                    "VALUES('scoped-other-lane',?,'Other active lane',100,0,'2026-12-01')", (board,))
        original_lists = con.execute('SELECT id,swimlaneId FROM lists WHERE boardId=?', (board,)).fetchall()
        con.execute("UPDATE lists SET swimlaneId='scoped-other-lane' WHERE boardId=?", (board,))
    try:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board}, {
                                      'title': 'Other lane placement',
                                      'cards': [{'_id': 'fallback', 'title': 'Other lane fallback card'}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and 'result' in json.loads(body), (status, body)
        with sqlite3.connect(db) as con:
            placement = con.execute("SELECT listId,swimlaneId FROM cards WHERE boardId=? AND title='Other lane fallback card'",
                                    (board,)).fetchone()
            count, = con.execute('SELECT COUNT(*) FROM lists WHERE boardId=?', (board,)).fetchone()
        assert placement == (fallback_list, 'scoped-other-lane') and count == list_count, (placement, count)
    finally:
        with sqlite3.connect(db) as con:
            con.executemany('UPDATE lists SET swimlaneId=? WHERE id=?',
                            [(lane, list_id) for list_id, lane in original_lists])

    with sqlite3.connect(db) as con:
        active_lists = con.execute('SELECT id FROM lists WHERE boardId=? AND archived=0', (board,)).fetchall()
        con.executemany('UPDATE lists SET archived=1 WHERE id=?', active_lists)
        last_sort, = con.execute('SELECT MAX(sort) FROM lists WHERE boardId=?', (board,)).fetchone()
    try:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board}, {
                                      'title': 'Missing active list',
                                      'cards': [{'_id': 'fallback', 'title': 'New default list card'}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and json.loads(body)['result']['lists'] == 1, (status, body)
        with sqlite3.connect(db) as con:
            placement = con.execute(
                "SELECT l.swimlaneId,c.swimlaneId,l.sort FROM cards c JOIN lists l ON l.id=c.listId "
                "WHERE c.boardId=? AND c.title='New default list card' AND l.archived=0", (board,)).fetchone()
        assert placement == (active_lane, active_lane, last_sort + 1), placement
    finally:
        with sqlite3.connect(db) as con:
            con.executemany('UPDATE lists SET archived=0 WHERE id=?', active_lists)

    with sqlite3.connect(db) as con:
        active_lanes = con.execute('SELECT id FROM swimlanes WHERE boardId=? AND archived=0', (board,)).fetchall()
        con.executemany('UPDATE swimlanes SET archived=1 WHERE id=?', active_lanes)
        last_sort, = con.execute('SELECT MAX(sort) FROM swimlanes WHERE boardId=?', (board,)).fetchone()
    try:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board}, {'title': 'No containers'},
                                              ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and 'result' in json.loads(body), (status, body)
        with sqlite3.connect(db) as con:
            count, = con.execute('SELECT COUNT(*) FROM swimlanes WHERE boardId=? AND archived=0', (board,)).fetchone()
        assert count == 0, count
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board}, {
                                      'title': 'Missing active swimlane',
                                      'cards': [{'_id': 'fallback', 'title': 'New default swimlane card'}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and json.loads(body)['result']['swimlanes'] == 1, (status, body)
        with sqlite3.connect(db) as con:
            position = con.execute(
                "SELECT s.sort FROM cards c JOIN swimlanes s ON s.id=c.swimlaneId "
                "WHERE c.boardId=? AND c.title='New default swimlane card' AND s.archived=0", (board,)).fetchone()
        assert position == (last_sort + 1,), position
    finally:
        with sqlite3.connect(db) as con:
            con.executemany('UPDATE swimlanes SET archived=0 WHERE id=?', active_lanes)

    with sqlite3.connect(db) as con:
        fallback_card, = con.execute(
            "SELECT id FROM cards WHERE boardId=? AND title='Active fallback card'", (board,)).fetchone()
    for table, parent in [('lists', target_list), ('swimlanes', active_lane)]:
        with sqlite3.connect(db) as con:
            con.execute(f'UPDATE {table} SET archived=1 WHERE id=?', (parent,))
        try:
            status, _, body = request('POST', '/_methods/importScoped',
                                      json.dumps([{'boardId': board, 'cardId': fallback_card}, {
                                          'title': 'Archived parent destination',
                                          'cards': [{'_id': 'unplaced', 'title': 'Unplaced archived-parent card'}],
                                      }, ['board-header']]).encode(),
                                      extra_headers={'Cookie': 'meteor_login_token=' + token})
            assert status == 404, (table, status, body)
            with sqlite3.connect(db) as con:
                count, = con.execute("SELECT COUNT(*) FROM cards WHERE boardId=? AND title='Unplaced archived-parent card'",
                                     (board,)).fetchone()
            assert count == 0, (table, count)
        finally:
            with sqlite3.connect(db) as con:
                con.execute(f'UPDATE {table} SET archived=0 WHERE id=?', (parent,))

    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'swimlaneId': 'scoped-archived-lane'}, {
                                  'title': 'Archived swimlane destination',
                                  'lists': [{'_id': 'unplaced', 'title': 'Unplaced archived-swimlane list'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 404 and b'Destination swimlane not found' in body, (status, body)
    with sqlite3.connect(db) as con:
        count, = con.execute("SELECT COUNT(*) FROM lists WHERE boardId=? AND title='Unplaced archived-swimlane list'",
                             (board,)).fetchone()
    assert count == 0, count

    list_title = 'Imported WIP list'
    for fields, category in [(['board-header', 'scrum'], 'doing'), (['board-header'], None)]:
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board, 'listId': target_list}, {
                                      'title': 'WIP import',
                                      'lists': [{'_id': 'wip-list', 'title': list_title, 'scrum': {'category': 'doing'},
                                                 'width': 384, 'collapsed': True,
                                                 'wipLimit': {'value': 7.5, 'enabled': False, 'soft': True}}],
                                      'cards': [{'_id': 'wip-card', 'listId': 'wip-list',
                                                 'title': 'WIP list card ' + ('archived parent' if category else 'active parent')}],
                                  }, fields]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and 'result' in json.loads(body), (status, body)
        with sqlite3.connect(db) as con:
            value, enabled, soft, stored_category, width, collapsed = con.execute(
                'SELECT wip_value,wip_enabled,wip_soft,scrum_category,width,collapsed FROM lists WHERE boardId=? AND title=? AND archived=0',
                (board, list_title)).fetchone()
            if category:
                con.execute('UPDATE lists SET archived=1 WHERE boardId=? AND title=? AND archived=0', (board, list_title))
            else:
                archived, = con.execute('SELECT COUNT(*) FROM lists WHERE boardId=? AND title=? AND archived=1',
                                        (board, list_title)).fetchone()
                assert archived == 1, archived
        assert (value, enabled, soft, stored_category or None) == (7.5, 0, 1, category)
        assert (width, collapsed) == (384, 1), (width, collapsed)

    status, _, body = request('GET', f'/api/boards/{board}/export?' + urlencode(dict(token=token)))
    assert status == 200, (status, body)
    imported_lists = [row for row in json.loads(body)['lists'] if row['title'] == list_title]
    assert len(imported_lists) == 2, imported_lists
    for row in imported_lists:
        assert (row['width'], row['collapsed']) == (384, 1), row
    archived_export = next(row for row in imported_lists if row['archived'])
    assert archived_export['scrum']['category'] == 'doing', archived_export

    status, _, body = request('GET', f'/api/boards/{board}/export?' +
                              urlencode(dict(token=token, archived='false')))
    assert status == 200, (status, body)
    active_exports = [row for row in json.loads(body)['lists'] if row['title'] == list_title]
    assert len(active_exports) == 1 and not active_exports[0]['archived'], active_exports
    active_titles = {row['title'] for row in json.loads(body)['cards']}
    assert 'WIP list card active parent' in active_titles
    assert 'WIP list card archived parent' not in active_titles

    status, _, body = request('GET', f'/api/boards/{board}/export?' +
                              urlencode(dict(token=token, fields='board-header')))
    assert status == 200, (status, body)
    without_scrum = next(row for row in json.loads(body)['lists'] if row['_id'] == archived_export['_id'])
    assert 'scrum' not in without_scrum and 'scrumTransfer' not in json.loads(body), without_scrum
    assert all(not row.get('scrum', {}).get('category') for row in imported_lists if not row['archived'])
    exported_list = next(row for row in imported_lists if not row['archived'])
    exported_list['title'] = 'Reimported WIP list'
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'listId': target_list},
                                          {'lists': [exported_list]}, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and json.loads(body)['result']['lists'] == 1, (status, body)
    with sqlite3.connect(db) as con:
        settings = con.execute(
            "SELECT width,collapsed,wip_value,wip_enabled,wip_soft FROM lists WHERE boardId=? AND title='Reimported WIP list'",
            (board,)).fetchone()
    assert settings == (384, 1, 7.5, 0, 1), settings

    exported_list['title'] = 'Out-of-range WIP list'
    exported_list['wip_value'] = 1e20
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'listId': target_list},
                                          {'lists': [exported_list]}, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 200 and json.loads(body)['result']['lists'] == 1, (status, body)
    with sqlite3.connect(db) as con:
        value, = con.execute("SELECT wip_value FROM lists WHERE boardId=? AND title='Out-of-range WIP list'",
                             (board,)).fetchone()
    assert value == 1, value

    with sqlite3.connect(db) as con:
        archived_list, = con.execute('SELECT id FROM lists WHERE boardId=? AND title=? AND archived=1',
                                     (board, list_title)).fetchone()
    status, _, body = request('POST', '/_methods/importScoped',
                              json.dumps([{'boardId': board, 'listId': archived_list}, {
                                  'title': 'Archived destination',
                                  'cards': [{'_id': 'unplaced', 'title': 'Unplaced archived-list card'}],
                              }, ['board-header']]).encode(),
                              extra_headers={'Cookie': 'meteor_login_token=' + token})
    assert status == 404 and b'Destination list not found' in body, (status, body)
    with sqlite3.connect(db) as con:
        count, = con.execute("SELECT COUNT(*) FROM cards WHERE boardId=? AND title='Unplaced archived-list card'",
                             (board,)).fetchone()
    assert count == 0, count

    for state in ["archived=1", "archived=0,deletedAt='2026-12-01'"]:
        with sqlite3.connect(db) as con:
            con.execute(f"UPDATE cards SET {state} WHERE id=?", (fallback_card,))
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board, 'cardId': fallback_card}, {
                                      'title': 'Inactive card destination',
                                      'cards': [{'_id': 'unplaced', 'title': 'Unplaced inactive-card import'}],
                                  }, ['board-header']]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 404 and b'Destination card not found' in body, (state, status, body)
        with sqlite3.connect(db) as con:
            count, = con.execute("SELECT COUNT(*) FROM cards WHERE boardId=? AND title='Unplaced inactive-card import'",
                                 (board,)).fetchone()
        assert count == 0, (state, count)

    for fields, expected in [(['people', 'dates', 'checklists', 'subtasks', 'dependencies'], [watcher]), (['description', 'checklists'], None)]:
        title = 'Scoped watcher ' + fields[0]
        source = {'title': 'Scoped import', 'cards': [{'_id': 'source', 'title': title,
                                                      'watchers': [watcher, watcher, outsider],
                                                      'members': [watcher, watcher, outsider],
                                                      'assignees': [watcher, outsider],
                                                      'requesters': [watcher, watcher, outsider],
                                                      'assigners': [watcher, outsider],
                                                      'color': '#245789', 'cardKind': 'story', 'splitDone': True,
                                                      'flow': {'blocked': True, 'blockedReason': 'Waiting for review'},
                                                      'reminderAt': '2026-12-02T09:00:00+01:00', 'dueAt': '2026-12-10', 'dueComplete': True,
                                                      'parentId': 'linked',
                                                      'cardDependencies': [{'cardId': 'linked', 'type': 'custom relationship',
                                                                            'color': '#245789', 'icon': 'flag'},
                                                                           {'cardId': 'source', 'type': 'blocks'},
                                                                           {'cardId': target, 'type': 'blocks'}]},
                                                     {'_id': 'linked', 'title': 'Linked ' + title, 'cardDependencies': ['source']}],
                  'checklists': [{'_id': 'check', 'cardId': 'source', 'title': 'Review',
                                  'hideCheckedChecklistItems': 'dates' in fields,
                                  'hideAllChecklistItems': 'dates' not in fields,
                                  'dueAt': '2026-12-10', 'finishedAt': '2026-12-09'}],
                  'checklistItems': [{'_id': 'item', 'checklistId': 'check',
                                      'title': 'Approve', 'assigneeId': watcher, 'dueAt': '2026-12-10T12:00:00.000Z'},
                                     {'_id': 'outside', 'checklistId': 'check', 'cardId': 'source',
                                      'title': 'Outside assignee', 'assigneeId': outsider}]}
        status, _, body = request('POST', '/_methods/importScoped',
                                  json.dumps([{'boardId': board, 'cardId': target}, source, fields]).encode(),
                                  extra_headers={'Cookie': 'meteor_login_token=' + token})
        assert status == 200 and 'result' in json.loads(body), (status, body)
        with sqlite3.connect(db) as con:
            card_id, extra, completed, color, card_due, parent = con.execute('SELECT id,extra_json,dueComplete,color,dueAt,parentId FROM cards WHERE boardId=? AND title=?', (board, title)).fetchone()
            due, assignee = con.execute("SELECT i.dueAt,i.assigneeId FROM checklist_items i JOIN cards c ON c.id=i.cardId "
                               "WHERE c.boardId=? AND c.title=? AND i.title='Approve'", (board, title)).fetchone()
            hidden_checked, hidden_all, checklist_due, checklist_finished = con.execute(
                "SELECT cl.hideCheckedChecklistItems,cl.hideAllChecklistItems,cl.dueAt,cl.finishedAt FROM checklists cl "
                "JOIN cards c ON c.id=cl.cardId WHERE c.boardId=? AND c.title=? AND cl.title='Review'",
                (board, title)).fetchone()
        assert (bool(hidden_checked), bool(hidden_all)) == ('dates' in fields, 'dates' not in fields)
        assert (checklist_due, checklist_finished) == (
            ('2026-12-10T00:00:00.000Z', '2026-12-09T00:00:00.000Z') if 'dates' in fields else (None, None)
        ), (checklist_due, checklist_finished)
        assert due == ('2026-12-10T12:00:00.000Z' if 'dates' in fields else None), due
        assert assignee == (watcher if 'people' in fields else None), assignee
        with sqlite3.connect(db) as con:
            linked, = con.execute('SELECT id FROM cards WHERE boardId=? AND title=?',
                                  (board, 'Linked ' + title)).fetchone()
            deps = con.execute('SELECT targetCardId,type,color,icon FROM card_dependencies WHERE cardId=?', (card_id,)).fetchall()
            legacy_deps = con.execute('SELECT targetCardId,type FROM card_dependencies WHERE cardId=?', (linked,)).fetchall()
        assert legacy_deps == ([(card_id, 'related-to')] if 'dependencies' in fields else []), legacy_deps
        assert (parent or None) == (linked if 'subtasks' in fields else None), parent
        assert deps == ([(linked, 'related-to', '#245789', 'flag')] if 'dependencies' in fields else []), deps
        with sqlite3.connect(db) as con:
            for table in ('card_members', 'card_assignees'):
                people = con.execute(f'SELECT userId FROM {table} WHERE cardId=?', (card_id,)).fetchall()
                assert people == ([(watcher,)] if 'people' in fields else []), (table, people)
        with sqlite3.connect(db) as con:
            outside_assignee, = con.execute(
                "SELECT i.assigneeId FROM checklist_items i JOIN cards c ON c.id=i.cardId "
                "WHERE c.boardId=? AND c.title=? AND i.title='Outside assignee'", (board, title)).fetchone()
        assert outside_assignee is None, outside_assignee
        assert bool(completed) == ('dates' in fields), completed
        assert card_due == ('2026-12-10T00:00:00.000Z' if 'dates' in fields else None), card_due
        stored = json.loads(extra)
        assert color == '#245789' and stored.get('cardKind') == 'story', (color, stored)
        assert stored.get('splitDone') is True, stored
        assert stored.get('flow') == dict(blocked=True, blockedReason='Waiting for review'), stored
        for field in ('watchers', 'requesters', 'assigners'):
            assert stored.get(field) == expected, (field, stored)
        assert stored.get('reminderAt') == ('2026-12-02T08:00:00.000Z' if 'dates' in fields else None), stored
    print('PASS: existing-board imports preserve destination watchers and reminder dates by field selection')
