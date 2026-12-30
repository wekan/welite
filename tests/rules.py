#!/usr/bin/env python3
"""WeKan's Rules on a shared store (src/wlrules.pas), over HTTP.

    FPC=/path/to/fpc FERRETDB=/path/to/ferretdb python3 -I tests/rules.py

WeLite on FerretDB's SQLite file, as tests/wkui/run.sh runs it: rules made
with the Rules page's methods, and cards made with the REST API that start
them. Checked through FerretDB itself, as WeKan would read the board:

- sortList orders a list's cards by name after each new card;
- linkCard links a new card into a list of another board its user may change;
- negative: an action stored with a board its user may not change links
  nothing there, and the attempt is in Admin Panel / Problems (RuleBleed);
- a rule's history row is in the board's hash chain, and undo and redo take
  the rule away and put it back;
- negative: a stranger cannot undo the board's history, nor run its rules'
  methods.
"""
import hashlib
import http.client
import json
import urllib.parse
import os
import re
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from urllib.parse import urlencode

sys.path.insert(0, str(Path(__file__).resolve().parent))
from wire import Client, Regex  # noqa: E402
import listrole  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
FERRET = Path(os.environ['FERRETDB'])


def port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


def main():
    base = Path(os.environ.get('TMPDIR') or tempfile.gettempdir())
    with tempfile.TemporaryDirectory(prefix='rules.', dir=base) as name:
        tmp = Path(name)
        build = tmp / 'build'
        build.mkdir()
        r = subprocess.run([os.environ.get('FPC', 'fpc'), '-B', '-Fu' + str(ROOT / 'src'), '-FU' + str(build), '-FE' + str(build),
                            str(ROOT / 'src/wlhttp.lpr')], capture_output=True, text=True)
        assert r.returncode == 0, r.stdout[-2000:]
        data = tmp / 'data/local/files/db'
        data.mkdir(parents=True)
        state = tmp / 'state'
        state.mkdir()
        mongo_port, http_port = port(), port()
        mongo_log = (tmp / 'ferret.log').open('w+')
        app_log = (tmp / 'http.log').open('w+')
        ferret = subprocess.Popen([str(FERRET), '--handler=sqlite', '--sqlite-url=' + data.as_uri() + '/', '--state-dir=' + str(state),
                                   '--listen-addr=127.0.0.1:%d' % mongo_port, '--debug-addr=127.0.0.1:%d' % port(), '--log-level=ERROR',
                                   '--telemetry=disable'], stdout=mongo_log, stderr=mongo_log)
        app = None
        try:
            client = Client(mongo_port)
            for _ in range(200):
                try:
                    client.command({'ping': 1})
                    break
                except OSError:
                    assert ferret.poll() is None, 'FerretDB exited'
                    time.sleep(.05)
            # FerretDB knows the collections it made: WeKan makes them at startup.
            for collection in ['boards', 'swimlanes', 'lists', 'cards', 'card_comments', 'checklists', 'checklistItems', 'customFields', 'users',
                               'activities', 'attachments', 'rules', 'triggers', 'actions', 'integrations', 'eventlog', 'changeHistory',
                               'settings']:
                client.command({'create': collection})
            env = dict(os.environ, WELITE_DATA=str(tmp / 'data'), WELITE_SHARED='1', WELITE_PORT=str(http_port),
                       WELITE_SCHEMA=str(ROOT / 'src/schema.sql'), WELITE_DESIGNER=str(ROOT / 'src/designer.sql'),
                       WELITE_PUBLIC=str(ROOT / 'public'), WELITE_I18N=str(ROOT / 'i18n'))
            app = subprocess.Popen([str(build / 'wlhttp')], env=env, cwd=tmp, stdout=app_log, stderr=app_log)

            def request(method, path, data=None, cookie=None, token=None, as_json=False, agent='Mozilla/5.0 Chrome/120.0', revision=None):
                con = http.client.HTTPConnection('127.0.0.1', http_port, timeout=20)
                h = {'Host': 'localhost', 'User-Agent': agent}
                if revision:
                    h['If-Match'] = revision
                if cookie:
                    h['Cookie'] = cookie
                if token:
                    h['Authorization'] = 'Bearer ' + token
                body = None
                if data is not None:
                    if isinstance(data, bytes):
                        h['Content-Type'] = 'application/octet-stream'
                        body = data
                    elif as_json:
                        h['Content-Type'] = 'application/json'
                        body = json.dumps(data)
                    else:
                        h['Content-Type'] = 'application/x-www-form-urlencoded'
                        body = urlencode(data)
                con.request(method, path, body, h)
                resp = con.getresponse()
                result = resp.status, dict(resp.getheaders()), resp.read()
                con.close()
                return result

            for _ in range(200):
                try:
                    request('GET', '/sign-in')
                    break
                except OSError:
                    assert app.poll() is None, 'WeLite exited'
                    time.sleep(.05)
            tokens, cookies, ids = {}, {}, {}
            # The first account is the site admin, who may change every board:
            # the users of these checks are ordinary ones.
            for who in ['admin', 'owner', 'other', 'stranger']:
                status, _, _ = request('POST', '/sign-up', {'username': who, 'password': 'test-password', 'confirm': 'test-password'},
                                       agent='Welite-test')
                assert status == 200, status
                login = json.loads(request('POST', '/users/login', {'username': who, 'password': 'test-password'})[2])
                tokens[who], ids[who] = login['token'], login['id']
                status, headers, _ = request('POST', '/sign-in', {'username': who, 'password': 'test-password'})
                cookie = re.search(r'meteor_login_token=([^;]+)', headers.get('Set-Cookie', ''))
                assert status == 302 and cookie, (status, headers)
                cookies[who] = 'meteor_login_token=' + cookie.group(1)

            def board(who, title, lists):
                b = json.loads(request('POST', '/api/boards', {'title': title, 'owner': ids[who]}, token=tokens[who], as_json=True)[2])
                made = {}
                for list_title in lists:
                    made[list_title] = json.loads(request('POST', '/api/boards/%s/lists' % b['_id'], {'title': list_title},
                                                          token=tokens[who], as_json=True)[2])['_id']
                return b['_id'], b['defaultSwimlaneId'], made

            def call(who, method, *args):
                status, _, body = request('POST', '/_methods/' + urllib.parse.quote(method, safe=''), list(args), cookie=cookies[who], as_json=True)
                return status, json.loads(body)

            def card(who, board_id, list_id, lane, title):
                status, _, body = request('POST', '/api/boards/%s/lists/%s/cards' % (board_id, list_id),
                                          {'title': title, 'authorId': ids[who], 'swimlaneId': lane}, token=tokens[who], as_json=True)
                assert status == 200, body
                return json.loads(body)['_id']

            def find(collection, flt):
                return client.command({'find': collection, 'filter': flt})['cursor']['firstBatch']

            home, lane, lists = board('owner', 'Home', ['Todo', 'Done'])
            away, away_lane, away_lists = board('owner', 'Away', ['Inbox'])
            foreign, _, foreign_lists = board('other', 'Foreign', ['Inbox'])

            # Persist the setting without discarding unrelated board fields.
            auto_archive_url = '/b/%s/auto-archive' % home
            assert request('POST', auto_archive_url, {'days': '30'}, cookie=cookies['stranger'])[0] == 403
            assert request('POST', auto_archive_url, {'days': '30'}, cookie=cookies['owner'])[0] == 200
            stored = find('boards', {'_id': home})[0]
            assert stored['autoArchiveInactiveDays'] == 30 and stored['title'] == 'Home'
            assert request('POST', auto_archive_url, {'days': '4000'}, cookie=cookies['owner'])[0] == 400
            assert find('boards', {'_id': home})[0]['autoArchiveInactiveDays'] == 30
            assert request('POST', auto_archive_url, {'days': ''}, cookie=cookies['owner'])[0] == 200
            assert 'autoArchiveInactiveDays' not in find('boards', {'_id': home})[0]
            print('PASS: only a board admin can set and clear inactivity archiving')

            # sortList: by name, after each new card.
            status, made = call('owner', 'rules.createRule', home, 'Sort by name',
                                {'activityType': 'createCard', 'listName': 'Todo'},
                                {'actionType': 'sortList', 'listName': '*', 'sortField': 'name'})
            assert status == 200 and made['result']['_id'], made
            for title in ['Cherry', 'apple', 'Banana']:
                card('owner', home, lists['Todo'], lane, title)
            order = [c['title'] for c in sorted(find('cards', {'listId': lists['Todo']}), key=lambda c: c['sort'])]
            assert order == ['apple', 'Banana', 'Cherry'], order
            # Negative: another list is not sorted.
            for title in ['Zulu', 'Alpha']:
                card('owner', home, lists['Done'], lane, title)
            order = [c['title'] for c in sorted(find('cards', {'listId': lists['Done']}), key=lambda c: c['sort'])]
            assert order == ['Zulu', 'Alpha'], order
            print('PASS: sortList orders the list by name')

            # createCard: a follow-up card, named with the trigger card's title,
            # in the list the action names. Negative: a list that is not there
            # makes no card.
            status, made = call('owner', 'rules.createRule', home, 'Follow up',
                                {'activityType': 'moveCard', 'listName': 'Done'},
                                {'actionType': 'createCard', 'cardName': 'Review {card}', 'listName': 'Todo', 'swimlaneName': '*'})
            assert status == 200, made
            moved = find('cards', {'listId': lists['Todo'], 'title': 'apple'})[0]['_id']
            def card_revision(path):
                status, _, body = request('GET', path, token=tokens['owner'])
                assert status == 200, body
                return json.dumps(json.loads(body)['revision'])

            listrole.check(client, board, find, request, ids, tokens, card_revision, data / 'wekan.sqlite')

            move_path = '/api/boards/%s/lists/%s/cards/%s' % (home, lists['Todo'], moved)
            status, _, body = request('PUT', move_path, {'listId': lists['Done']}, token=tokens['owner'],
                                      as_json=True, revision=card_revision(move_path))
            assert status == 200, body
            assert len(find('cards', {'listId': lists['Todo'], 'title': 'Review apple'})) == 1
            call('owner', 'rules.deleteRule', made['result']['_id'])
            status, made = call('owner', 'rules.createRule', home, 'Nowhere',
                                {'activityType': 'createCard', 'listName': 'Done'},
                                {'actionType': 'createCard', 'cardName': 'Lost', 'listName': 'No such list'})
            card('owner', home, lists['Done'], lane, 'Trigger')
            assert find('cards', {'title': 'Lost'}) == []
            call('owner', 'rules.deleteRule', made['result']['_id'])
            print('PASS: createCard makes the follow-up card, and none without its list')

            # linkCard: into a list of another board the user may change.
            status, made = call('owner', 'rules.createRule', home, 'Link to Away',
                                {'activityType': 'createCard', 'listName': 'Done'},
                                {'actionType': 'linkCard', 'boardId': away, 'listName': 'Inbox', 'swimlaneName': '*'})
            assert status == 200, made
            linked_rule = made['result']['_id']
            original_rule = find('rules', {'_id': linked_rule})[0]
            action_id = original_rule['actionId']
            # A repeated reference must not run the action twice.
            assert client.command({'update': 'rules', 'updates': [{'q': {'_id': linked_rule},
                'u': {'$set': {'extraActionIds': [action_id, '', action_id]}}}]})['n'] == 1
            source = card('owner', home, lists['Done'], lane, 'Shared work')
            links = find('cards', {'boardId': away, 'linkedId': source})
            assert len(links) == 1 and links[0]['type'] == 'cardType-linkedCard' and links[0]['listId'] == away_lists['Inbox'], links
            # Restore the original document for the history replay check below.
            assert client.command({'update': 'rules', 'updates': [{'q': {'_id': linked_rule},
                'u': original_rule}]})['n'] == 1
            print('PASS: linkCard links the card into a board its user may change')

            # Negative: the same action, stored as naming a board the user may
            # not change (rules.createRule refuses it: RuleBleed), links nothing.
            status, refused = call('owner', 'rules.createRule', home, 'Link to Foreign',
                                   {'activityType': 'createCard', 'listName': 'Done'},
                                   {'actionType': 'linkCard', 'boardId': foreign, 'listName': 'Inbox'})
            assert status == 403 and refused['error'] == 'not-authorized', refused
            rule = find('rules', {'_id': linked_rule})[0]
            client.command({'update': 'actions', 'updates': [{'q': {'_id': rule['actionId']}, 'u': {'$set': {'boardId': foreign}}}]})
            source = card('owner', home, lists['Done'], lane, 'Smuggled')
            assert find('cards', {'boardId': foreign, 'linkedId': source}) == []
            events = [e for e in find('eventlog', {}) if e.get('bleed') == 'RuleBleed']
            assert events and any(e.get('source') == 'canary:rule.cross-board-write' for e in events), events
            print('PASS: a stored action naming a foreign board links nothing, and is recorded')

            # History: each rule write one row of the board's hash chain;
            # undo takes a new rule away, redo puts it back.
            rows = find('changeHistory', {'boardId': home})
            assert all(re.fullmatch('[0-9a-f]{64}', r['integrityHash']) for r in rows), rows
            # The chain also includes card and list changes between rule writes.
            by_previous = {row['previousHash']: row for row in rows}
            assert len(by_previous) == len(rows), 'history forked'
            previous = None
            while previous in by_previous:
                previous = by_previous.pop(previous)['integrityHash']
            assert not by_previous, 'history is disconnected'
            rule_rows = [row for row in rows if row['entityType'] == 'rule']
            assert len(rule_rows) >= 2 and sum(row['changeType'] == 'removed' for row in rule_rows) == 2
            # Negative: the action was changed behind the history's back - undo
            # does not overwrite what it did not write.
            status, conflict = call('owner', 'changeHistory.undoLast', home)
            assert status == 409 and conflict['error'] == 'history-conflict', conflict
            assert len(find('rules', {'_id': linked_rule})) == 1
            client.command({'update': 'actions', 'updates': [{'q': {'_id': rule['actionId']}, 'u': {'$set': {'boardId': away}}}]})

            database = data / 'wekan.sqlite'
            assert database.is_file()
            with sqlite3.connect(database) as db:
                tables = {name: '"' + table.replace('"', '""') + '"' for name, table in
                          db.execute('SELECT name, table_name FROM _ferretdb_collections')}

            def interrupted_undo(board_id, trigger):
                with sqlite3.connect(database) as db:
                    db.execute('CREATE TRIGGER interrupt_replay ' + trigger)
                try:
                    code, response = call('owner', 'changeHistory.undoLast', board_id)
                    assert code == 409 and response['error'] == 'history-conflict', (code, response)
                finally:
                    with sqlite3.connect(database) as db:
                        db.execute('DROP TRIGGER interrupt_replay')

            skip_flag = 'BEFORE UPDATE ON ' + tables['changeHistory'] + ' BEGIN SELECT RAISE(IGNORE); END'
            interrupted_undo(home, skip_flag)
            assert find('rules', {'_id': linked_rule}) == [original_rule]
            # The board must still exist when a rule removal finishes.
            interrupted_undo(home, 'AFTER DELETE ON ' + tables['rules'] + ' BEGIN DELETE FROM ' +
                             tables['boards'] + " WHERE json_extract(_ferretdb_sjson,'$._id')="
                             "json_extract(OLD._ferretdb_sjson,'$.boardId'); END")
            assert find('boards', {'_id': home})
            assert find('rules', {'_id': linked_rule}) == [original_rule]
            status, undone = call('owner', 'changeHistory.undoLast', home)
            assert status == 200 and undone['result']['undone'] is True, undone
            assert find('rules', {'_id': linked_rule}) == []
            status, redone = call('owner', 'changeHistory.redoLast', home)
            assert status == 200 and redone['result']['redone'] is True, redone
            assert len(find('rules', {'_id': linked_rule})) == 1
            source = next(r['_id'] for r in rule_rows if r['entityId'] == linked_rule and r['changeType'] == 'added')
            assert call('owner', 'changeHistory.undoLast', home)[1]['result']['undone']

            def stored_rule():
                return (find('rules', dict(_id=linked_rule)), find('actions', dict(_id=action_id)),
                        find('triggers', dict(_id=original_rule['triggerId'])))

            assert stored_rule() == ([], [], [])
            for table in ('changeHistory', 'actions', 'triggers', 'rules'):
                with sqlite3.connect(database) as db:
                    db.execute('CREATE TRIGGER skip_rule BEFORE INSERT ON ' + tables[table] +
                               ' BEGIN SELECT RAISE(IGNORE); END')
                try:
                    code, response = call('owner', 'changeHistory.restore', [source])
                    assert code == 409 and response['error'] == 'history-conflict', (table, code, response)
                    assert stored_rule() == ([], [], [])
                    assert not find('changeHistory', dict(restoredFromId=source))
                finally:
                    with sqlite3.connect(database) as db:
                        db.execute('DROP TRIGGER skip_rule')
            status, body = call('owner', 'changeHistory.restore', [source])
            assert status == 200 and body['result']['restored'] == 1, body
            assert all(stored_rule())
            [restored_rule] = find('changeHistory', dict(restoredFromId=source))
            assert restored_rule['previousContent'] == {'rule': None}
            assert restored_rule['newContent']['rule']['_id'] == linked_rule
            sibling = dict(original_rule, _id='shared-rule')
            assert client.command({'insert': 'rules', 'documents': [sibling]})['n'] == 1
            status, body = call('owner', 'changeHistory.undoLast', home)
            assert status == 200 and body['result']['undone'], body
            remaining, actions, triggers = stored_rule()
            assert not remaining and actions and triggers
            status, body = call('owner', 'changeHistory.redoLast', home)
            assert status == 200 and body['result']['redone'], body
            assert stored_rule()[1:] == (actions, triggers)
            client.command({'delete': 'rules', 'deletes': [dict(q=dict(_id='shared-rule'), limit=1)]})
            print('PASS: rule restore preserves shared parts and rolls back skipped inserts')
            # Negative: a stranger may not undo the board's history, nor make its rules.
            status, denied = call('stranger', 'changeHistory.undoLast', home)
            assert status == 403 and denied['error'] == 'not-authorized', denied
            status, denied = call('stranger', 'rules.createRule', home, 'Mine', {'activityType': 'createCard'}, {'actionType': 'archive'})
            assert status == 403 and denied['error'] == 'not-authorized', denied
            assert len(find('rules', {'boardId': home})) == 2, find('rules', {'boardId': home})
            print('PASS: rule history undo and redo, and their refusals')

            # Admin Panel / Settings / Appearance's date format (/settings/update)
            # and Board Settings / Date (setBoardDateFormat): the site admin's,
            # and a board admin's of the board's own. Negative: a format that is
            # not one of WeKan's six, a field the page does not write, anybody
            # else - whose attempt is in Admin Panel / Problems (AuthBleed).
            assert client.command({'insert': 'settings', 'documents': [{'_id': 'date-settings', 'hideDateFormat': False}]})['n'] == 1
            status, done = call('admin', '/settings/update', {'_id': 'date-settings'},
                                {'$set': {'hideDateFormat': True, 'globalDateFormat': 'DD-MM-YYYY'}})
            assert status == 200, done
            stored = find('settings', {'_id': 'date-settings'})[0]
            assert stored['hideDateFormat'] is True and stored['globalDateFormat'] == 'DD-MM-YYYY', stored
            for key in ('disableAllExport', 'anonymizeExportUsers', 'disableAllImport'):
                change = {'$set': {key: True}}
                assert call('stranger', '/settings/update', {'_id': 'date-settings'}, change)[0] == 403
                assert call('admin', '/settings/update', {'_id': 'date-settings'}, change)[0] == 200
                assert find('settings', {'_id': 'date-settings'})[0][key] is True
                page = request('GET', '/admin/settings/security', cookie=cookies['admin'])[2]
                assert ('data-option="'+key+'" aria-checked="true"').encode() in page
                assert call('admin', '/settings/update', {'_id': 'date-settings'}, {'$set': {key: False}})[0] == 200
            print('PASS: shared import and export settings require site administration and retain boolean values')
            for modifier, code in [({'$set': {'globalDateFormat': 'invalid'}}, 400), ({'$set': {'smtpHost': 'evil'}}, 403),
                                   ({'$push': {'globalDateFormat': 'x'}}, 400), ({'$set': {'hideDateFormat': 'yes'}}, 400)]:
                status, refused = call('admin', '/settings/update', {'_id': 'date-settings'}, modifier)
                assert status == code, (modifier, status, refused)
            assert call('admin', '/settings/update', {'_id': 'other'}, {'$set': {'hideDateFormat': False}})[0] == 404
            status, refused = call('stranger', '/settings/update', {'_id': 'date-settings'}, {'$set': {'hideDateFormat': False}})
            assert status == 403, refused
            stored = find('settings', {'_id': 'date-settings'})[0]
            assert stored['hideDateFormat'] is True and stored['globalDateFormat'] == 'DD-MM-YYYY' and 'smtpHost' not in stored, stored
            assert call('owner', 'setBoardDateFormat', home, 'MM-DD-YYYY', True)[0] == 200
            assert find('boards', {'_id': home})[0]['dateFormat'] == 'MM-DD-YYYY'
            for who in ['stranger', 'admin']:
                status, refused = call(who, 'setBoardDateFormat', home, 'YYYY-MM-DD', False)
                assert status == 403 and refused['error'] == 'not-authorized', (who, refused)
            stored_board = find('boards', {'_id': home})[0]
            assert stored_board['dateFormat'] == 'MM-DD-YYYY' and stored_board['dateFormatOverride'] is True, stored_board
            sources = {e.get('source') for e in find('eventlog', {}) if e.get('bleed') == 'AuthBleed'}
            assert {'method:/settings/update', 'method:setBoardDateFormat'} <= sources, sources
            print('PASS: Admin Panel and board date formats for their admins only; refusals recorded')

            # Scheduled triggers (wlsched, wlrules RunScheduledRules): a cron
            # schedule of every minute, run by the maintenance pass at the
            # start of the next minute, acts on its list's cards only, once
            # in that minute. Negative: a disabled rule, a card of another
            # list, an invalid schedule - nothing.
            timed, timed_lane, timed_lists = board('owner', 'Timed', ['Queue', 'Kept'])
            queued = card('owner', timed, timed_lists['Queue'], timed_lane, 'Tick')
            kept = card('owner', timed, timed_lists['Kept'], timed_lane, 'Stays')
            status, made = call('owner', 'rules.createRule', timed, 'Every minute',
                                {'activityType': 'scheduledTrigger', 'scheduleKind': 'cron', 'cron': '* * * * *', 'listName': 'Queue'},
                                {'actionType': 'archive'})
            assert status == 200, made
            status, off = call('owner', 'rules.createRule', timed, 'Disabled',
                               {'activityType': 'scheduledTrigger', 'scheduleKind': 'cron', 'cron': '* * * * *', 'listName': 'Kept'},
                               {'actionType': 'archive'})
            assert status == 200, off
            assert call('owner', 'rules.setEnabled', off['result']['_id'], False)[0] == 200
            status, bad = call('owner', 'rules.createRule', timed, 'Never',
                               {'activityType': 'scheduledTrigger', 'scheduleKind': 'cron', 'cron': '61 * * * *', 'listName': 'Kept'},
                               {'actionType': 'archive'})
            assert status == 200, bad
            # The disabled trigger still runs its schedule. Other boards and
            # non-string references must not reuse it to archive the kept card.
            tid = off['result']['triggerId']
            aid = off['result']['actionId']
            invalid = [dict(boardId=foreign, triggerId=tid),
                       dict(boardId=home, extraTriggerIds=[tid]),
                       dict(boardId=Regex(timed, ''), triggerId=tid),
                       dict(boardId=timed, triggerId=Regex(tid, '')),
                       dict(boardId=timed, extraTriggerIds=[Regex(tid, '')])]
            assert client.command({'insert': 'rules', 'documents': [
                dict(link, _id='invalid-link-'+str(i), actionId=aid, enabled=True)
                for i, link in enumerate(invalid)]})['n'] == len(invalid)
            previous_slot = find('triggers', {'_id': tid})[0].get('lastRunKey')
            deadline = time.time() + 130
            while time.time() < deadline and (not find('cards', {'_id': queued})[0].get('archived')
                    or find('triggers', {'_id': tid})[0].get('lastRunKey') == previous_slot):
                time.sleep(2)
            assert find('cards', {'_id': queued})[0].get('archived') is True, 'the scheduled rule did not run'
            assert find('triggers', {'_id': tid})[0].get('lastRunKey') != previous_slot
            assert find('cards', {'_id': kept})[0].get('archived') is False, 'a disabled or invalid rule ran'
            print('PASS: RuleLinkBleed scheduled triggers require typed links on their own board')
            trig = find('triggers', {'_id': made['result']['triggerId']})[0]
            assert re.fullmatch(r'\d{4}-\d\d-\d\d \d\d:\d\d', trig.get('lastRunKey', '')), trig
            print('PASS: a scheduled rule runs on its list\'s cards each minute; a disabled or invalid one does not')

            # History of a card's title and description (WeKan's
            # card-clear-undo-redo): clearing is an edit, its row says
            # removed, undo puts it back and redo clears it again; a REST
            # title of only spaces clears it; clearing an empty title records
            # nothing; an undo never overwrites a newer edit.
            texts, texts_lane, texts_lists = board('owner', 'Texts', ['Inbox'])
            note = card('owner', texts, texts_lists['Inbox'], texts_lane, 'Alpha Card')
            path = '/api/boards/%s/lists/%s/cards/%s' % (texts, texts_lists['Inbox'], note)
            def put(fields):
                status, _, body = request('PUT', path, fields, token=tokens['owner'], as_json=True, revision=card_revision(path))
                assert status == 200, (fields, status, body)
            def rows(field):
                return [r for r in find('changeHistory', {'entityType': 'card', 'entityId': note})
                        if (r.get('previousContent') or {}).get('field') == field or (r.get('newContent') or {}).get('field') == field]
            def current(field):
                return find('cards', {'_id': note})[0].get(field)
            put({'description': 'Kept in History'})
            put({'description': ''})
            assert current('description') == ''
            assert any(r['changeType'] == 'removed' and r['previousContent']['value'] == 'Kept in History' for r in rows('description')), rows('description')
            before = rows('description')
            interrupted_undo(texts, skip_flag)
            assert current('description') == '' and rows('description') == before
            assert call('owner', 'changeHistory.undoLast', texts)[1]['result']['undone'] is True
            assert current('description') == 'Kept in History'
            assert call('owner', 'changeHistory.redoLast', texts)[1]['result']['redone'] is True
            assert current('description') == ''
            put({'title': '   '})
            assert current('title') == '', 'only spaces clears the title'
            assert [r['changeType'] for r in rows('title')] == ['removed'], rows('title')
            put({'title': ''})
            assert len(rows('title')) == 1, 'clearing an empty title records nothing'
            assert call('owner', 'changeHistory.undoLast', texts)[1]['result']['undone'] is True
            assert current('title') == 'Alpha Card'
            # Negative: the title edited after the row - undo of the row
            # before it is a conflict, and the newer title stays.
            put({'title': 'Beta'})
            assert call('owner', 'changeHistory.undoLast', texts)[1]['result']['undone'] is True
            assert current('title') == 'Alpha Card'
            previous = card_revision(path)
            put({'title': 'Gamma'})
            assert request('PUT', path, {'title': 'Stale'}, token=tokens['owner'], as_json=True, revision=previous)[0] == 412
            assert current('title') == 'Gamma'
            client.command({'update': 'cards', 'updates': [{'q': {'_id': note}, 'u': {'$set': {'title': 'Changed elsewhere'}}}]})
            status, conflict = call('owner', 'changeHistory.undoLast', texts)
            assert status == 409 and conflict['error'] == 'history-conflict', conflict
            assert current('title') == 'Changed elsewhere'
            # And a stranger undoes nothing on the board.
            assert call('stranger', 'changeHistory.undoLast', texts)[0] == 403
            print('PASS: a card\'s title and description History: cleared, undone, redone, trimmed, nothing for no change, conflicts refused')
            # changeHistory.page (WeKan's History views): the board's rows,
            # newest first, searched, paged, each author counted; and Restore
            # of a card's description row puts that value back. Negative: a
            # board the caller cannot see, a scope without its id, a request
            # with no scope or user, wrong types, and a stranger's restore.
            status, page = call('owner', 'changeHistory.page', {'scope': 'board', 'scopeId': texts})
            assert status == 200, page
            page = page['result']
            assert page['total'] == len(page['rows']) >= 4 and page['page'] == 1, page
            stamps = [r['createdAt'] for r in page['rows']]
            assert stamps == sorted(stamps, reverse=True), 'newest first'
            assert page['contributors'] == [{'userId': ids['owner'], 'count': page['total']}], page['contributors']
            status, found = call('owner', 'changeHistory.page', {'scope': 'board', 'scopeId': texts, 'search': 'KEPT IN history'})
            assert status == 200 and found['result']['total'] >= 1, found
            assert all('Kept in History' in json.dumps(r) for r in found['result']['rows'])
            status, paged = call('owner', 'changeHistory.page', {'scope': 'board', 'scopeId': texts, 'pageSize': 1, 'page': 999})
            assert paged['result']['page'] == page['total'] and len(paged['result']['rows']) == 1, 'past the end: the last page'
            assert paged['result']['rows'][0]['_id'] == page['rows'][-1]['_id']
            assert call('owner', 'changeHistory.page', {'scope': 'card', 'scopeId': note})[1]['result']['total'] == page['total']
            status, mine = call('owner', 'changeHistory.page', {'userId': ids['owner']})
            assert status == 200 and mine['result']['total'] >= page['total']
            status, denied = call('stranger', 'changeHistory.page', {'scope': 'board', 'scopeId': texts})
            assert status == 403 and denied['error'] == 'not-authorized', denied
            status, theirs = call('stranger', 'changeHistory.page', {'userId': ids['owner']})
            assert status == 200 and not any(r.get('boardId') == texts for r in theirs['result']['rows']), 'never another board\'s rows'
            for bad in ({'scope': 'board'}, {'scopeId': texts}, {}, {'scope': 'nowhere', 'scopeId': texts},
                        {'scope': 'board', 'scopeId': texts, 'search': 5}, {'scope': 'board', 'scopeId': texts, 'page': '2'}):
                assert call('owner', 'changeHistory.page', bad)[0] == 400, bad
            assert call('owner', 'changeHistory.page', {'scope': 'card', 'scopeId': 'no-such-card'})[0] == 404
            kept = next(r for r in page['rows'] if (r.get('newContent') or {}).get('value') == 'Kept in History')
            assert call('stranger', 'changeHistory.restore', [kept['_id']])[0] == 403
            assert current('description') == ''
            def skipped_card_restore(row_id, read):
                before = read()
                with sqlite3.connect(database) as db:
                    db.execute('CREATE TRIGGER skip_card BEFORE INSERT ON ' + tables['changeHistory'] +
                               ' BEGIN SELECT RAISE(IGNORE); END')
                try:
                    code, response = call('owner', 'changeHistory.restore', [row_id])
                    assert code == 409 and response['error'] == 'history-conflict', (code, response)
                    assert read() == before
                    assert not find('changeHistory', dict(restoredFromId=row_id))
                finally:
                    with sqlite3.connect(database) as db:
                        db.execute('DROP TRIGGER skip_card')

            skipped_card_restore(kept['_id'], lambda: current('description'))
            status, restored = call('owner', 'changeHistory.restore', [kept['_id']])
            assert status == 200 and restored['result']['restored'] == 1, restored
            assert current('description') == 'Kept in History'
            assert any(r['changeType'] == 'restored' and r.get('restoredFromId') == kept['_id'] for r in rows('description'))
            print('PASS: History page: scoped, newest first, searched, paged, counted, refused outside access; a card row restored')
            # Turn off all webhooks (WeKan's webhooksDisabled): while it is on a
            # board admin adds and changes no webhook, each attempt recorded; a
            # delete still works. Negative: a stranger's refusal is not this.
            base = '/api/boards/%s/integrations' % home
            status, _, body = request('POST', base, {'url': 'https://1.1.1.1/hook'}, token=tokens['owner'], as_json=True)
            assert status == 200, body
            hook = json.loads(body)['_id']
            client.command({'update': 'settings', 'updates': [{'q': {}, 'u': {'$set': {'webhooksDisabled': True}}, 'multi': True}]})
            if not find('settings', {}):
                client.command({'insert': 'settings', 'documents': [{'_id': 'hook-switch', 'webhooksDisabled': True}]})
            switched = lambda: sum(r.get('count', 1) for r in find('eventlog', {'bleed': 'Webhooks turned off'}))
            before = switched()
            status, _, body = request('POST', base, {'url': 'https://1.1.1.1/other'}, token=tokens['owner'], as_json=True)
            assert status == 403 and b'webhooks-disabled' in body, (status, body)
            status, _, body = request('PUT', base + '/' + hook, {'title': 'Renamed'}, token=tokens['owner'], as_json=True)
            assert status == 403 and b'webhooks-disabled' in body, (status, body)
            assert len(find('integrations', {'boardId': home})) == 1 and find('integrations', {'_id': hook})[0].get('title') != 'Renamed'
            assert switched() >= before + 2, 'each refused write is in Admin Panel -> Problems'
            was = switched()
            assert request('POST', base, {'url': 'https://1.1.1.1/x'}, token=tokens['stranger'], as_json=True)[0] in (403, 404)
            assert switched() == was, 'negative: a stranger, refused anyway, is not recorded'
            assert request('DELETE', base + '/' + hook, token=tokens['owner'])[0] == 200, 'a delete is the cleanup'
            client.command({'update': 'settings', 'updates': [{'q': {}, 'u': {'$unset': {'webhooksDisabled': ''}}, 'multi': True}]})
            status, _, body = request('POST', base, {'url': 'https://1.1.1.1/back'}, token=tokens['owner'], as_json=True)
            assert status == 200, ('turned on again', body)
            print('PASS: Turn off all webhooks: no webhook added or changed while it is on, recorded; a delete allowed')

            settings, settings_lane, columns = board('owner', 'Settings', ['Tasks'])
            column = columns['Tasks']
            base = '/api/boards/' + settings
            status, _, body = request('POST', base + '/members/' + ids['other'] + '/add',
                                      dict(action='add', isAdmin=False), token=tokens['owner'], as_json=True)
            assert status == 200, body
            list_path = base + '/lists/' + column
            status, _, body = request('PUT', list_path, dict(title='Renamed'),
                                      token=tokens['other'], as_json=True, revision=card_revision(list_path))
            assert status == 200, body
            source = next(r['_id'] for r in find('changeHistory', dict(entityId=column))
                          if r['changeType'] == 'edited')

            def allow_write(allowed):
                rule = dict(roleExceptions=dict(normal=dict(write=allowed)))
                client.command({'update': 'lists', 'updates': [dict(q=dict(_id=column), u={'$set': rule})]})

            def title():
                return find('lists', dict(_id=column))[0]['title']

            allow_write(False)
            assert call('other', 'changeHistory.undoLast', settings)[0] == 403
            assert title() == 'Renamed'
            allow_write(True)
            assert call('other', 'changeHistory.undoLast', settings)[0] == 200
            assert title() == 'Tasks'
            allow_write(False)
            assert call('other', 'changeHistory.redoLast', settings)[0] == 403
            assert call('other', 'changeHistory.restore', [source])[0] == 403
            assert title() == 'Tasks'
            allow_write(True)
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER ignore_history BEFORE INSERT ON ' + tables['changeHistory'] +
                           ' BEGIN SELECT RAISE(IGNORE); END')
            try:
                assert call('other', 'changeHistory.restore', [source])[0] == 409
                assert title() == 'Tasks'
                assert not find('changeHistory', dict(restoredFromId=source))
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER ignore_history')
            assert call('other', 'changeHistory.restore', [source])[0] == 200
            assert title() == 'Renamed'
            assert len(find('changeHistory', dict(restoredFromId=source))) == 1
            print('PASS: list history follows current write permissions and rolls back a skipped restore record')

            origin, origin_lane, start = board('owner', 'Origin', ['Inbox'])
            target, target_lane, end = board('owner', 'Target', ['Done'])
            moving = card('owner', origin, start['Inbox'], origin_lane, 'Transfer')
            path = '/api/boards/%s/lists/%s/cards/%s' % (origin, start['Inbox'], moving)
            fields = dict(newBoardId=target, newListId=end['Done'], newSwimlaneId=target_lane, moveReason='Ready')
            status, _, body = request('PUT', path, fields, token=tokens['owner'],
                                      as_json=True, revision=card_revision(path))
            assert status == 200, body
            [move] = find('changeHistory', dict(entityId=moving, group='position'))

            def location():
                [current_card] = find('cards', dict(_id=moving))
                return tuple(current_card.get(k) for k in ('boardId', 'swimlaneId', 'listId', 'sort'))

            moved_to = location()
            assert moved_to[:3] == (target, target_lane, end['Done'])
            status, body = call('owner', 'changeHistory.undoLast', target)
            assert status == 200 and body['result']['undone'], body
            moved_from = location()
            assert moved_from[:3] == (origin, origin_lane, start['Inbox'])
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER skip_move BEFORE INSERT ON ' + tables['changeHistory'] +
                           ' BEGIN SELECT RAISE(IGNORE); END')
            try:
                status, body = call('owner', 'changeHistory.restore', [move['_id']])
                assert status == 409, body
                assert location() == moved_from
                assert not find('changeHistory', dict(restoredFromId=move['_id']))
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER skip_move')
            status, body = call('owner', 'changeHistory.restore', [move['_id']])
            assert status == 200 and body['result']['restored'] == 1, body
            assert location() == moved_to
            [checkpoint] = find('changeHistory', dict(restoredFromId=move['_id']))
            assert checkpoint['isCheckpoint'] and checkpoint['boardId'] == target
            print('PASS: shared cross-board restore commits the move and its checkpoint together')

            status, _, body = request('POST', '/b/'+target+'/swimlanes/archive',
                                      dict(lane=target_lane), cookie=cookies['owner'])
            assert status == 200, (status, body[:200])
            [archive] = find('changeHistory', dict(entityId=target_lane, group='lifecycle'))
            assert archive['newContent']['archiveCards'] == [moving]

            def archive_state():
                [current_lane] = find('swimlanes', dict(_id=target_lane))
                [current_card] = find('cards', dict(_id=moving))
                return current_lane['archived'], current_card['archived']

            assert archive_state() == (True, True)
            status, body = call('owner', 'changeHistory.undoLast', target)
            assert status == 200 and body['result']['undone'], body
            assert archive_state() == (False, False)
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER skip_archive BEFORE INSERT ON ' + tables['changeHistory'] +
                           ' BEGIN SELECT RAISE(IGNORE); END')
            try:
                status, body = call('owner', 'changeHistory.restore', [archive['_id']])
                assert status == 409, body
                assert archive_state() == (False, False)
                assert not find('changeHistory', dict(restoredFromId=archive['_id']))
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER skip_archive')
            status, body = call('owner', 'changeHistory.restore', [archive['_id']])
            assert status == 200 and body['result']['restored'] == 1, body
            assert archive_state() == (True, True)
            assert len(find('changeHistory', dict(restoredFromId=archive['_id']))) == 1
            print('PASS: shared swimlane archive and card roll back on a skipped restore record')

            active = card('owner', settings, column, settings_lane, 'Active')
            assert request('DELETE', list_path, token=tokens['other'])[0] == 200
            [removed] = find('changeHistory', dict(entityId=column, changeType='removed'))

            def batch_state():
                [parent] = find('lists', dict(_id=column))
                [child] = find('cards', dict(_id=active))
                assert parent.get('deleteBatchId') == child.get('deleteBatchId')
                assert bool(parent.get('deletedAt')) == bool(child.get('deletedAt'))
                return parent.get('deleteBatchId')

            assert batch_state() == removed['batchId']
            allow_write(False)
            status, body = call('other', 'changeHistory.restore', [removed['_id']])
            assert status == 403, body
            assert batch_state() == removed['batchId']
            allow_write(True)
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER skip_list BEFORE INSERT ON ' + tables['changeHistory'] +
                           ' BEGIN SELECT RAISE(IGNORE); END')
            try:
                status, body = call('other', 'changeHistory.restore', [removed['_id']])
                assert status == 409, body
                assert batch_state() == removed['batchId']
                assert not find('changeHistory', dict(restoredFromId=removed['_id']))
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER skip_list')
            status, body = call('other', 'changeHistory.restore', [removed['_id']])
            assert status == 200 and body['result']['restored'] == 1, body
            assert batch_state() is None
            [added] = find('changeHistory', dict(restoredFromId=removed['_id']))
            assert added['batchId'] == removed['batchId']
            status, body = call('other', 'changeHistory.undoLast', settings)
            assert status == 200 and body['result']['undone'], body
            assert batch_state() == removed['batchId']
            status, body = call('other', 'changeHistory.redoLast', settings)
            assert status == 200 and body['result']['redone'], body
            assert batch_state() is None
            print('PASS: shared list restoration checks current write access and commits only with its batch record')

            status, _, body = request('PUT', list_path, dict(title='Later'),
                                      token=tokens['owner'], as_json=True, revision=card_revision(list_path))
            assert status == 200, body
            status, body = call('owner', 'changeHistory.restore', [source])
            assert status == 200 and body['result']['restored'] == 1, body
            assert title() == 'Renamed'
            pair = find('changeHistory', dict(restoredFromId=source, restoredByUserId=ids['owner']))
            assert len(pair) == 2, pair
            by_author = {entry['userId']: entry for entry in pair}
            assert by_author[ids['other']]['integrityHash'] == by_author[ids['owner']]['previousHash']
            print('PASS: shared restore links the original author and the restorer in the board history')

            target_id = card('owner', texts, texts_lists['Inbox'], texts_lane, 'Prerequisite')
            url = '/api/boards/%s/cards/%s/dependencies' % (texts, note)
            status, _, body = request('POST', url, dict(cardId=target_id, type='blocks'),
                                      token=tokens['owner'], as_json=True)
            assert status == 200, body
            [edge] = rows('cardDependencies')
            original_edges = current('cardDependencies')
            assert original_edges[0]['cardId'] == target_id
            status, body = call('owner', 'changeHistory.undoLast', texts)
            assert status == 200 and body['result']['undone'], body
            assert not current('cardDependencies')
            skipped_card_restore(edge['_id'], lambda: current('cardDependencies'))
            status, body = call('owner', 'changeHistory.restore', [edge['_id']])
            assert status == 200 and body['result']['restored'] == 1, body
            assert current('cardDependencies') == original_edges
            assert len(find('changeHistory', dict(restoredFromId=edge['_id']))) == 1
            print('PASS: shared card field and dependency restores roll back with their history records')

            base = '/api/boards/%s/cards/%s/checklists' % (texts, note)
            status, _, body = request('POST', base, dict(title='Review'), token=tokens['owner'], as_json=True)
            assert status == 200, body
            checklist = json.loads(body)['_id']
            path = base + '/' + checklist
            status, _, body = request('POST', path+'/items', dict(title='Check'), token=tokens['owner'], as_json=True)
            assert status == 200, body
            item = json.loads(body)['_id']

            def checklist_state():
                return find('checklists', dict(_id=checklist)), find('checklistItems', dict(_id=item))

            assert all(checklist_state())
            assert request('DELETE', path, token=tokens['owner'])[0] == 200
            assert checklist_state() == ([], [])
            [deleted] = find('changeHistory', dict(entityId=checklist, changeType='removed'))
            skipped_card_restore(deleted['_id'], checklist_state)
            code, response = call('owner', 'changeHistory.restore', [deleted['_id']])
            assert code == 200 and response['result']['restored'] == 1, response
            [parent], [child] = checklist_state()
            assert parent['cardId'] == child['cardId'] == note
            assert child['checklistId'] == checklist and child['title'] == 'Check'
            [record] = find('changeHistory', dict(restoredFromId=deleted['_id']))
            assert record['cardId'] == note and record['entityId'] == checklist
            print('PASS: shared checklist restore commits its items and history together')

            query = urlencode(dict(boardId=texts, swimlaneId=texts_lane, listId=texts_lists['Inbox'],
                                   cardId=note, fileName='review.bin'))
            status, _, body = request('POST', '/api/attachment/upload?'+query, b'review', token=tokens['owner'])
            assert status == 200, body
            attachment = json.loads(body)['attachmentId']
            def metadata():
                return find('attachments', dict(_id=attachment))[0]

            uploaded = metadata()
            assert request('DELETE', '/api/attachment/delete/'+attachment, token=tokens['owner'])[0] == 200
            [deleted] = find('changeHistory', dict(entityId=attachment, changeType='removed'))
            assert metadata()['deleteBatchId'] == deleted['batchId']
            skipped_card_restore(deleted['_id'], metadata)
            code, response = call('owner', 'changeHistory.restore', [deleted['_id']])
            assert code == 200 and response['result']['restored'] == 1, response
            assert metadata() == uploaded
            assert call('owner', 'changeHistory.undoLast', texts)[1]['result']['undone']
            assert 'deletedAt' in metadata()
            assert call('owner', 'changeHistory.redoLast', texts)[1]['result']['redone']
            assert metadata() == uploaded
            print('PASS: shared attachment restoration, undo and redo preserve the original metadata')

            def scrum_list():
                return find('lists', dict(_id=column))[0]

            code, response = call('owner', 'scrum.updateList', settings, column, dict(category='done'), 0)
            assert code == 200, response
            [source] = find('changeHistory', dict(entityId=column, group='scrum'))
            code, response = call('owner', 'scrum.updateList', settings, column, dict(category='doing'), 1)
            assert code == 200 and scrum_list()['scrum']['category'] == 'doing', response
            # Use WeKan's coordinated history head for the failed write and retry.
            def board_key(kind):
                return hashlib.sha256(json.dumps([kind, settings], separators=(',', ':')).encode()).hexdigest()

            [latest] = find('changeHistory', dict(entityId=column, group='scrum', previousHash=source['integrityHash']))
            gate = dict(_id=board_key('history-writer-gate'), boardId=settings, version=1, mode='coordinated',
                        migrationId='11111111-2222-4333-8444-555555555555', writers=[])
            head = dict(_id=board_key('history-chain'), boardId=settings, version=1,
                        hash=latest['integrityHash'], pending=None, pendingHash=None)
            for name, entry in [('historyWriterGates', gate), ('historyChainHeads', head)]:
                client.command({'create': name})
                assert client.command({'insert': name, 'documents': [entry]})['n'] == 1

            def current_head():
                return find('historyChainHeads', dict(_id=head['_id']))

            skipped_card_restore(source['_id'], scrum_list)
            assert current_head() == [head]
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER lose_scrum AFTER INSERT ON ' + tables['changeHistory'] +
                           ' BEGIN DELETE FROM ' + tables['changeHistory'] + ' WHERE rowid=NEW.rowid; END')
            try:
                code, response = call('owner', 'changeHistory.restore', [source['_id']])
                assert code == 409 and response['error'] == 'history-conflict', response
                assert scrum_list()['scrumRevision'] == 2 and current_head() == [head]
                assert not find('changeHistory', dict(restoredFromId=source['_id']))
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER lose_scrum')
            code, response = call('owner', 'changeHistory.restore', [source['_id']])
            assert code == 200 and response['result']['restored'] == 1, response
            assert scrum_list()['scrum']['category'] == 'done' and scrum_list()['scrumRevision'] == 3
            [restored] = find('changeHistory', dict(restoredFromId=source['_id']))
            assert current_head() == [dict(head, hash=restored['integrityHash'])]
            assert restored['previousHash'] == head['hash']
            assert restored['previousContent']['records'][0]['document']['scrum']['category'] == 'doing'
            print('PASS: shared Scrum list restore commits its revision and history together')
        finally:
            for proc in (app, ferret):
                if proc is not None and proc.poll() is None:
                    proc.terminate()
                    try:
                        proc.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        proc.kill()
            app_log.seek(0)
            log = app_log.read()
            if 'exception' in log.lower():
                print(log[-2000:])


if __name__ == '__main__':
    sys.exit(main())
