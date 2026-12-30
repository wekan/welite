"""Exercise Scrum restore transactions through the local HTTP server."""
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import tempfile

import view


def run(request, auth, board, lane, list_id, card, database, cookie_value):
    user = json.loads(request('GET', '/api/user', headers=auth)[2])['_id']
    login = request('POST', '/sign-in', {'username': 'owner', 'password': 'test-password'})
    cookie = 'meteor_login_token=' + cookie_value(login[3], 'meteor_login_token')
    sprint = 'sprint'
    with sqlite3.connect(database) as db:
        db.execute('CREATE TABLE IF NOT EXISTS _wl_change_history(id TEXT PRIMARY KEY, boardId TEXT '
                   'NOT NULL,userId TEXT NOT NULL,integrityHash TEXT NOT NULL,document TEXT NOT NULL)')
        db.execute('CREATE TABLE IF NOT EXISTS _wl_scrum_sprints(id TEXT PRIMARY KEY, boardId TEXT, document TEXT)')
        db.execute('CREATE TABLE IF NOT EXISTS _wl_scrum_containers(kind TEXT,id TEXT,boardId TEXT,'
                   'document TEXT,PRIMARY KEY(kind,id,boardId))')

    def record(kind, key, **values):
        return dict(type=kind, id=key, document=dict(_id=key, boardId=board, **values))

    def saved():
        with sqlite3.connect(database) as db:
            return [db.execute(sql).fetchall() for sql in (
                'SELECT id,extra_json FROM cards', 'SELECT * FROM _wl_scrum_sprints',
                'SELECT * FROM _wl_scrum_containers', 'SELECT scrum_category FROM lists',
                'SELECT * FROM _wl_change_history', 'SELECT isActive FROM board_members')]

    def restore(code):
        status, _, reply, _ = request('POST', '/_methods/changeHistory.restore', ['source'],
                                      cookie=cookie, as_json=True)
        assert status == code, (status, reply)
        if code == 409:
            assert json.loads(reply)['error'] == 'history-conflict', reply
        else:
            assert json.loads(reply)['result']['restored'] == 1, reply

    def exercise(identity, before, after, table, batch=None):
        row = dict(boardId=board, cardId=card if identity == card else None, entityId=identity,
                   userId=user, group='scrum', entityType='scrum', listId=list_id if identity == list_id else None,
                   swimlaneId=None, changeType='edited', batchId=batch, createdAt=1700000000000,
                   previousContent=dict(records=before), newContent=dict(records=after),
                   previousHash=None, restoredFromId=None, restoredByUserId=None)
        raw = json.dumps(row, sort_keys=True, separators=(',', ':'))
        digest = hashlib.sha256(raw.encode()).hexdigest()
        row.update(_id='source', integrityHash=digest, undone=False, superseded=False, isCheckpoint=False)
        row['$s'] = view.schema(row)['$s']
        with sqlite3.connect(database) as db:
            db.execute('DELETE FROM _wl_change_history')
            db.execute('INSERT INTO _wl_change_history VALUES(?,?,?,?,?)',
                       ('source', board, user, digest, json.dumps(row)))
        extra = ('BEFORE UPDATE OF scrum_category ON lists BEGIN SELECT RAISE(IGNORE); END',) if identity == list_id else ()
        for trigger in extra + ('BEFORE INSERT ON _wl_change_history BEGIN SELECT RAISE(IGNORE); END',
                        'BEFORE UPDATE ON ' + table + ' BEGIN SELECT RAISE(IGNORE); END',
                        'AFTER INSERT ON _wl_change_history BEGIN DELETE FROM _wl_change_history WHERE id=NEW.id; END',
                        'AFTER INSERT ON _wl_change_history BEGIN UPDATE users SET isAdmin=0; '
                        'UPDATE board_members SET isActive=0,isAdmin=0; END'):
            original = saved()
            with sqlite3.connect(database) as db:
                db.execute('CREATE TRIGGER blocked ' + trigger)
            try:
                restore(409)
                assert saved() == original, trigger
            finally:
                with sqlite3.connect(database) as db:
                    db.execute('DROP TRIGGER blocked')
        restore(200)
        with sqlite3.connect(database) as db:
            [(doc,)] = db.execute("SELECT document FROM _wl_change_history WHERE id<>'source'")
            stored = json.loads(doc)
            assert stored['previousHash'] == digest and stored['restoredFromId'] == 'source'
            assert stored['changeType'] == 'restored'
            assert stored['newContent']['records'] == after, stored

    def put_card(meta):
        with sqlite3.connect(database) as db:
            db.execute('UPDATE cards SET extra_json=? WHERE id=?', (json.dumps(dict(scrum=meta)), card))

    def read_card():
        with sqlite3.connect(database) as db:
            return json.loads(db.execute('SELECT extra_json FROM cards WHERE id=?', (card,)).fetchone()[0])

    old = record('card', card, scrum=dict(issueType='task'))
    new = record('card', card, scrum=dict(issueType='bug'))
    put_card(old['document']['scrum'])
    exercise(card, [old], [new], 'cards')
    assert read_card()['scrum'] == new['document']['scrum']
    print('PASS: card Scrum metadata and history commit together')

    old_list = record('list', list_id, scrum=dict(category='todo'))
    new_list = record('list', list_id, scrum=dict(category='done'))
    with sqlite3.connect(database) as db:
        db.execute('INSERT INTO _wl_scrum_containers VALUES(?,?,?,?)',
                   ('list', list_id, board, json.dumps(old_list['document'])))
    exercise(list_id, [old_list], [new_list], '_wl_scrum_containers')
    with sqlite3.connect(database) as db:
        assert db.execute('SELECT scrum_category FROM lists WHERE id=?', (list_id,)).fetchone() == ('done',)
    print('PASS: list Scrum metadata and category roll back with history')

    planned = record('scrum-sprint', sprint, state='planned', name='Plan')
    renamed = record('scrum-sprint', sprint, state='planned', name='Updated')
    with sqlite3.connect(database) as db:
        db.execute('INSERT INTO _wl_scrum_sprints VALUES(?,?,?)',
                   (sprint, board, json.dumps(dict(planned['document'], revision=1))))
    exercise(sprint, [planned], [renamed], '_wl_scrum_sprints')
    with sqlite3.connect(database) as db:
        assert json.loads(db.execute('SELECT document FROM _wl_scrum_sprints').fetchone()[0])['name'] == 'Updated'
    print('PASS: sprint planning and restore history commit together')

    put_card(old['document']['scrum'])
    exercise(board, [old], [new], 'cards', 'batch')
    assert read_card()['scrum'] == new['document']['scrum']
    print('PASS: card-only Scrum batch rolls back and retries')

    active = record('scrum-sprint', sprint, state='active')
    closed = record('scrum-sprint', sprint, state='closed', closeSnapshot=dict(rowCount=1))
    enrolled = record('card', card, scrum=dict(sprintId=sprint))
    with sqlite3.connect(database) as db:
        db.execute('UPDATE _wl_scrum_sprints SET document=?', (json.dumps(dict(active['document'], revision=3)),))
    put_card(enrolled['document']['scrum'])
    exercise(board, [enrolled, active], [new, closed], 'cards')
    assert read_card()['scrum'] == new['document']['scrum']
    with sqlite3.connect(database) as db:
        assert json.loads(db.execute('SELECT document FROM _wl_scrum_sprints').fetchone()[0])['state'] == 'closed'
    print('PASS: sprint closure restores cards and sprint with history')


if __name__ == '__main__':
    view.main(run)
    for backend, flags in [('linked', []), ('cli', ['-dWLDB_CLI'])]:
        if os.environ.get('WELITE_VIEW_BACKEND', backend) != backend:
            continue
        with tempfile.TemporaryDirectory(prefix='scrumclose.', dir=os.environ.get('TMPDIR')) as tmp:
            out = Path(tmp)
            subprocess.run([view.FPC, *flags, '-B', '-Fu' + str(view.ROOT / 'src'), '-FU' + tmp,
                            '-FE' + tmp, str(view.ROOT / 'tests/scrumclose.lpr')], check=True)
            exe = out / ('scrumclose.exe' if os.name == 'nt' else 'scrumclose')
            subprocess.run([str(exe), str(out / 'test.db')], check=True)
