"""Account state and session lifetime through the People and REST interfaces."""
import json
import sqlite3


def inactive(api, board, lane, lists, card, users):
    credentials = dict(username='inactive_user', password='Account-pass-21')
    args = ['Inactive User', credentials['username'], 'IU', credentials['password'],
            'false', 'true', 'inactive@example.invalid', [], [], []]
    api.method('worker', 'setCreateUser', args, 403)
    with sqlite3.connect(api.db) as db:
        db.execute("CREATE TRIGGER wrong_status AFTER INSERT ON users WHEN NEW.username='inactive_user' "
                   "BEGIN UPDATE users SET loginDisabled=0 WHERE id=NEW.id; END")
    try:
        api.method('owner', 'setCreateUser', args, 500)
        with sqlite3.connect(api.db) as db:
            assert not db.execute("SELECT id FROM users WHERE username='inactive_user'").fetchall()
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER wrong_status')
    target = api.method('owner', 'setCreateUser', args, 200)['result']
    endpoint = '/api/users/'+target
    people = '/admin/people/'+target

    def state():
        with sqlite3.connect(api.db) as db:
            return db.execute('SELECT loginDisabled,(SELECT COUNT(*) FROM login_tokens WHERE userId=?) '
                              'FROM users WHERE id=?', (target, target)).fetchone()

    def login(expected):
        status, _, data, _ = api.request('POST', '/users/login', credentials)
        assert status == expected, status
        return json.loads(data)

    def toggle(disabled, error=False):
        status, headers, _, _ = api.request('POST', people, dict(loginDisabled=str(disabled).lower()),
                                           cookie=api.session('owner'))
        assert status == 303 and ('?error=' in headers['Location']) == error, (status, headers['Location'])

    def sessions():
        token = login(200)['token']
        status, _, _, cookies = api.request('POST', '/sign-in', credentials)
        assert status == 302, status
        cookie = next(c.split(';', 1)[0] for c in cookies if c.startswith('meteor_login_token='))
        return {'Authorization': 'Bearer '+token}, cookie

    def check(pair, expected):
        bearer, cookie = pair
        assert api.request('GET', '/api/user', headers=bearer)[0] == expected
        assert api.request('POST', '/_methods/currentBoardTemplates', [], as_json=True, cookie=cookie)[0] == expected

    assert state() == (1, 0)
    assert 'token' not in login(401)
    with sqlite3.connect(api.db) as db:
        db.execute('CREATE TRIGGER skip_status BEFORE UPDATE OF loginDisabled ON users BEGIN SELECT RAISE(IGNORE); END')
    try:
        toggle(False, error=True)
        assert state() == (1, 0)
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER skip_status')
    toggle(False)
    pair = sessions()
    check(pair, 200)
    before = state()
    assert before[0] == 0 and before[1] >= 2
    # A skipped token deletion must roll the entire account change back.
    with sqlite3.connect(api.db) as db:
        db.execute('CREATE TRIGGER keep_sessions BEFORE DELETE ON login_tokens BEGIN SELECT RAISE(IGNORE); END')
    try:
        toggle(True, error=True)
        assert state() == before
        api('owner', 'PUT', endpoint, 500, action='disableLogin')
        assert state() == before
    finally:
        with sqlite3.connect(api.db) as db:
            db.execute('DROP TRIGGER keep_sessions')
    check(pair, 200)
    toggle(True)
    assert state() == (1, 0)
    assert 'token' not in login(401)
    check(pair, 401)
    api('owner', 'PUT', endpoint, action='enableLogin')
    check(pair, 401)
    fresh = {'Authorization': 'Bearer '+login(200)['token']}
    assert api.request('GET', '/api/user', headers=fresh)[0] == 200
    api('owner', 'PUT', endpoint, action='disableLogin')
    assert state() == (1, 0)
    toggle(False)
    assert state() == (0, 0)
    assert api.request('GET', '/api/user', headers=fresh)[0] == 401
