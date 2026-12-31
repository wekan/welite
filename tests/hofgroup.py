"""Hall of Fame regressions requiring live FerretDB collections."""
import json
import sqlite3

from hofrule import rule_buttons, rule_destinations, rule_links
from hofpos import position_history
from hoflock import LIST_LOCKS
from hoftmpl import shared_templates
from wire import DateMs, Long, Regex, encode


def group_grants(client, database, start, request):
    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
    users = [
        dict(_id='former', username='former', services=dict(password=password)),
        dict(_id='retained', username='retained', teams=[dict(teamId='green')], orgs=[dict(orgId='red')]),
        dict(_id='admin', username='admin'),
        dict(_id='typed', username='typed', teams=[dict(teamId=Regex('green', ''))]),
    ]
    ordinary = dict(userId='former', isActive=True, isReadOnly=True, grantedBy=['team:left', 'org:left'])
    admin = dict(userId='admin', isActive=True, isAdmin=True, grantedBy=['org:left'])
    other = dict(userId='retained', isActive=True,
                 grantedBy=['team:left', 'org:red', 'future:source', 'team:green', 'org:left'])
    typed = dict(userId='typed', isActive=True, grantedBy=['team:green'])
    legacy = dict(userId='retained', isActive=True, grantedBy=['org:left', Regex('team:old', 'i'), True, None])
    lookalike = dict(userId=Regex('former', ''), isActive=True, grantedBy=['org:left'])
    unknown = dict(userId='missing', isActive=True, grantedBy=['team:left'])
    direct = dict(userId='former', isActive=True, isReadOnly=True)
    metadata = dict(when=DateMs(123456789), count=Long(9007199254740993), tag=Regex('value', 'i'))
    def board(key, members):
        return dict(_id=key, title=key, permission='private', type='board', members=members, extra=metadata)

    before = [board('old', [ordinary, admin, other, unknown, typed]), board('direct', [direct]),
              board('unresolved', [unknown]), board('second', [ordinary, legacy, lookalike])]
    revoked = dict(ordinary, isActive=False, grantedBy=[])
    expected = [board('old', [revoked, dict(userId='admin', isActive=True, isAdmin=True),
                              dict(other, grantedBy=['org:red', 'future:source', 'team:green']), unknown,
                              dict(typed, isActive=False, grantedBy=[])]),
                before[1], before[2], board('second', [revoked, dict(legacy, grantedBy=legacy['grantedBy'][1:]), lookalike])]
    for name, docs in [('users', users), ('boards', before)]:
        result = client.command({'insert': name, 'documents': docs})
        assert result['n'] == len(docs) and not result.get('writeErrors'), result

    def check_docs(boards):
        for doc in boards:
            actual, = client.find('boards', doc['_id'])
            assert encode(actual) == encode(doc), (actual, doc)

    def launch(expected_status):
        server = start('1')
        try:
            status, _, body = request('GET', '/sign-in')
            assert status == expected_status, (status, body[:160])
            if status == 200:
                status, _, body = request('POST', '/users/login', dict(username='former', password='test-password'))
                assert status == 200, (status, body[:160])
                token = json.loads(body)['token']
                assert request('GET', '/api/boards/old', token=token)[0] == 403
                assert request('GET', '/api/boards/direct', token=token)[0] == 200
        finally:
            server.terminate()
            server.wait(timeout=10)

    with sqlite3.connect(database) as db:
        table, = db.execute("SELECT table_name FROM _ferretdb_collections WHERE name='boards'").fetchone()
        table = '"' + table.replace('"', '""') + '"'
        db.execute('CREATE TABLE grant_updates(n INTEGER)')
        db.execute('CREATE TRIGGER reject_second AFTER UPDATE ON '+table+' BEGIN '
                   'INSERT INTO grant_updates VALUES(1); '
                   "SELECT CASE WHEN (SELECT count(*) FROM grant_updates)=2 THEN raise(ABORT,'rollback') END; END")
    launch(404)
    check_docs(before)
    with sqlite3.connect(database) as db:
        assert not db.execute('SELECT * FROM grant_updates').fetchall()
        db.execute('DROP TRIGGER reject_second')
        db.execute('CREATE TRIGGER skip_write BEFORE UPDATE ON '+table+' BEGIN SELECT raise(IGNORE); END')
    launch(404)
    check_docs(before)
    with sqlite3.connect(database) as db:
        db.execute('DROP TRIGGER skip_write')
        db.execute('CREATE TRIGGER count_grants AFTER UPDATE ON '+table+
                   ' BEGIN INSERT INTO grant_updates VALUES(1); END')
    launch(200)
    check_docs(expected)
    with sqlite3.connect(database) as db:
        assert db.execute('SELECT count(*) FROM grant_updates').fetchone() == (2,)
        assert db.execute("DELETE FROM _wl_upgrades WHERE name='stale-group-grants'").rowcount == 1
    # Exercise the actual repair again, then the normal marked startup.
    for _ in range(2):
        launch(200)
        check_docs(expected)
        with sqlite3.connect(database) as db:
            assert db.execute('SELECT count(*) FROM grant_updates').fetchone() == (2,)
            assert db.execute("SELECT binding FROM _wl_upgrades WHERE name='stale-group-grants'").fetchone()


SHARED_CASES = {'GroupGrantBleed': group_grants, 'TemplatePointerBleed': shared_templates,
                'ListLockBleed': LIST_LOCKS, 'RuleLinkBleed': rule_links,
                'RuleButtonBleed': rule_buttons, 'RuleBleed': rule_destinations,
                'PositionHistoryBleed': position_history}
