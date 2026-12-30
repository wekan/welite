"""Portable comment reactions on standalone SQLite through both issue adapters."""
import json
import sqlite3

import view


def run(request, auth, board, lane, list_id, card, database, cookie_value):
    def post(kind, data, mode):
        status, _, reply, _ = request('POST', '/api/boards/import/'+kind, dict(board=data, membersMode=mode),
                                      headers=auth, as_json=True)
        assert status == 200, (status, reply[:300])
        return json.loads(reply)['_id']

    def export(identity, kind, query=''):
        status, _, reply, _ = request('GET', '/api/boards/'+identity+'/export/'+kind+query, headers=auth)
        assert status == 200, (status, reply[:300])
        return json.loads(reply)

    people = ['Maya', 'Finn']
    reactions = [dict(emoji='❤️', authors=people), dict(name=':heart:', authors=['Finn']),
                 dict(emoji='👍', authors=['Finn']), dict(emoji='🇫🇮', authors=['Unknown'])]
    note = dict(body='Review', wekanCommentId='note', wekanReactions=reactions)
    issue = dict(key='CHECK-1', fields=dict(summary='Review', comment=dict(comments=[note])))
    identity = post('jira', dict(wekanTextFormat='markdown', issues=[issue]), 'placeholder')
    with sqlite3.connect(database) as db:
        rows = db.execute('SELECT r.code,u.username,u.loginDisabled FROM _wl_comment_reactions r '
                          'JOIN users u ON u.id=r.userId ORDER BY r.rowid').fetchall()
        assert rows == [('&#10084;', 'Maya', 1), ('&#10084;', 'Finn', 1), ('&#128077;', 'Finn', 1)], rows
        assert not db.execute("SELECT id FROM users WHERE username='Unknown'").fetchall()
        detail, = db.execute('SELECT detail FROM _wl_import_recovery WHERE boardId=?', (identity,)).fetchone()
        assert 'unsupported: 1, unmapped: 0' in detail, detail
    result = export(identity, 'openproject')
    package, = result['_embedded']['elements']
    activity, = package['_embedded']['activities']
    assert activity['wekanReactions'] == [dict(emoji='❤', authors=people), dict(emoji='👍', authors=['Finn'])]
    assert 'wekanReactions' not in json.dumps(export(identity, 'jira', '?fields=comments'))
    login = request('POST', '/sign-in', {'username': 'owner', 'password': 'test-password'})
    cookie = 'meteor_login_token='+cookie_value(login[3], 'meteor_login_token')

    def anonymize(enabled):
        args = [{'_id': 'local'}, {'$set': {'anonymizeExportUsers': enabled}}]
        status, _, reply, _ = request('POST', '/_methods//settings/update', args, cookie=cookie, as_json=True)
        assert status == 200, (status, reply)

    anonymize(True)
    try:
        for kind in ['jira', 'openproject']:
            private = json.dumps(export(identity, kind))
            assert all(value not in private for value in ['wekanReactions', 'Finn', 'Maya']), kind
    finally:
        anonymize(False)
    print('PASS: standalone Jira reactions preserve mapped authors in OpenProject and follow field selection')

    copied = post('openproject', result, 'me')
    exported = export(copied, 'jira')
    note, = exported['issues'][0]['fields']['comment']['comments']
    assert note['wekanReactions'] == [dict(emoji='❤', authors=['owner']), dict(emoji='👍', authors=['owner'])], note
    with sqlite3.connect(database) as db:
        db.execute('PRAGMA foreign_keys=ON')
        db.execute('DELETE FROM card_comments WHERE boardId=?', (copied,))
        assert db.execute('SELECT count(*) FROM _wl_comment_reactions').fetchone() == (3,)
    print('PASS: explicit me mapping merges authors and comment deletion removes only its reactions')


if __name__ == '__main__':
    view.main(run)
