"""The HTML4 and HTML5 views on one backend (src/wlview.pas, src/wlh5.pas).

A modern browser gets the HTML5 view - Weddy's markup, which is WeKan's - and a
retro or unknown one the HTML4 view. ?ui=html4|html5 switches and is kept in
the welite-ui cookie. The HTML5 view signs in with WeKan's meteor_login_token
cookie. Linked and CLI SQLite.
"""
import html
import hashlib
import ctypes
import base64
import http.client
import io
import json
import os
import re
import shutil
import socket
import sqlite3
import struct
import subprocess
import sys
import tempfile
import time
import zlib
import zipfile
from contextlib import closing
from pathlib import Path
from urllib.parse import unquote, urlencode

from pdffixture import image_only_pdf, sample_pdf

ROOT = Path(__file__).resolve().parents[1]
FPC = os.environ.get('FPC', 'fpc')

CHROME = 'Mozilla/5.0 (X11; Linux aarch64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36'
HEADLESS = 'Mozilla/5.0 (X11; Linux aarch64) AppleWebKit/537.36 (KHTML, like Gecko) HeadlessChrome/140.0.7339.16 Safari/537.36'
FIREFOX = 'Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0'
SAFARI = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15'
IBROWSE = 'IBrowse/3.0 (Amiga; MorphOS 3.19; Build 30.8 68K)'
NETSURF = 'Mozilla/5.0 (X11; Linux) NetSurf/3.11'
DILLO = 'Dillo/3.0.5'
OLD_CHROME = 'Mozilla/5.0 (Windows NT 6.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/49.0.2623.112 Safari/537.36'
IE = 'Mozilla/5.0 (Windows NT 6.1; Trident/7.0; rv:11.0) like Gecko'


def schema(value):
    if isinstance(value, dict):
        return {'t': 'object', '$s': {'$k': list(value), 'p': {k: schema(v) for k, v in value.items()}}}
    if isinstance(value, list):
        return {'t': 'array', 'i': [schema(v) for v in value]}
    return {'t': {type(None): 'null', bool: 'bool', int: 'long', float: 'double', str: 'string'}[type(value)]}


def load_test_webp(server=None):
    webp = None
    if sys.platform.startswith(('linux', 'freebsd')):
        webp_libraries = ('libwebp.so.7',)
    elif sys.platform.startswith('openbsd'):
        webp_libraries = ('libwebp.so', '/usr/local/lib/libwebp.so')
    elif sys.platform.startswith('netbsd'):
        webp_libraries = ('libwebp.so.7', '/usr/pkg/lib/libwebp.so.7')
    elif sys.platform == 'darwin':
        webp_libraries = ('libwebp.7.dylib', '/opt/homebrew/opt/webp/lib/libwebp.7.dylib',
                          '/usr/local/opt/webp/lib/libwebp.7.dylib')
    elif sys.platform == 'win32' and server is not None:
        dll_source = os.environ.get('WELITE_TEST_WEBP_DLL')
        # Load the source DLL in Python so Windows can delete the staged copy
        # after the server exits.
        webp_libraries = (str(Path(dll_source).resolve()),) if dll_source else ()
    else:
        webp_libraries = ()
    for library in webp_libraries:
        try:
            webp = ctypes.CDLL(library)
        except OSError:
            continue
        if not all(hasattr(webp, symbol) for symbol in
                   ('WebPGetInfo', 'WebPDecodeRGBAInto', 'WebPEncodeRGBA', 'WebPFree')):
            webp = None
        break
    return webp


def has_test_gif():
    if sys.platform.startswith('linux'):
        libraries = ('libgif.so.7',)
    elif sys.platform == 'darwin':
        libraries = ('libgif.7.dylib', '/opt/homebrew/opt/giflib/lib/libgif.7.dylib',
                     '/usr/local/opt/giflib/lib/libgif.7.dylib')
    else:
        return False
    for library in libraries:
        try:
            gif = ctypes.CDLL(library)
        except OSError:
            continue
        return hasattr(gif, 'DGifGetExtensionNext')
    return False


def has_test_tiff():
    if sys.platform.startswith('linux'):
        libraries = ('libtiff.so.6',)
    elif sys.platform == 'darwin':
        libraries = ('libtiff.6.dylib', '/opt/homebrew/opt/libtiff/lib/libtiff.6.dylib',
                     '/usr/local/opt/libtiff/lib/libtiff.6.dylib')
    else:
        return False
    for library in libraries:
        try:
            tiff = ctypes.CDLL(library)
        except OSError:
            continue
        return hasattr(tiff, 'TIFFOpenOptionsSetMaxCumulatedMemAlloc')
    return False


def make_tiff(pixels, compression):
    tags = [
        (256, 4, 1), (257, 4, 1), (258, 3, 8), (259, 3, compression),
        (262, 3, 1), (273, 4, 122), (277, 3, 1), (278, 4, 1), (279, 4, len(pixels)),
    ]
    return (b'II' + struct.pack('<HIH', 42, 8, len(tags))
            + b''.join(struct.pack('<HHII', tag, kind, 1, value) for tag, kind, value in tags)
            + bytes(4) + pixels)


def free_port():
    s = socket.socket()
    s.bind(('127.0.0.1', 0))
    p = s.getsockname()[1]
    s.close()
    return p


def pure_checks(tmp):
    src = tmp / 'vwcheck.lpr'
    modern = [CHROME, HEADLESS, FIREFOX, SAFARI,
              'Chrome/90.0', 'Firefox/90.0', 'Version/14.0 Safari/605.1.15']
    retro = [IBROWSE, NETSURF, DILLO, OLD_CHROME, IE, 'Welite-test', '',
             'Chrome/89.0 Safari/537.36', 'Firefox/89.0', 'Version/13.1 Safari/605.1.15',
             'Firefox/140.0 Goanna/6.0 PaleMoon/33.0']
    agents = modern + retro
    lines = ['program vwcheck;', '{$mode objfpc}{$H+}', 'uses SysUtils, wlview;', 'begin']
    for agent in agents:
        lines.append("  WriteLn(ViewName(DefaultView('%s')));" % agent.replace("'", "''"))
    lines += [
        "  WriteLn(ViewSwitchUrl('/b/x/y?view=all', wvHtml5));",
        "  WriteLn(ViewSwitchUrl('/b/x/y?ui=html4&a=1', wvHtml5));",
        "  WriteLn(ViewSwitchUrl('', wvHtml4));",
        "  WriteLn(ViewSwitchUrl('//evil.example/x', wvHtml4));",
        "  WriteLn(ViewSwitchUrl('http://evil.example/', wvHtml4));",
        'end.']
    src.write_text('\n'.join(lines) + '\n')
    build = tmp / 'vw-build'
    build.mkdir(exist_ok=True)
    result = subprocess.run([FPC, '-B', '-Fu' + str(ROOT / 'src'), '-FU' + str(build), '-FE' + str(build), str(src)],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    assert result.returncode == 0, result.stdout
    checker = build / ('vwcheck.exe' if sys.platform == 'win32' else 'vwcheck')
    out = subprocess.run([str(checker)], capture_output=True, text=True, check=True).stdout.splitlines()
    assert out[:len(agents)] == ['html5'] * len(modern) + ['html4'] * len(retro), out
    assert out[len(agents):] == [
        '/b/x/y?view=all&ui=html5',
        '/b/x/y?a=1&ui=html5',            # one ui=, the new one
        '/?ui=html4',
        '/?ui=html4',                     # negative: never another host
        '/?ui=html4',
    ], out
    print('PASS: view choice and toggle URL')
    # Negative, the whole source: LiveAttachmentSQL names the attachments
    # table unaliased and aliases its own as a, so no query that uses it may
    # alias attachments (in a shared store every such query failed).
    import re as _re
    for pas in sorted((ROOT / 'src').glob('*.pas')):
        text = pas.read_text(encoding='utf-8', errors='replace')
        for m in _re.finditer(r'LiveAttachmentSQL\(', text):
            before = text[max(0, m.start() - 600):m.start()]
            stmt = before[before.rfind(';') + 1:]
            # FROM or JOIN attachments a ... - the WHERE form and the JOIN form both.
            assert not _re.search(r'\b(?:FROM|JOIN)\s+attachments\s+(?:AS\s+)?(?!WHERE\b|JOIN\b|ON\b|LEFT\b|INNER\b)[a-z]\w*',
                                  stmt, _re.I), (pas.name, stmt[-200:])
    print('PASS: no aliased attachments beside LiveAttachmentSQL')
    # Negative: the server is linked without a widestring manager, so a
    # WideString case or compare function fails at run time on every page.
    for pas in sorted((ROOT / 'src').glob('*.pas')):
        text = pas.read_text(encoding='utf-8', errors='replace')
        bad = _re.findall(r'\b(?:Wide(?:Upper|Lower)Case|WideCompare(?:Str|Text)|WideSameText|UnicodeUpperCase|UnicodeLowerCase)\s*\(', text)
        assert not bad, (pas.name, bad)
    print('PASS: no widestring manager needed')
    # Negative: a transaction is one Exec. The CLI backend runs each Exec as
    # its own sqlite3 process, so a BEGIN in an Exec of its own commits nothing
    # it was meant to guard.
    for pas in sorted((ROOT / 'src').glob('*.pas')):
        text = pas.read_text(encoding='utf-8', errors='replace')
        # Only the linked shared-store API may hold a write across calls.
        if pas.name == 'wldb.pas':
            start = text.index('function TWLDb.BeginSharedWrite:')
            end = text.index('function TWLDb.BeginRead:', start)
            assert text[start:end].count('{$IFNDEF WLDB_CLI}') == 3
            text = text[:start] + text[end:]
        bad = _re.findall(r"Exec\('(?:BEGIN(?: IMMEDIATE)?|COMMIT);?'\)", text)
        assert not bad, (pas.name, bad)
    print('PASS: CLI transactions use one Exec')


def http_checks(server, tmp, backend, suite=None):
    data = tmp / ('data-' + backend)
    # All requests use localhost. Avoid walking directories the server may remove.
    database_paths = (data / 'local/files/db/wekan.db',)
    listen = free_port()
    env = dict(os.environ, WELITE_DATA=str(data), WELITE_SHARED='0', WELITE_PORT=str(listen),
               WELITE_SCHEMA=str(ROOT / 'src/schema.sql'), WELITE_DESIGNER=str(ROOT / 'src/designer.sql'),
               WELITE_I18N=str(ROOT / 'i18n'), WELITE_PUBLIC=str(ROOT / 'public'),
               # WeKan's password policy from the environment, enforced.
               PASSWORD_MIN_LENGTH='9', PASSWORD_MIN_LENGTH_ENFORCE='true')
    for variable in ['REQUIRE_2FA', 'LDAP_ENABLE', 'WELITE_ENTROPY_FILE', 'WELITE_ARGON_SECRET_FILE', 'WELITE_SHORT_NAMES']:
        env.pop(variable, None)
    pdf_only = os.environ.get('WELITE_VIEW_PDF_ONLY') == '1'
    pdf_form_feed = pdf_only and os.name == 'posix' and os.environ.get('WELITE_VIEW_PDF_FORM_FEED') == '1'
    pdfkit_only = pdf_only and sys.platform == 'darwin' and os.environ.get('WELITE_VIEW_PDFKIT_ONLY') == '1'
    if pdf_form_feed and pdfkit_only:
        raise ValueError('Select either the form-feed fixture or PDFKit')
    if pdfkit_only:
        tools_dir = tmp / ('pdfkit-tools-' + backend)
        tools_dir.mkdir()
        sqlite_tool = shutil.which('sqlite3')
        if sqlite_tool:
            (tools_dir / 'sqlite3').symlink_to(Path(sqlite_tool).resolve())
        env['PATH'] = str(tools_dir)
    if pdf_form_feed:
        tools_dir = tmp / ('pdf-tools-' + backend)
        tools_dir.mkdir()
        preferred = tools_dir / 'pdftotext'
        preferred.write_text("#!/bin/sh\nprintf '\\302\\240\\343\\200\\200\\n'\n")
        preferred.chmod(0o700)
        extractor = tools_dir / 'mutool'
        extractor.write_text(
            "#!/bin/sh\n"
            "if /usr/bin/grep -aq 'Second page zircon' \"$5\"; then\n"
            "  printf 'PDF indexed quartz\\fSecond page zircon café\\n'\n"
            "fi\n"
        )
        extractor.chmod(0o700)
        env['PATH'] = str(tools_dir) + os.pathsep + env.get('PATH', '')
    log = (tmp / ('server-' + backend + '.log')).open('w+')
    proc = subprocess.Popen([str(server)], cwd=tmp, env=env, stdout=log, stderr=log)

    def request(method, path, data=None, agent=CHROME, cookie=None, headers=None, as_json=False):
        conn = http.client.HTTPConnection('127.0.0.1', listen, timeout=20)
        h = {'Host': 'localhost', 'User-Agent': agent}
        if cookie:
            h['Cookie'] = cookie
        h.update(headers or {})
        body = None
        if isinstance(data, bytes):
            body = data
        elif data is not None:
            if as_json:
                h['Content-Type'] = 'application/json'
                body = json.dumps(data)
            else:
                h['Content-Type'] = 'application/x-www-form-urlencoded'
                body = urlencode(data)
        conn.request(method, path, body, h)
        resp = conn.getresponse()
        cookies = [v for k, v in resp.getheaders() if k.lower() == 'set-cookie']
        result = resp.status, dict(resp.getheaders()), resp.read(), cookies
        conn.close()
        return result

    def cookie_value(cookies, name):
        for c in cookies:
            m = re.match(r'\s*%s=([^;]*)' % re.escape(name), c)
            if m:
                return m.group(1)
        return None

    try:
        for _ in range(200):
            try:
                request('GET', '/sign-in', agent='Welite-test')
                break
            except (OSError, http.client.HTTPException):
                if proc.poll() is not None:
                    log.seek(0)
                    raise AssertionError(log.read())
                time.sleep(.05)
        # Accounts and a board, through the HTML4 view and the REST API.
        for name in ['owner', 'stranger', 'commenter', 'silent', 'worker']:
            status, _, _, _ = request('POST', '/sign-up', {'username': name, 'password': 'test-password',
                                                          'confirm': 'test-password'}, agent='Welite-test')
            assert status == 200
        status, _, body, _ = request('POST', '/users/login', {'username': 'owner', 'password': 'test-password'})
        login = json.loads(body)
        auth = {'Authorization': 'Bearer ' + login['token']}
        board = json.loads(request('POST', '/api/boards', {'title': 'View Board', 'owner': login['id']},
                                   headers=auth, as_json=True)[2])
        board_id, lane = board['_id'], board['defaultSwimlaneId']
        list_id = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'Todo'},
                                     headers=auth, as_json=True)[2])['_id']
        card_id = json.loads(request('POST', '/api/boards/%s/lists/%s/cards' % (board_id, list_id),
                                     {'title': 'View Card', 'description': 'The card <b>text</b>',
                                      'authorId': login['id'], 'swimlaneId': lane},
                                     headers=auth, as_json=True)[2])['_id']
        if suite is not None:
            request.port = listen
            return suite(request, auth, board_id, lane, list_id, card_id, database_paths[0], cookie_value)
        route = '/b/%s/view-board' % board_id

        # The User-Agent chooses: Chromium gets WeKan's sign-in form, IBrowse
        # and an unknown agent the HTML4 one.
        status, _, page, _ = request('GET', '/sign-in')
        assert status == 200 and page.startswith(b'<!DOCTYPE html>') and b'id="at-pwd-form"' in page
        assert b'href="/static/wekan.css"' in page and b'js-html-view-toggle' in page
        assert b'href="/sign-in?ui=html4"' in page, 'the toggle goes to the same page in HTML4'
        for agent in [IBROWSE, 'Welite-test']:
            status, _, page, _ = request('GET', '/sign-in', agent=agent)
            assert status == 200 and b'HTML 3.2' in page and b'id="at-pwd-form"' not in page, agent
            assert b'href="/sign-in?ui=html5"' in page, 'the HTML4 toggle'
        # Weddy's static files, under 8.3 names.
        for name in ['wekan.css', 'weddy.js', 'unpoly.js', 'unpoly.css', 'interact.js', 'welite.css', 'welite.js']:
            status, _, body, _ = request('GET', '/static/' + name)
            assert status == 200 and len(body) > 200, name

        # Signed out, the HTML5 view sends to its sign-in page.
        status, headers, _, _ = request('GET', '/')
        assert status == 302 and headers['Location'] == '/sign-in'
        # Signing in in the HTML5 view keeps the session in WeKan's cookie.
        status, headers, _, cookies = request('POST', '/sign-in', {'username': 'owner', 'password': 'test-password'})
        assert status == 302 and headers['Location'] == '/', status
        token = cookie_value(cookies, 'meteor_login_token')
        assert token and any('HttpOnly' in c for c in cookies), cookies
        owner = 'meteor_login_token=' + token

        card_path = '/b/%s/cards/%s' % (board_id, card_id)

        def search_cards(term, cookie=owner):
            url = '/b/%s/search/matches?%s' % (board_id, urlencode({'q': term}))
            status, _, body, _ = request('GET', url, cookie=cookie)
            return status, json.loads(body)

        def upload(name, mime, content, cookie):
            boundary = 'welitetestboundary'
            body = ('--%s\r\nContent-Disposition: form-data; name="file"; filename="%s"\r\nContent-Type: %s\r\n\r\n'
                    % (boundary, name, mime)).encode() + content + ('\r\n--%s--\r\n' % boundary).encode()
            return request('POST', card_path + '/attachments', body, cookie=cookie,
                           headers={'Content-Type': 'multipart/form-data; boundary=' + boundary})

        def check_pdf_search():
            previous = set(re.findall(rb'data-attachment="([^"]+)"',
                                      request('GET', route + '/' + card_id, cookie=owner)[2]))
            pdf_bytes = sample_pdf(b'PDF indexed quartz', rb'Second page zircon caf\351', win_ansi=True)
            pdf_matches = [card_id] if pdf_form_feed or sys.platform == 'darwin' or shutil.which('pdftotext') or shutil.which('mutool') else []
            for mime, payload, expected in [
                ('application/pdf', pdf_bytes, pdf_matches),
                ('application/octet-stream', pdf_bytes, pdf_matches),
                ('application/octet-stream', sample_pdf(
                    b'PDF indexed quartz', rb'Second page zircon caf\351',
                    win_ansi=True, preamble=b' ' * 128 + b'\n',
                ), pdf_matches),
                ('application/pdf', sample_pdf(
                    b'PDF indexed quartz', rb'\240\240', rb'Second page zircon caf\351', win_ansi=True,
                ), pdf_matches),
                ('application/pdf', sample_pdf(b''), []),
                ('application/pdf', image_only_pdf(), []),
                ('application/pdf', b'PDF indexed quartz on a non-PDF upload', []),
                ('application/pdf', b'%PDF-1.4\nPDF indexed quartz', []),
            ]:
                status, _, page, _ = upload('document.pdf', mime, payload, owner)
                assert status == 200
                pdf_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - previous
                terms = ('pdf indexed quartz', 'second page zircon', 'café', 'quartz second')
                for term in terms:
                    status, matches = search_cards(term)
                    assert status == 200 and [match['id'] for match in matches] == expected, (term, matches)
                assert request('GET', '/cdn/storage/attachments/' + pdf_id.decode(), cookie=owner)[2] == payload
                assert request('POST', '%s/attachments/%s/delete' % (card_path, pdf_id.decode()), {}, cookie=owner)[0] == 200
                for term in terms:
                    assert search_cards(term) == (200, [])
            print(f'PASS: PDF search indexing, original download, and deletion ({backend} SQLite)')

        if pdf_only:
            check_pdf_search()
            return

        risk_db = data / 'local/files/db/wekan.db'
        with sqlite3.connect(risk_db) as conn:
            dates = conn.execute('SELECT dueAt,dueComplete FROM cards WHERE id=?', (card_id,)).fetchone()
            settings = conn.execute('SELECT settings_json FROM boards WHERE id=?', (board_id,)).fetchone()
            conn.execute("UPDATE cards SET dueAt='2000-01-01T12:00:00.000Z' WHERE id=?", (card_id,))
            conn.execute("INSERT INTO lists(id,boardId,swimlaneId,title,sort,createdAt) "
                         "SELECT 'riskLaterList',boardId,swimlaneId,'Later',sort+1,createdAt FROM lists WHERE id=?", (list_id,))
            for move in ('riskBack1', 'riskBack2'):
                conn.execute("INSERT INTO activities(id,activityType,boardId,cardId,listId,createdAt,data_json) "
                             "VALUES(?,'moveCard',?,?,?,'2026-01-02T00:00:00Z',json_object('oldListId','riskLaterList'))",
                             (move, board_id, card_id, list_id))
        try:
            details_path = route + '/' + card_id
            details = request('GET', details_path, cookie=owner)[2]
            assert b'js-card-at-risk' in details and b'moved back 2 times' in details
            assert b'js-minicard-at-risk" role="img" aria-label="At risk: overdue" title="overdue"' in request('GET', route, cookie=owner)[2]
            with sqlite3.connect(risk_db) as conn:
                conn.execute('UPDATE cards SET dueComplete=1 WHERE id=?', (card_id,))
            assert b'js-minicard-at-risk' not in request('GET', route, cookie=owner)[2]
            with sqlite3.connect(risk_db) as conn:
                conn.execute('UPDATE cards SET dueComplete=0 WHERE id=?', (card_id,))
                conn.execute("UPDATE boards SET settings_json=json_set(COALESCE(settings_json,'{}'),"
                             "'$.allowsAtRiskOnMinicard',json('false')) WHERE id=?", (board_id,))
            assert b'js-minicard-at-risk' not in request('GET', route, cookie=owner)[2]
            assert b'js-card-at-risk' in request('GET', details_path, cookie=owner)[2]
            with sqlite3.connect(risk_db) as conn:
                conn.execute("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsAtRiskOnCard',json('false')) WHERE id=?", (board_id,))
            assert b'js-card-at-risk' not in request('GET', details_path, cookie=owner)[2]
        finally:
            with sqlite3.connect(risk_db) as conn:
                conn.execute("DELETE FROM activities WHERE id IN ('riskBack1','riskBack2')")
                conn.execute("DELETE FROM lists WHERE id='riskLaterList'")
                conn.execute('UPDATE cards SET dueAt=?,dueComplete=? WHERE id=?', (*dates, card_id))
                conn.execute('UPDATE boards SET settings_json=? WHERE id=?', (*settings, board_id))
        print('PASS: At Risk minicard (%s SQLite)' % backend)

        forecast_db = data / 'local/files/db/wekan.db'
        restricted_id = None
        with sqlite3.connect(forecast_db) as conn:
            start_at, = conn.execute('SELECT startAt FROM cards WHERE id=?', (card_id,)).fetchone()
            forecast_settings, = conn.execute('SELECT settings_json FROM boards WHERE id=?', (board_id,)).fetchone()
            for days in range(1, 6):
                conn.execute(
                    "INSERT INTO cards(id,boardId,listId,swimlaneId,title,userId,archived,archivedAt,"
                    "createdAt,modifiedAt,dateLastActivity) SELECT ?,boardId,listId,swimlaneId,"
                    "'Forecast sample',userId,1,strftime('%Y-%m-%dT%H:%M:%fZ','now'),"
                    "strftime('%Y-%m-%dT%H:%M:%fZ','now',?),modifiedAt,dateLastActivity FROM cards WHERE id=?",
                    ('forecastSample' + str(days), '-%d days' % days, card_id))
            conn.execute("UPDATE cards SET startAt=strftime('%Y-%m-%dT%H:%M:%fZ','now','-1 hour') WHERE id=?", (card_id,))
        try:
            assert b'js-minicard-forecast' not in request('GET', route, cookie=owner)[2]
            details = request('GET', route + '/' + card_id, cookie=owner)[2]
            assert b'js-card-forecast' in details and b'card-details-forecast-text">50 % by ' in details
            with sqlite3.connect(forecast_db) as conn:
                conn.execute("UPDATE boards SET settings_json=json_set(COALESCE(settings_json,'{}'),"
                             "'$.allowsForecastOnCard',json('false')) WHERE id=?", (board_id,))
            assert b'js-card-forecast' not in request('GET', route + '/' + card_id, cookie=owner)[2]
            with sqlite3.connect(forecast_db) as conn:
                conn.execute("UPDATE boards SET settings_json=json_remove(settings_json,'$.allowsForecastOnCard') WHERE id=?", (board_id,))
            with sqlite3.connect(forecast_db) as conn:
                conn.execute("UPDATE boards SET settings_json=json_set(COALESCE(settings_json,'{}'),"
                             "'$.allowsForecastOnMinicard',json('true')) WHERE id=?", (board_id,))
            assert b'js-minicard-forecast" role="img" aria-label="50 % by ' in request('GET', route, cookie=owner)[2]
            status, _, _, restricted_cookies = request('POST', '/sign-in', {'username': 'stranger', 'password': 'test-password'})
            assert status == 302
            restricted = 'meteor_login_token=' + cookie_value(restricted_cookies, 'meteor_login_token')
            with sqlite3.connect(forecast_db) as conn:
                restricted_id, = conn.execute("SELECT id FROM users WHERE username='stranger'").fetchone()
                conn.execute('INSERT INTO board_members(boardId,userId,isReadAssignedOnly) VALUES(?,?,1)', (board_id, restricted_id))
                conn.execute('INSERT INTO card_assignees(cardId,userId) VALUES(?,?)', (card_id, restricted_id))
            status, _, restricted_page, _ = request('GET', route, cookie=restricted)
            assert status == 200 and b'View Card' in restricted_page and b'js-minicard-forecast' not in restricted_page
            with sqlite3.connect(forecast_db) as conn:
                conn.execute("DELETE FROM cards WHERE id='forecastSample5'")
            assert b'js-minicard-forecast' not in request('GET', route, cookie=owner)[2]
            details = request('GET', route + '/' + card_id, cookie=owner)[2]
            assert b'js-card-forecast' in details and b'Not enough finished cards to forecast' in details
        finally:
            with sqlite3.connect(forecast_db) as conn:
                if restricted_id is not None:
                    conn.execute('DELETE FROM card_assignees WHERE cardId=? AND userId=?', (card_id, restricted_id))
                    conn.execute('DELETE FROM board_members WHERE boardId=? AND userId=?', (board_id, restricted_id))
                conn.execute("DELETE FROM cards WHERE id LIKE 'forecastSample%'")
                conn.execute('UPDATE cards SET startAt=? WHERE id=?', (start_at, card_id))
                conn.execute('UPDATE boards SET settings_json=? WHERE id=?', (forecast_settings, board_id))
        print('PASS: Forecast minicard (%s SQLite)' % backend)

        checkbox_route = '/b/%s/cards/%s' % (board_id, card_id)
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Checkbox <status>', 'type': 'checkbox', 'card': card_id}, cookie=owner)[0] == 200
        details = request('GET', route + '/' + card_id, cookie=owner)[2]
        checkbox_id = re.search(rb'/custom-fields/([^/"]+)/toggle"', details).group(1).decode()
        def set_checkbox_minicard(visible):
            return request('POST', '/_methods//boards/update',
                           [{'_id': board_id}, {'$set': {'allowsCustomFieldsOnMinicard': visible}}],
                           cookie=owner, as_json=True)[0]
        checkbox_field_route = checkbox_route + '/custom-fields/' + checkbox_id
        try:
            assert request('POST', checkbox_field_route + '/toggle', {}, cookie=owner)[0] == 200
            assert set_checkbox_minicard(True) == 200
            assert b'minicard-custom-field-checkbox-icon' not in request('GET', route, cookie=owner)[2]
            for state, icon, caption in ((True, b'fa-check-circle minicard-custom-field-checkbox-true', b'Yes'),
                                         (False, b'fa-times-circle minicard-custom-field-checkbox-false', b'No')):
                status, _, reply, _ = request('POST', '/_methods/setCardCustomFieldCheckbox',
                                              [card_id, checkbox_id, state], cookie=owner, as_json=True)
                assert status == 200, (status, reply)
                page = request('GET', route, cookie=owner)[2]
                assert icon + b'" role="img" aria-label="Checkbox &lt;status&gt;: ' + caption + b'"' in page, page[-1500:]
            assert set_checkbox_minicard(False) == 200
            assert b'minicard-custom-field-checkbox-icon' not in request('GET', route, cookie=owner)[2]
        finally:
            set_checkbox_minicard(False)
            request('POST', checkbox_field_route + '/delete', {'card': card_id}, cookie=owner)
        print('PASS: minicard checkbox icons (%s SQLite)' % backend)

        # Native custom-field replay must not overwrite newer card values.
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Replay text', 'type': 'text', 'card': card_id}, cookie=owner)[0] == 200
        details = request('GET', route + '/' + card_id, cookie=owner)[2]
        replay_field = re.search(rb'/custom-fields/([^/"]+)/toggle"', details).group(1).decode()
        field_path = card_path + '/custom-fields/' + replay_field
        try:
            assert request('POST', field_path + '/toggle', {}, cookie=owner)[0] == 200
            api_card = '/api/boards/%s/lists/%s/cards/%s' % (board_id, list_id, card_id)
            for text in ['Earlier', 'Edited']:
                headers = request('GET', api_card, headers=auth)[1]
                tag = next(v for k, v in headers.items() if k.lower() == 'etag')
                status, _, reply, _ = request('POST', api_card + '/customFields/' + replay_field,
                                              {'value': text}, headers={**auth, 'If-Match': tag}, as_json=True)
                assert status == 200, (status, reply)
            with sqlite3.connect(database_paths[0]) as con:
                scope = ' WHERE cardId=? AND customFieldId=?'
                ids = (card_id, replay_field)
                def stored_field():
                    return con.execute('SELECT value FROM card_custom_field_values' + scope, ids).fetchone()[0]
                for method, key, expected, target in [('undoLast', 'undone', 'Edited', 'Earlier'),
                                                      ('redoLast', 'redone', 'Earlier', 'Edited')]:
                    assert stored_field() == expected
                    for current in ['Newer', expected]:
                        con.execute('UPDATE card_custom_field_values SET value=?' + scope, (current, *ids))
                        con.commit()
                        status, _, reply, _ = request('POST', '/_methods/changeHistory.' + method, [board_id],
                                                      cookie=owner, as_json=True)
                        outcome = json.loads(reply)
                        if current == 'Newer':
                            assert outcome.get('error') == 'history-conflict' or outcome.get('result', {}).get(key) is False, outcome
                            assert stored_field() == current
                        else:
                            assert outcome['result'][key] is True and stored_field() == target, outcome
        finally:
            request('POST', field_path + '/delete', {'card': card_id}, cookie=owner)
        print('PASS: custom-field replay conflicts (%s SQLite)' % backend)

        # Existing WeKan rows can contain a bulk checklist edit.
        checklist_row = dict(
            _id='bulk-checklist-history', entityType='checklist', entityId='checklist',
            cardId=card_id, boardId=board_id, listId=list_id, swimlaneId=lane,
            userId=login['id'], group='checklists', changeType='edited',
            createdAt=1780000000000, newContent=dict(field='checklistItemsAsText', value=[
                dict(title='Checked <item>', value=dict(isFinished=True)),
                dict(title='Unchecked item', value=dict(isFinished=False)),
                dict(title='New item', lifecycle=True, value=dict(title='New item')),
                dict(title='Gone item', lifecycle=True, value=None),
            ]),
        )
        replay_db = data / 'local/files/db/wekan.db'
        checklist_id = 'bulkReplayChecklist'
        replay_id = 'bulkReplayHistory'
        kept_id, removed_id, added_id = 'bulkReplayKept', 'bulkReplayRemoved', 'bulkReplayAdded'
        def item_doc(item_id, title, sort):
            return dict(_id=item_id, cardId=card_id, checklistId=checklist_id, title=title, sort=sort,
                        isFinished=False, dueAt=1780000000000)
        def bulk_snapshot(order, checked, old, new):
            return dict(field='checklistItemsAsText', value=[
                dict(id=kept_id, title='Kept', lifecycle=False, value=dict(sort=order, isFinished=checked)),
                dict(id=removed_id, title='Removed', lifecycle=True, value=old),
                dict(id=added_id, title='Added', lifecycle=True, value=new),
            ])
        replay_row = dict(checklist_row, _id=replay_id, userId="bulkAuthor", entityId=checklist_id, createdAt=int(time.time() * 1000),
                          undone=False, superseded=False, isCheckpoint=False,
                          previousContent=bulk_snapshot(1, False, item_doc(removed_id, 'Removed', 3), None),
                          newContent=bulk_snapshot(0, True, None, item_doc(added_id, 'Added', 2)))
        replay_row['$s'] = schema(replay_row)['$s']
        with sqlite3.connect(replay_db) as conn:
            conn.execute('CREATE TABLE IF NOT EXISTS _wl_change_history('
                         'id TEXT PRIMARY KEY, boardId TEXT NOT NULL, userId TEXT NOT NULL, '
                         'integrityHash TEXT NOT NULL, document TEXT NOT NULL CHECK(json_valid(document)))')
            conn.execute('INSERT INTO _wl_change_history(id,boardId,userId,integrityHash,document) VALUES(?,?,?,?,?)',
                         (replay_id, board_id, replay_row['userId'], '0' * 64, json.dumps(replay_row)))
            conn.execute("INSERT INTO checklists(id,cardId,boardId,title,sort,createdAt,modifiedAt) VALUES(?,?,?,'Bulk replay',1,'2026-01-02T00:00:00Z','2026-01-02T00:00:00Z')",
                         (checklist_id, card_id, board_id))
            conn.executemany("INSERT INTO checklist_items(id,checklistId,cardId,title,sort,isFinished,modifiedAt) VALUES(?,?,?,?,?,0,'2026-01-02T00:00:00Z')",
                             [(kept_id, checklist_id, card_id, 'Kept', 1), (removed_id, checklist_id, card_id, 'Removed', 3)])
            conn.execute("UPDATE checklist_items SET dueAt='2026-05-28T20:26:40Z' WHERE id=?", (removed_id,))
        def replay_checklist(method, argument):
            return request('POST', '/_methods/changeHistory.' + method, [argument], cookie=owner, as_json=True)
        def checklist_state():
            with sqlite3.connect(replay_db) as conn:
                return conn.execute('SELECT id,sort,isFinished FROM checklist_items WHERE checklistId=? ORDER BY sort',
                                    (checklist_id,)).fetchall()
        before_checklist = [(kept_id, 1, 0), (removed_id, 3, 0)]
        after_checklist = [(kept_id, 0, 1), (added_id, 2, 0)]
        try:
            history_path = '/b/%s/history' % board_id
            status, _, history_page, _ = request('GET', history_path + '?card=' + card_id, cookie=owner)
            assert status == 200 and re.search(
                rb'data-id="bulkReplayHistory"><td class="history-select"><input class="js-history-select"[^>]+value="bulkReplayHistory"',
                history_page), history_page[-2000:]
            def restored_rows(conn):
                return [json.loads(doc) for doc, in conn.execute(
                    "SELECT document FROM _wl_change_history WHERE json_extract(document,'$.restoredFromId')=? ORDER BY rowid",
                    (replay_id,))]
            for comparison in ('=', '<>'):
                with sqlite3.connect(replay_db) as conn:
                    conn.execute("CREATE TRIGGER skip_bulk BEFORE INSERT ON _wl_change_history "
                                 "WHEN NEW.userId " + comparison + " 'bulkAuthor' BEGIN SELECT RAISE(IGNORE); END")
                status, _, reply, _ = replay_checklist('restore', replay_id)
                assert status == 409 and b'history-conflict' in reply, (status, reply)
                assert checklist_state() == before_checklist
                with sqlite3.connect(replay_db) as conn:
                    conn.execute('DROP TRIGGER skip_bulk')
                    assert not restored_rows(conn)
            status, headers, reply, _ = request('POST', history_path + '/restore',
                                          {'id': replay_id, 'card': card_id}, cookie=owner)
            assert status == 303 and headers['Location'].startswith(history_path + '?card=' + card_id), (status, reply)
            assert checklist_state() == after_checklist
            with sqlite3.connect(replay_db) as conn:
                original, restored = restored_rows(conn)
                assert original['userId'] == 'bulkAuthor' and restored['userId'] == login['id']
                assert original['restoredByUserId'] == restored['restoredByUserId'] == login['id']
                assert original['integrityHash'] == restored['previousHash']
                due_at, = conn.execute('SELECT dueAt FROM checklist_items WHERE id=?', (added_id,)).fetchone()
                assert due_at == '2026-05-28T20:26:40.000Z', due_at
            status, _, reply, _ = replay_checklist('undoLast', board_id)
            assert status == 200 and json.loads(reply)['result']['undone'] is True, (status, reply)
            assert checklist_state() == before_checklist
            with sqlite3.connect(replay_db) as conn:
                conn.execute('UPDATE checklist_items SET sort=9 WHERE id=?', (kept_id,))
            status, _, reply, _ = replay_checklist('redoLast', board_id)
            assert status == 409 and b'history-conflict' in reply, (status, reply)
            assert checklist_state() == [(removed_id, 3, 0), (kept_id, 9, 0)]
            with sqlite3.connect(replay_db) as conn:
                conn.execute('UPDATE checklist_items SET sort=1 WHERE id=?', (kept_id,))
            status, _, reply, _ = replay_checklist('redoLast', board_id)
            assert status == 200 and json.loads(reply)['result']['redone'] is True, (status, reply)
            assert checklist_state() == after_checklist
        finally:
            with sqlite3.connect(replay_db) as conn:
                conn.execute('DELETE FROM checklist_items WHERE checklistId=?', (checklist_id,))
                conn.execute('DELETE FROM checklists WHERE id=?', (checklist_id,))
                conn.execute("DELETE FROM _wl_change_history WHERE id=? OR json_extract(document,'$.restoredFromId')=?", (replay_id, replay_id))
        print('PASS: bulk checklist History replay (%s SQLite)' % backend)

        editor_id = 'bulkTextEditor'
        editor_kept, editor_removed = 'bulkTextKept', 'bulkTextRemoved'
        with sqlite3.connect(replay_db) as conn:
            conn.execute("INSERT INTO checklists(id,cardId,boardId,title,sort,createdAt,modifiedAt) VALUES(?,?,?,'Edit text',1,'2026-01-02T00:00:00Z','2026-01-02T00:00:00Z')",
                         (editor_id, card_id, board_id))
            conn.executemany("INSERT INTO checklist_items(id,checklistId,cardId,title,sort,isFinished,dueAt,modifiedAt) VALUES(?,?,?,?,?,0,'2026-01-02T00:00:00Z','2026-01-02T00:00:00Z')",
                             [(editor_kept, editor_id, card_id, 'Keep <item>', 1), (editor_removed, editor_id, card_id, 'Remove', 2)])
        editor_path = '/b/%s/cards/%s/checklists/%s/items/text' % (board_id, card_id, editor_id)
        def preview_or_apply(token=''):
            status, _, reply, _ = request('POST', '/_methods/checklists.editItemsAsText',
                                          [editor_id, '[x] Keep <item>\nNew item', token], cookie=owner, as_json=True)
            assert status == 200, (status, reply)
            return json.loads(reply)['result']
        try:
            status, _, editor, _ = request('GET', editor_path, cookie=owner)
            assert status == 200 and b'js-checklist-items-as-text' in editor and b'Keep &lt;item&gt;' in editor
            status, _, editor, _ = request('POST', editor_path, {'text': '[x] Keep <item>\nNew item'}, cookie=owner)
            assert status == 200 and b'name="token"' in editor and b'Remove' in editor
            preview = preview_or_apply()['preview']
            assert preview['kept'] == 1 and preview['added'] == 1 and preview['removed'][0]['hasDue'], preview
            with sqlite3.connect(replay_db) as conn:
                conn.execute('UPDATE checklist_items SET assigneeId=? WHERE id=?', (login['id'], editor_removed))
            fresh_preview = preview_or_apply(preview['token'])['preview']
            assert fresh_preview['token'] != preview['token'] and fresh_preview['removed'][0]['hasAssignee']
            status, headers, _, _ = request('POST', editor_path,
                                             {'text': '[x] Keep <item>\nNew item', 'token': fresh_preview['token']}, cookie=owner)
            assert status == 303 and headers['Location'].endswith('/' + card_id), (status, headers)
            with sqlite3.connect(replay_db) as conn:
                actual = conn.execute('SELECT title,isFinished,dueAt FROM checklist_items WHERE checklistId=? ORDER BY sort',
                                      (editor_id,)).fetchall()
                assert actual == [('Keep <item>', 1, '2026-01-02T00:00:00Z'), ('New item', 0, None)], actual
            status, _, reply, _ = replay_checklist('undoLast', board_id)
            assert status == 200 and json.loads(reply)['result']['undone'] is True, (status, reply)
            with sqlite3.connect(replay_db) as conn:
                actual = conn.execute('SELECT id,isFinished FROM checklist_items WHERE checklistId=? ORDER BY sort',
                                      (editor_id,)).fetchall()
                assert actual == [(editor_kept, 0), (editor_removed, 0)], actual
        finally:
            with sqlite3.connect(replay_db) as conn:
                conn.execute('DELETE FROM checklist_items WHERE checklistId=?', (editor_id,))
                conn.execute('DELETE FROM checklists WHERE id=?', (editor_id,))
                conn.execute("DELETE FROM _wl_change_history WHERE json_extract(document,'$.entityId')=?", (editor_id,))
        print('PASS: bulk checklist editor (%s SQLite)' % backend)

        dependency_row = dict(
            checklist_row, _id='dependency-history', entityType='card', entityId='historical-source',
            cardId='historical-source', group='dependencies', newContent=dict(field='cardDependencies', value=[
                dict(cardId=card_id, type='blocks'),
                dict(cardId='missing-target', type='is-blocked-by'),
                'legacy-target',
            ]),
        )
        vote_row = dict(dependency_row, _id='vote-history', entityId=card_id, cardId=card_id,
                        group='customFields', newContent=dict(field='vote', value={
                            'question': 'Ship <today>?', 'positive': ['hidden-voter'],
                        }))
        poker_row = dict(vote_row, _id='poker-history', newContent=dict(field='poker', value={
            'estimation': 0, 'three': ['hidden-voter'],
        }))
        requester_row = dict(vote_row, _id='requester-history', group='members',
                             newContent=dict(field='requesters', value=[login['id'], 'missing-person']))
        assigner_row = dict(requester_row, _id='assigner-history', group='assignees',
                            newContent=dict(field='assigners', value=[login['id'], 'missing-person']))
        restore_requester = dict(requester_row, _id='restore-requester',
                                 newContent=dict(field='requesters', value=[login['id']]))
        restore_assigner = dict(assigner_row, _id='restore-assigner',
                                newContent=dict(field='assigners', value=[login['id']]))
        history_rows = (checklist_row, dependency_row, vote_row, poker_row, requester_row, assigner_row,
                        restore_requester, restore_assigner)
        for row in history_rows:
            row['$s'] = schema(row)['$s']
        history_db = data / 'local/files/db/wekan.db'
        with sqlite3.connect(history_db) as con:
            con.execute('CREATE TABLE IF NOT EXISTS _wl_change_history('
                        'id TEXT PRIMARY KEY, boardId TEXT NOT NULL, userId TEXT NOT NULL, '
                        'integrityHash TEXT NOT NULL, document TEXT NOT NULL CHECK(json_valid(document)))')
            con.executemany('INSERT INTO _wl_change_history(id,boardId,userId,integrityHash,document) VALUES(?,?,?,?,?)',
                            [(row['_id'], board_id, login['id'], 'fixture', json.dumps(row)) for row in history_rows])
        try:
            status, _, page, _ = request('GET', '/b/%s/history?card=%s' % (board_id, card_id), cookie=owner)
            assert status == 200 and b'[x] Checked &lt;item&gt;, [ ] Unchecked item, Added New item, Removed Gone item' in page, page[-2000:]
            assert not re.search(rb'data-id="bulk-checklist-history"><td class="history-select"><input', page)
            status, _, page, _ = request('GET', '/b/%s/history?group=dependencies' % board_id, cookie=owner)
            assert status == 200 and b'Blocks: View Card; Is blocked by: missing-target; legacy-target' in page, page[-2000:]
            status, _, page, _ = request('GET', '/b/%s/history?group=customFields' % board_id, cookie=owner)
            assert status == 200 and b'hidden-voter' not in page
            assert re.search(rb'data-id="vote-history"[^>]*>.*?Voting.*?Ship &lt;today&gt;\?', page, re.S)
            poker_history = re.search(rb'data-id="poker-history"[^>]*>(.*?)</tr>', page, re.S)
            assert poker_history, page[-2000:]
            assert b'Planning poker estimate' in poker_history[1]
            assert b'class="history-content">0</td>' in poker_history[1]
            for group, row_id, label in (('members', b'requester-history', b'Requested By'),
                                         ('assignees', b'assigner-history', b'Assigned By')):
                status, _, page, _ = request('GET', '/b/%s/history?group=%s' % (board_id, group), cookie=owner)
                assert status == 200 and b'data-id="' + row_id + b'"' in page
                assert label in page and b'class="history-content">owner, missing-person</td>' in page
            with sqlite3.connect(history_db) as con:
                original_extra, = con.execute('SELECT extra_json FROM cards WHERE id=?', (card_id,)).fetchone()
                con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.restoreSentinel','keep') WHERE id=?",
                            (card_id,))
            try:
                def restore_people(row_id):
                    status, _, reply, _ = request('POST', '/_methods/changeHistory.restore', [row_id],
                                                  cookie=owner, as_json=True)
                    assert status == 200, (status, reply)
                    return json.loads(reply)['result']

                def current_people():
                    with sqlite3.connect(history_db) as con:
                        raw, = con.execute('SELECT extra_json FROM cards WHERE id=?', (card_id,)).fetchone()
                    return json.loads(raw)

                before = current_people()
                for row_id in ('requester-history', 'assigner-history'):
                    assert restore_people(row_id) == {'restored': 0, 'skipped': 1}
                    assert current_people() == before, (row_id, before, current_people())
                with sqlite3.connect(history_db) as con:
                    settings, = con.execute('SELECT settings_json FROM boards WHERE id=?', (board_id,)).fetchone()
                    con.execute("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsRequestedBy',json('false')) WHERE id=?",
                                (board_id,))
                try:
                    status, _, reply, _ = request('POST', '/_methods/changeHistory.restore', ['restore-requester'],
                                                  cookie=owner, as_json=True)
                    assert status == 403, (status, reply)
                    assert current_people() == before
                finally:
                    with sqlite3.connect(history_db) as con:
                        con.execute('UPDATE boards SET settings_json=? WHERE id=?', (settings, board_id))
                # A malformed history tip cannot accept the new restore record.
                status, _, reply, _ = request('POST', '/_methods/changeHistory.restore', ['restore-requester'],
                                              cookie=owner, as_json=True)
                assert status == 409 and json.loads(reply)['error'] == 'history-conflict', reply
                assert current_people() == before
                with sqlite3.connect(history_db) as con:
                    con.execute("UPDATE _wl_change_history SET integrityHash=? WHERE integrityHash='fixture'",
                                ('0'*64,))
                for row_id, field in (('restore-requester', 'requesters'), ('restore-assigner', 'assigners')):
                    assert restore_people(row_id) == {'restored': 1, 'skipped': 0}
                    before[field] = [login['id']]
                    assert current_people() == before, (row_id, before, current_people())
            finally:
                with sqlite3.connect(history_db) as con:
                    con.execute('UPDATE cards SET extra_json=? WHERE id=?', (original_extra, card_id))
                    con.execute("DELETE FROM _wl_change_history WHERE json_extract(document,'$.restoredFromId') IN (?,?)",
                                ('restore-requester', 'restore-assigner'))
        finally:
            with sqlite3.connect(history_db) as con:
                con.executemany('DELETE FROM _wl_change_history WHERE id=?', [(row['_id'],) for row in history_rows])

        # Requester edits made through the picker create the snapshots used by restore.
        picker = '/b/%s/cards/%s/people' % (board_id, card_id)
        def requester_change(action):
            return request('POST', picker, {'field': action, 'value': login['id']}, cookie=owner)[0]

        def requester_history():
            with sqlite3.connect(history_db) as con:
                docs = con.execute(
                    "SELECT document FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                    "AND json_extract(document,'$.newContent.field')='requesters'", (card_id,),
                ).fetchall()
            return [json.loads(row[0]) for row in docs]

        def replay_history(direction, expected_status=200):
            status, _, reply, _ = request('POST', '/_methods/changeHistory.' + direction + 'Last',
                                          [board_id], cookie=owner, as_json=True)
            assert status == expected_status, (status, reply)
            if status == 200:
                assert json.loads(reply)['result'][{'undo': 'undone', 'redo': 'redone'}[direction]], reply

        try:
            assert requester_change('requester-add') == 200
            assert requester_change('requester-add') == 200
            with sqlite3.connect(history_db) as con:
                con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.requesters',json('[\"newer-requester\"]')) "
                            "WHERE id=?", (card_id,))
            replay_history('undo', 409)
            assert current_people()['requesters'] == ['newer-requester']
            with sqlite3.connect(history_db) as con:
                con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.requesters',json_array(?)) WHERE id=?",
                            (login['id'], card_id))
            replay_history('undo')
            assert current_people()['requesters'] == []
            replay_history('redo')
            assert current_people()['requesters'] == [login['id']]
            assert requester_change('requester-remove') == 200
            assert requester_change('requester-remove') == 200
            replay_history('undo')
            assert current_people()['requesters'] == [login['id']]
            replay_history('redo')
            assert current_people()['requesters'] == []
            changes = {row['changeType']: row for row in requester_history()}
            assert len(requester_history()) == 2 and changes.keys() == {'added', 'removed'}
            assert changes['added']['previousContent']['value'] == []
            assert changes['added']['newContent']['value'] == [login['id']]
            assert changes['removed']['previousContent']['value'] == [login['id']]
            assert changes['removed']['newContent']['value'] == []
            for kind, expected in (('added', [login['id']]), ('removed', [])):
                assert restore_people(changes[kind]['_id']) == {'restored': 1, 'skipped': 0}
                assert current_people()['requesters'] == expected
        finally:
            with sqlite3.connect(history_db) as con:
                con.execute('UPDATE cards SET extra_json=? WHERE id=?', (original_extra, card_id))
                con.execute("DELETE FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                            "AND json_extract(document,'$.newContent.field')='requesters'", (card_id,))

        try:
            status, _, page, _ = request('GET', '%s/%s' % (route, card_id), cookie=owner)
            assert status == 200 and b'js-add-card-assigner' in page
            assert requester_change('assigner-add') == 200
            assert requester_change('assigner-add') == 200
            status, _, page, _ = request('GET', '%s/%s' % (route, card_id), cookie=owner)
            assert status == 200 and b'class="card-assigner">owner</span>' in page
            assert requester_change('assigner-remove') == 200
            assert requester_change('assigner-remove') == 200
            with sqlite3.connect(history_db) as con:
                docs = con.execute(
                    "SELECT document FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                    "AND json_extract(document,'$.newContent.field')='assigners'", (card_id,),
                ).fetchall()
            changes = {row['changeType']: row for row in (json.loads(doc[0]) for doc in docs)}
            assert len(docs) == 2 and changes.keys() == {'added', 'removed'}
            assert changes['added']['newContent']['value'] == [login['id']]
            assert changes['removed']['previousContent']['value'] == [login['id']]
            assert changes['removed']['newContent']['value'] == []
            replay_history('undo')
            assert current_people()['assigners'] == [login['id']]
            replay_history('redo')
            assert current_people()['assigners'] == []
        finally:
            with sqlite3.connect(history_db) as con:
                con.execute('UPDATE cards SET extra_json=? WHERE id=?', (original_extra, card_id))
                con.execute("DELETE FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                            "AND json_extract(document,'$.newContent.field')='assigners'", (card_id,))

        # Dependency API writes record the same edge metadata the card uses.
        target = 'history-target'
        with sqlite3.connect(history_db) as con:
            con.execute('INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,createdAt,modifiedAt,dateLastActivity) '
                        "VALUES(?,?,?,?,'History target',?,'now','now','now')",
                        (target, board_id, lane, list_id, login['id']))
        dependency_url = '/api/boards/%s/cards/%s/dependencies' % (board_id, card_id)
        initial = {'cardId': target, 'type': 'blocks', 'color': '#eb144c', 'icon': 'link'}
        updated = dict(initial, color='#135790')

        def current_dependencies():
            status, _, reply, _ = request('GET', dependency_url, headers=auth)
            assert status == 200, (status, reply)
            return json.loads(reply)

        try:
            status, _, reply, _ = request('POST', dependency_url, {'cardId': target, 'type': 'blocks'},
                                          headers=auth, as_json=True)
            assert status == 200, (status, reply)
            replay_history('undo')
            assert current_dependencies() == []
            replay_history('redo')
            assert current_dependencies() == [initial]
            for _ in range(2):
                status, _, reply, _ = request('PUT', dependency_url + '/' + target, {'color': '#135790'},
                                              headers=auth, as_json=True)
                assert status == 200, (status, reply)
            replay_history('undo')
            assert current_dependencies() == [initial]
            replay_history('redo')
            assert current_dependencies() == [updated]
            assert request('DELETE', dependency_url + '/' + target, headers=auth)[0] == 200
            with sqlite3.connect(history_db) as con:
                con.execute("INSERT INTO card_dependencies(cardId,targetCardId,type) VALUES(?,?,'fixes')", (card_id, target))
            replay_history('undo', 409)
            assert current_dependencies() == [dict(initial, type='fixes')]
            with sqlite3.connect(history_db) as con:
                con.execute('DELETE FROM card_dependencies WHERE cardId=? AND targetCardId=?', (card_id, target))
            replay_history('undo')
            assert current_dependencies() == [updated]
            replay_history('redo')
            assert current_dependencies() == []
            with sqlite3.connect(history_db) as con:
                docs = con.execute(
                    "SELECT document FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                    "AND json_extract(document,'$.newContent.field')='cardDependencies'", (card_id,),
                ).fetchall()
            history = {row['changeType']: row for row in (json.loads(doc[0]) for doc in docs)}
            assert len(docs) == 3 and history.keys() == {'added', 'edited', 'removed'}
            assert history['added']['previousContent']['value'] == []
            assert history['added']['newContent']['value'] == [initial]
            assert history['edited']['previousContent']['value'] == [initial]
            assert history['edited']['newContent']['value'] == [updated]
            assert history['removed']['previousContent']['value'] == [updated]
            assert history['removed']['newContent']['value'] == []
            status, _, page, _ = request('GET', '/b/%s/history?group=dependencies' % board_id, cookie=owner)
            assert status == 200 and b'Blocks: History target' in page
            assert ('name="id" value="' + history['added']['_id'] + '"').encode() in page

            with sqlite3.connect(history_db) as con:
                con.execute('UPDATE cards SET archived=1 WHERE id=?', (target,))
            assert restore_people(history['added']['_id']) == {'restored': 0, 'skipped': 1}
            assert current_dependencies() == []
            with sqlite3.connect(history_db) as con:
                con.execute('UPDATE cards SET archived=0 WHERE id=?', (target,))
            for kind, expected in (('added', [initial]), ('edited', [updated]), ('removed', [])):
                assert restore_people(history[kind]['_id']) == {'restored': 1, 'skipped': 0}, kind
                assert current_dependencies() == expected
            legacy_values = ([target], [{'cardId': target}],
                             [{'cardId': target, 'color': '#ABC', 'icon': 'unlisted-icon'}])
            for index, value in enumerate(legacy_values):
                row = dict(dependency_row, _id='legacy-dependency-restore-%s' % index,
                           cardId=card_id, entityId=card_id,
                           newContent=dict(field='cardDependencies', value=value))
                row.pop('$s')
                row['$s'] = schema(row)['$s']
                with sqlite3.connect(history_db) as con:
                    con.execute('INSERT INTO _wl_change_history(id,boardId,userId,integrityHash,document) VALUES(?,?,?,?,?)',
                                (row['_id'], board_id, login['id'], '0'*64, json.dumps(row)))
                assert restore_people(row['_id']) == {'restored': 1, 'skipped': 0}
                assert current_dependencies() == [dict(initial, type='related-to')]
                with sqlite3.connect(history_db) as con:
                    assert con.execute('SELECT color,icon FROM card_dependencies WHERE cardId=? AND targetCardId=?',
                                       (card_id, target)).fetchone() == ('#eb144c', 'link')
        finally:
            with sqlite3.connect(history_db) as con:
                con.execute('DELETE FROM card_dependencies WHERE targetCardId=?', (target,))
                con.execute('DELETE FROM cards WHERE id=?', (target,))
                con.execute("DELETE FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                            "AND json_extract(document,'$.newContent.field')='cardDependencies'", (card_id,))

        # Both Scrum container kinds are returned with their metadata and revision.
        def scrum_method(name, args):
            status, _, body, _ = request('POST', '/_methods/scrum.' + name, args,
                                         cookie=owner, as_json=True)
            assert status == 200, (name, status, body)
            return json.loads(body)['result']

        scrum_method('updateList', [board_id, list_id, {'category': 'done'}, 0])
        scrum_method('updateSwimlane', [board_id, lane, {'purpose': 'Delivery'}, 0])
        scrum_board = scrum_method('getBoardData', [board_id])
        scrum_list = next(item for item in scrum_board['lists'] if item['_id'] == list_id)
        scrum_lane = next(item for item in scrum_board['swimlanes'] if item['_id'] == lane)
        assert scrum_list['scrum']['category'] == 'done' and scrum_list['scrumRevision'] == 1, scrum_list
        assert scrum_lane['scrum']['purpose'] == 'Delivery' and scrum_lane['scrumRevision'] == 1, scrum_lane

        # All Boards: WeKan's sections and a li.js-board.<id> under Remaining.
        status, _, page, _ = request('GET', '/', cookie=owner)
        assert status == 200 and b'class="board-list-menu js-board-sections"' in page
        assert re.search(rb'<li class="menu-item[^"]*"><a class="js-select-menu" href="/allboards/remaining"', page)
        status, _, page, _ = request('GET', '/allboards/remaining', cookie=owner)
        assert ('class="js-board %s"' % board_id).encode() in page, page[-600:]
        assert ('href="%s"' % route).encode() in page
        # The board: WeKan's .board-wrapper, lists and minicards.
        status, _, page, _ = request('GET', route, cookie=owner)
        assert status == 200 and b'class="board-wrapper' in page and b'class="board-canvas"' in page
        assert ('id="js-list-%s"' % list_id).encode() in page and b'class="minicard-wrapper js-minicard"' in page
        assert ('up-href="%s/%s"' % (route, card_id)).encode() in page
        assert b'class="card-details js-card-details"' not in page
        rename_route = '/b/%s/swimlanes/title' % board_id
        assert ('action="%s"' % rename_route).encode() in page
        assert request('POST', rename_route, {'lane': lane, 'title': ' '}, cookie=owner)[0] == 400
        assert request('POST', rename_route, {'lane': 'missing', 'title': 'New lane'}, cookie=owner)[0] == 404
        status, _, renamed, _ = request('POST', rename_route, {'lane': lane, 'title': '  Renamed lane  '}, cookie=owner)
        assert status == 200 and b'class="swimlane-header-name title">Renamed lane<' in renamed
        status, _, reply, _ = request('POST', '/_methods/changeHistory.undoLast', [board_id], cookie=owner, as_json=True)
        assert status == 200 and json.loads(reply)['result']['undone'] is True
        assert b'class="swimlane-header-name title">Renamed lane<' not in request('GET', route, cookie=owner)[2]
        # The card: its details inside the board's wrapper, escaped.
        status, _, page, _ = request('GET', '%s/%s' % (route, card_id), cookie=owner)
        assert status == 200 and b'class="card-details js-card-details"' in page
        assert re.search(rb'<div class="board-wrapper[^>]*>.*<div class="card-details js-card-details"', page, re.S)
        assert b'The card &lt;b&gt;text&lt;/b&gt;' in page and b'<b>text</b>' not in page
        assert ('class="js-close-card-details" href="%s"' % route).encode() in page

        # weddy.js's callAsync: toggleCardMaximized, WeKan's own Meteor method.
        card_path = '%s/%s' % (route, card_id)
        status, _, body, _ = request('POST', '/_methods/toggleCardMaximized', [], cookie=owner, as_json=True)
        assert status == 200 and json.loads(body) == {'result': 1}, body
        page = request('GET', card_path, cookie=owner)[2]
        assert b'card-details js-card-details card-details-maximized' in page and b'js-minimize-card-details' in page
        request('POST', '/_methods/toggleCardMaximized', [], cookie=owner, as_json=True)
        page = request('GET', card_path, cookie=owner)[2]
        assert b'card-details-maximized' not in page and b'js-maximize-card-details' in page
        # Negative: no cookie is refused as Meteor refuses it, and changes nothing;
        # an unknown method is not found, its name safely in the JSON answer.
        status, _, body, _ = request('POST', '/_methods/toggleCardMaximized', [], as_json=True)
        assert status == 401 and json.loads(body)['error'] == 401
        assert b'card-details-maximized' not in request('GET', card_path, cookie=owner)[2]
        status, _, body, _ = request('POST', '/_methods/no%22such%0Amethod', [], cookie=owner, as_json=True)
        assert status == 404 and json.loads(body)['error'] == 404, body

        # Negative: a user who is no member does not see the board, nor the card.
        status, headers, _, cookies = request('POST', '/sign-in', {'username': 'stranger', 'password': 'test-password'})
        stranger = 'meteor_login_token=' + cookie_value(cookies, 'meteor_login_token')
        for path in [route, '%s/%s' % (route, card_id)]:
            status, _, page, _ = request('GET', path, cookie=stranger)
            assert status == 404 and b'<div class="big-message quiet board-not-found js-board-not-found"><h1>Board not found</h1>' in page
            assert b'board-canvas' not in page and b'View Card' not in page, path
        status, _, page, _ = request('GET', '/allboards/remaining', cookie=stranger)
        assert board_id.encode() not in page
        # Negative: a forged cookie is no session.
        status, headers, _, _ = request('GET', '/', cookie='meteor_login_token=' + 'f' * 64)
        assert status == 302 and headers['Location'] == '/sign-in'

        # Meteor's client update of a card: its title and description, with
        # WeKan's a-changedTitle / a-changedDescription activities, which the
        # board's rules read (wlrules); anything else is 403.
        def activities(kind):
            n = 0
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='activities'").fetchone():
                        n += con.execute('SELECT count(*) FROM activities WHERE cardId=? AND activityType=?', (card_id, kind)).fetchone()[0]
            return n
        before = activities('a-changedTitle')
        status, _, body, _ = request('POST', '/_methods/%2Fcards%2Fupdate', [{'_id': card_id}, {'$set': {'title': 'Renamed by update'}}],
                                     cookie=owner, as_json=True)
        assert status == 200 and json.loads(body) == {'result': 1}, body
        assert b'Renamed by update' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert activities('a-changedTitle') == before + 1
        # The same title again changes nothing, and is no activity.
        request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'title': 'Renamed by update'}}], cookie=owner, as_json=True)
        assert activities('a-changedTitle') == before + 1
        status, _, body, _ = request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'description': 'Described by update'}}],
                                     cookie=owner, as_json=True)
        assert status == 200 and activities('a-changedDescription') == 1, body
        # Negative: a field the client may not write, an operator, a stranger.
        for modifier in [{'$set': {'boardId': 'elsewhere'}}, {'$set': {'title': 'x', 'sort': 1}}, {'$inc': {'sort': 1}},
                         {'$set': {'title': 7}}]:
            status, _, body, _ = request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, modifier], cookie=owner, as_json=True)
            assert status == 403 and json.loads(body)['reason'] == 'Access denied', (modifier, body)
        status, _, body, _ = request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'title': 'Stolen'}}],
                                     cookie=stranger, as_json=True)
        assert status == 403 and b'Stolen' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'title': 'View Card', 'description': 'The card <b>text</b>'}}],
                cookie=owner, as_json=True)
        # The live board (weddy.js' EventSource): an event stream for a member,
        # announced in the board's data-live; a change to the board is an event.
        # Negative: a stranger gets no stream, and nothing about the board.
        drawn = re.search(('data-live="/b/%s/live\\?v=1&amp;s=([0-9a-f]{64})&amp;l=([0-9a-f]{64})"' % board_id).encode(),
                          request('GET', route, cookie=owner)[2])
        assert drawn, 'the page names the board as it drew it'
        # A change between the page and its connection (a REST write right
        # after the page loaded) is sent as soon as the connection opens; a
        # page that drew the board as it is gets nothing.
        def first_event(seen_hash, linked_hash):
            c = http.client.HTTPConnection('127.0.0.1', listen, timeout=3)
            c.request('GET', '/b/%s/live?v=1&p=pagestamp&s=%s&l=%s' % (board_id, seen_hash, linked_hash), None,
                      {'Host': 'localhost', 'User-Agent': CHROME, 'Cookie': owner})
            r = c.getresponse()
            got = b''
            try:
                for _ in range(5):
                    got += r.fp.readline()
            except (socket.timeout, TimeoutError):
                pass
            c.close()
            return b'event: board-changed' in got
        seen, linked = (value.decode() for value in drawn.groups())
        assert first_event('0' * 64, linked), 'a board changed since the page: sent at once'
        assert first_event(seen, '0' * 64), 'a linked board changed since the page: sent at once'
        assert not first_event(seen, linked), 'the board and linked context match the page'
        conn = http.client.HTTPConnection('127.0.0.1', listen, timeout=10)
        conn.request('GET', '/b/%s/live?v=1&p=pagetest' % board_id, None, {'Host': 'localhost', 'User-Agent': CHROME, 'Cookie': owner})
        live = conn.getresponse()
        assert live.status == 200 and live.getheader('Content-Type', '').startswith('text/event-stream'), live.status
        assert live.fp.readline().startswith(b'retry:')
        try:
            status, _, reply, _ = request(
                'POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'title': 'Live change'}}],
                cookie=owner, as_json=True)
            assert status == 200 and json.loads(reply) == {'result': 1}, reply
            deadline = time.monotonic() + 10
            changed = False
            while time.monotonic() < deadline:
                line = live.fp.readline()
                if not line:
                    break
                if line.strip() == b'event: board-changed':
                    changed = True
                    break
            assert changed, 'live board stream closed or timed out before reporting the change'
        finally:
            conn.close()
        request('POST', '/_methods/%2Fcards%2Fupdate', [card_id, {'$set': {'title': 'View Card'}}], cookie=owner, as_json=True)
        status, headers, body, _ = request('GET', '/b/%s/live?v=1' % board_id, cookie=stranger)
        assert status == 404 and b'event' not in body, (status, body)
        # Admin Panel / Problems / Security Report: a site admin's page (the
        # owner signed up first). Negative: anybody else is not authorized;
        # a search is shown back escaped, never as markup.
        status, _, page, _ = request('GET', '/admin/problems/security-report?q=%3Cb%3Ex', cookie=owner)
        assert status == 200 and b'class="table-page-table security-report"' in page and b'value="&lt;b&gt;x"' in page, page[-400:]
        assert b'<b>x' not in page
        status, _, page, _ = request('GET', '/admin/problems/security-report', cookie=stranger)
        assert status == 404 and b'security-report"' not in page
        # createCardWithDueDate: the Calendar's card on a day. Negative: no
        # date, a date that is not one, a stranger's board (AuthBleed).
        status, _, body, _ = request('POST', '/_methods/createCardWithDueDate',
                                     [board_id, list_id, 'Due card', '2027-01-01T00:00:00.000Z', lane], cookie=owner, as_json=True)
        assert status == 200 and json.loads(body)['result'], body
        due_card = json.loads(body)['result']
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    assert con.execute('SELECT dueAt FROM cards WHERE id=?', (due_card,)).fetchone() == ('2027-01-01T00:00:00.000Z',)
                    con.execute('DELETE FROM cards WHERE id=?', (due_card,))
        for args in [[board_id, list_id, 'Due card', 'tomorrow', lane], [board_id, list_id, 'Due card', lane]]:
            status, _, body, _ = request('POST', '/_methods/createCardWithDueDate', args, cookie=owner, as_json=True)
            assert status == 400, body
        status, _, body, _ = request('POST', '/_methods/createCardWithDueDate',
                                     [board_id, list_id, 'Planted', '2027-01-01T00:00:00.000Z', lane], cookie=stranger, as_json=True)
        assert status == 403 and json.loads(body)['error'] == 'not-authorized', body
        assert b'Planted' not in request('GET', route, cookie=owner)[2]
        # An uploaded avatar in the members widget, at the path WeKan is served
        # under now (avatarDisplayUrl): no old host or prefix survives, and a
        # stored value that is not an avatar is escaped, never markup.
        def set_avatar(value):
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='board_members'").fetchone():
                        con.execute("UPDATE users SET profile_json=json_set(COALESCE(profile_json,'{}'),'$.avatarUrl',?) "
                                    "WHERE id IN (SELECT userId FROM board_members WHERE boardId=?)", (value, board_id))
        set_avatar('https://old-name.example/wekan/cdn/storage/avatars/subPathAvatar1')
        page = request('GET', route, cookie=owner)[2]
        assert f'<img class="avatar avatar-image" src="/cdn/storage/avatars/subPathAvatar1?boardId={board_id}"'.encode() in page, page[-600:]
        assert b'old-name.example' not in page
        set_avatar('"><script>alert(1)</script>')
        page = request('GET', route, cookie=owner)[2]
        assert b'<script>alert(1)' not in page and b'src="&quot;&gt;&lt;script&gt;' in page
        set_avatar('')
        assert b'class="avatar avatar-image"' not in request('GET', route, cookie=owner)[2]
        # isAvatarUploadBlocked (#4740): off without Admin Panel's setting.
        # Negative: it needs a login, as every method.
        status, _, body, _ = request('POST', '/_methods/isAvatarUploadBlocked', [], cookie=owner, as_json=True)
        assert status == 200 and json.loads(body) == {'result': False}, body
        assert request('POST', '/_methods/isAvatarUploadBlocked', [], as_json=True)[0] == 401
        # The date format a date is drawn in (wldatef): the member's own while
        # their override is on, the board's while its own is on, else
        # YYYY-MM-DD; refused for a format that is not one of WeKan's six.
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    con.execute("UPDATE cards SET dueAt='2026-03-21T12:00:00.000Z' WHERE id=?", (card_id,))
        def shown():
            return request('GET', route, cookie=owner)[2]
        def method(name, args, cookie=owner):
            status, _, body, _ = request('POST', '/_methods/' + name, args, cookie=cookie, as_json=True)
            return status, json.loads(body)
        assert b'>2026-03-21 12:00</time>' in shown()
        assert method('changeDateFormat', ['DD-MM-YYYY', True]) == (200, {'result': True})
        assert b'>21-03-2026 12:00</time>' in shown() and b'datetime="2026-03-21T12:00:00.000Z"' in shown()
        assert method('changeDateFormat', ['MM-DD-YYYY', False])[0] == 200
        assert b'>2026-03-21 12:00</time>' in shown(), 'not while the override is off'
        assert method('setBoardDateFormat', [board_id, 'DD-MM-YYYY-date-only', True])[0] == 200
        assert b'>21-03-2026</time>' in shown()
        for args in [[board_id, 'invalid', True], [board_id, 'DD-MM-YYYY', 'yes'], [board_id, 'DD-MM-YYYY']]:
            assert method('setBoardDateFormat', args)[0] == 400, args
        status, answer = method('setBoardDateFormat', [board_id, 'MM-DD-YYYY', True], cookie=stranger)
        assert status == 403 and answer['error'] == 'not-authorized', answer
        assert b'>21-03-2026</time>' in shown(), 'a stranger changes nothing'
        for args in [['invalid', True], ['DD-MM-YYYY', 'yes'], [7]]:
            assert method('changeDateFormat', args)[0] == 400, args
        assert method('changeStartDayOfWeek', [7])[0] == 400 and method('changeStartDayOfWeek', [1.5])[0] == 400
        assert method('changeStartDayOfWeek', [0])[0] == 200
        assert method('changeCalendarSystem', ['nope']) == (400, {'error': 'invalid-calendar-system', 'reason': 'invalid-calendar-system'})
        assert method('changeCalendarSystem', ['jalali'])[0] == 200
        assert method('setBoardDateFormat', [board_id, 'YYYY-MM-DD', False])[0] == 200
        assert b'>2026-03-21 12:00</time>' in shown()
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    con.execute('UPDATE cards SET dueAt=NULL WHERE id=?', (card_id,))
        # Member Settings / Date shows the board's line; Change Settings each
        # toggle, its check mark while on.
        page = shown()
        assert b'class="js-member-date-settings"' in page and b'class="js-change-settings"' in page
        assert b'data-popup="memberDateSettingsPopup"' in page and b'class="js-board-date-format-status"' in page
        assert b'class="pop-over-list change-settings-list"' in page and b'js-open-board-date-settings' in page
        assert b'data-method="toggleKeepTitleTags"' in page
        assert method('toggleKeepTitleTags', [])[0] == 200
        assert method('toggleKeepTitleTags', [1])[0] == 400
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='users'").fetchone():
                    profile = json.loads(con.execute("SELECT profile_json FROM users WHERE username='owner'").fetchone()[0])
                    assert profile['keepTitleTags'] is True and profile['startDayOfWeek'] == 0 and profile['calendarSystem'] == 'jalali'
                    assert profile['dateFormat'] == 'MM-DD-YYYY' and profile['dateFormatOverride'] is False, profile
        assert method('toggleKeepTitleTags', [])[0] == 200
        # The date pop-overs as they stand: for whoever is signed in, of a
        # board they may read. Negative: none without a login, none of a
        # stranger's board.
        status, _, body, _ = request('GET', '/date-settings?scope=member&board=' + board_id, cookie=owner)
        assert status == 200 and b'js-board-date-format-status' in body and b'js-member-date-format-heading' in body
        status, _, body, _ = request('GET', '/date-settings?scope=board&board=' + board_id, cookie=owner)
        assert status == 200 and b'data-board="' + board_id.encode() + b'"' in body and b'start-day-of-week' not in body
        assert request('GET', '/date-settings?scope=board&board=' + board_id, cookie=stranger)[0] == 404
        assert b'js-date-format-form' not in request('GET', '/date-settings?scope=member')[2]
        # Admin Panel / Settings / Appearance: the site admin's. Negative:
        # nobody else's, and /settings/update writes only what it may, for the
        # site admin only - here there is no shared settings document at all.
        status, _, page, _ = request('GET', '/admin/settings/appearance', cookie=owner)
        assert status == 200 and b'id="global-date-format"' in page and b'id="global-date-format-enabled"' in page
        def check_settings_access():
            for key, policy in json.loads((ROOT / 'security/routes.json').read_text()).items():
                if policy['operation'] == 'changeSettings':
                    verb, resource = key.split()
                    for viewer in (None, stranger):
                        assert request(verb, resource, {}, cookie=viewer)[0] == 404, resource
        check_settings_access()
        status, _, page, _ = request('GET', '/admin/settings/appearance', cookie=stranger)
        assert status == 404 and b'id="global-date-format"' not in page and b'js-visibility-date-save' not in page
        assert method('/settings/update', [{'_id': 'x'}, {'$set': {'hideDateFormat': True}}], cookie=stranger)[0] == 403
        assert method('/settings/update', [{'_id': 'x'}, {'$set': {'hideDateFormat': True}}])[0] == 404
        # A guest's page of a public board follows it live; a private board's
        # stream is nobody's without a login.
        status, headers, body, _ = request('GET', '/b/%s/live?v=1' % board_id)
        assert not headers.get('Content-Type', '').startswith('text/event-stream') and b'event:' not in body, (status, headers)
        # Board Settings / Card (wlcardst): the two panes, a board admin's to
        # change. /boards/update writes Card Settings' own fields only, as
        # they are to be stored; /users/update the user's own split and
        # labels text; setCollapsedCardSection the user's own fold.
        page = shown()
        assert b'data-popup="boardCardSettingsPopup"' in page and b'js-open-board-card-settings' in page
        assert page.count(b'js-card-settings-pane"') == 0 and page.count(b'js-card-settings-pane ') >= 2
        assert b'data-side="minicard"' in page and b'js-card-settings-sections-sortable' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'cardSettingsSectionOrder': ['comments', 'nope', 'labels', 'comments']}}])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'cardSettingsHiddenOnCard': ['vote', 'labels']}}])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsReceivedDate': False, 'cardFieldOrder': ['dueDate', 'receivedDate']}}])[0] == 200
        for args, code in [([{'_id': board_id}, {'$set': {'title': 'Renamed'}}], 403),
                           ([{'_id': board_id}, {'$set': {'allowsReceivedDate': 'no'}}], 403),
                           ([{'_id': board_id}, {'$set': {'cardSettingsHiddenOnCard': ['nope']}}], 403),
                           ([{'_id': board_id}, {'$unset': {'allowsLabels': ''}}], 400),
                           ([{'_id': board_id}], 400)]:
            assert method('/boards/update', args)[0] == code, args
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLabels': False}}], cookie=stranger)[0] == 403
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='boards'").fetchone():
                    settings, title = con.execute('SELECT settings_json,title FROM boards WHERE id=?', (board_id,)).fetchone()
                    settings = json.loads(settings)
                    assert title == 'View Board' and settings['allowsReceivedDate'] is False and 'allowsLabels' not in settings
                    assert settings['cardSettingsSectionOrder'][:3] == ['comments', 'labels', 'date'], settings
                    assert len(settings['cardSettingsSectionOrder']) == 14
                    assert settings['cardSettingsHiddenOnCard'] == ['labels', 'vote']
                    order = settings['cardFieldOrder']
                    assert not {'atRisk', 'forecast'}.intersection(order), order
                    assert order.index('dueDate') < order.index('receivedDate') and 'nope' not in order, order
        page = shown()
        assert page.index(b'data-card-section="comments"') < page.index(b'data-card-section="date"') if b'data-card-section="comments"' in page else True
        assert b'data-card-section="labels"' not in page and b'data-card-section="vote"' not in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'cardSettingsHiddenOnCard': [], 'cardSettingsSectionOrder': [],
                                                                      'allowsReceivedDate': True, 'cardFieldOrder': []}}])[0] == 200
        for flags, visible, editable in [
            ({'allowsDescriptionText': False}, True, False),
            ({'allowsDescriptionTitle': False}, False, False),
            ({'allowsDescriptionText': True}, True, True),
            ({'allowsDescriptionTitle': True}, True, True),
        ]:
            assert method('/boards/update', [{'_id': board_id}, {'$set': flags}])[0] == 200
            card_html = request('GET', card_path, cookie=owner)[2]
            assert (b'data-card-section="description"' in card_html) == visible
            assert (b'data-opens="edit-description"' in card_html) == editable
        # The board's three section settings are independent.
        section_flags = {'checklists': 'allowsChecklists', 'subtasks': 'allowsSubtasks', 'comments': 'allowsComments'}
        for section, flag in section_flags.items():
            assert method('/boards/update', [{'_id': board_id}, {'$set': {flag: False}}])[0] == 200
            page = request('GET', card_path, cookie=owner)[2]
            for name in section_flags:
                assert (('data-card-section="%s"' % name).encode() in page) == (name != section), (section, name)
            assert method('/boards/update', [{'_id': board_id}, {'$set': {flag: True}}])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLabels': False, 'allowsMembers': False}}])[0] == 200
        page = request('GET', card_path, cookie=owner)[2]
        assert b'data-card-section="labels"' not in page
        assert b'class="card-details-item card-details-item-members"' not in page
        assert b'data-card-section="members"' in page and b'card-details-item-requested-by' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLabels': True, 'allowsMembers': True}}])[0] == 200
        owner_id = json.loads(request('GET', '/api/user', cookie=owner)[2])['_id']
        assert method('/users/update', [{'_id': owner_id}, {'$set': {'profile.cardSettingsSplit': 0.3}}])[0] == 200
        for args, code in [([{'_id': owner_id}, {'$set': {'profile.cardSettingsSplit': 3}}], 403),
                           ([{'_id': owner_id}, {'$set': {'username': 'evil'}}], 403),
                           ([{'_id': owner_id}, {'$set': {'profile.isAdmin': True}}], 403),
                           ([{'_id': 'someone-else'}, {'$set': {'profile.cardSettingsSplit': 0.5}}], 403)]:
            assert method('/users/update', args)[0] == code, args
        assert b'--card-settings-split: 0.3' in shown()
        assert method('setCollapsedCardSection', [board_id, 'card-settings-date', True])[0] == 200
        assert method('setCollapsedCardSection', [board_id, '__proto__', True])[0] == 400
        assert method('setCollapsedCardSection', [board_id, 'a b', True])[0] == 400
        assert b'is-collapsed" data-section="date"' in shown()
        assert method('setCollapsedCardSection', [board_id, 'card-settings-date', False])[0] == 200
        assert method('setShowLabelTextOverride', [False])[0] == 200 and method('setShowLabelTextOverride', [None])[0] == 200
        assert method('setShowLabelTextOverride', ['yes'])[0] == 400
        # The rows' minicard and card sides: the card colour (a class only for a
        # colour name), Requested By, the caret folding the card's details.
        def card_set(**values):
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                        for column, value in values.items():
                            con.execute('UPDATE cards SET %s=? WHERE id=?' % column, (value, card_id))
        def opened():
            return request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        card_set(extra_json=json.dumps({'scrum': {'issueType': 'Review <ready>'}}))
        assert b'aria-label="Work item type: Review &lt;ready&gt;"' in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsIssueTypeOnMinicard': False}}])[0] == 200
        assert b'minicard-issue-type' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsIssueTypeOnMinicard': True}}])[0] == 200
        card_set(extra_json='{}')
        card_set(color='green', requestedBy='Requester <x>')
        page = shown()
        assert b'class="minicard minicard-green"' in page and b'card-details-header card-details-green' in opened()
        assert b'class="minicard-requested-by" role="group" aria-label="Requested By"' in page and b'Requester &lt;x&gt;' in page and b'Requester <x>' not in page
        card_set(color='green" onmouseover="x')
        page = shown()
        assert b'onmouseover' not in page and b'minicard-green' not in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardColorOnMinicard': False, 'allowsRequestedByOnMinicard': False}}])[0] == 200
        card_set(color='green')
        page = shown()
        assert b'minicard-green' not in page and b'card-details-green' in opened() and b'minicard-requested-by' not in page
        # Older board records can store integer flags. A string is not a flag.
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='boards'").fetchone():
                    con.execute("UPDATE boards SET settings_json=json_set(settings_json,"
                                "'$.allowsCardColorOnMinicard',0,'$.allowsRequestedByOnMinicard','0') WHERE id=?",
                                (board_id,))
        page = shown()
        assert b'minicard-green' not in page and b'minicard-requested-by' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardColorOnMinicard': True, 'allowsRequestedByOnMinicard': True}}])[0] == 200
        outsider_id = None
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    outsider_id, = con.execute('SELECT id FROM users WHERE username=?', ('stranger',)).fetchone()
        assert outsider_id
        card_set(requestedBy='', extra_json=json.dumps({'requesters': [login['id'], outsider_id, login['id']]}))
        page = shown()
        assert page.count(b'class="member minicard-requester"') == 1
        assert b'class="member minicard-requester" title="owner"' in page
        assert b'class="member minicard-requester" title="stranger"' not in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsRequestedByOnMinicard': False}}])[0] == 200
        assert b'class="member minicard-requester"' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsRequestedByOnMinicard': True}}])[0] == 200
        assert b'class="minicard-creator"' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCreatorOnMinicard': True}}])[0] == 200
        creator_page = shown()
        assert b'class="minicard-creator" role="group" aria-label="Creator"' in creator_page
        assert b'class="member minicard-creator-avatar" title="owner"' in creator_page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCreatorOnMinicard': False}}])[0] == 200
        assert b'class="minicard-creator"' not in shown()
        card_set(spentTime=25.5, isOvertime=1)
        assert b'class="card-time card-label-red" role="img" aria-label="Overtime: 1d1h30m"' in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsSpentTimeOnMinicard': False}}])[0] == 200
        assert b'1d1h30m' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsSpentTimeOnMinicard': True}}])[0] == 200
        card_set(spentTime=0, isOvertime=0)
        card_set(assignedBy='Assignment <desk>', extra_json=json.dumps({'assigners': [login['id'], outsider_id]}))
        page = shown()
        assert b'class="minicard-assigned-by" role="group" aria-label="Assigned By"' in page
        assert b'class="member-initials" role="img" aria-label="owner"' in page
        assert b'Assignment &lt;desk&gt;' in page and page.count(b'class="member minicard-assigner"') == 1
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsAssignedByOnMinicard': False}}])[0] == 200
        assert b'class="minicard-assigned-by"' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsAssignedByOnMinicard': True}}])[0] == 200
        card_set(assignedBy='')
        card_set(requestedBy='', extra_json='{}')
        picker_path = '/b/%s/cards/%s/people' % (board_id, card_id)
        assert b'class="js-add-card-requester"' in opened()
        assert request('POST', picker_path, {'field': 'requester-add', 'value': outsider_id}, cookie=owner)[0] == 400
        for _ in range(2):
            assert request('POST', picker_path, {'field': 'requester-add', 'value': login['id']}, cookie=owner)[0] == 200
        assert opened().count(b'class="card-requester">owner</span>') == 1
        assert shown().count(b'class="member minicard-requester"') == 1
        assert request('POST', picker_path, {'field': 'requester-remove', 'value': login['id']}, cookie=owner)[0] == 200
        assert b'class="card-requester">owner</span>' not in opened()
        assert b'class="member minicard-requester"' not in shown()
        def linked_requester_fixture(sql, params=()):
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                        con.execute(sql, params)

        card_set(cardNumber=7)
        assert b'class="card-number"' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardNumberOnMinicard': True}}])[0] == 200
        assert b'class="card-number" role="img" aria-label="Card number: #7">#7' in shown()
        linked_requester_fixture("UPDATE boards SET settings_json=json_set(settings_json,'$.key','DEV') WHERE id=?", (board_id,))
        assert b'class="card-number" role="img" aria-label="Card number: DEV-7">DEV-7' in shown()
        linked_requester_fixture(
            "INSERT INTO cards(id,boardId,swimlaneId,listId,title,userId,createdAt,modifiedAt,dateLastActivity,requestedBy,extra_json) "
            "SELECT 'requester-source',boardId,swimlaneId,listId,'Source',userId,createdAt,modifiedAt,dateLastActivity,?,? "
            "FROM cards WHERE id=?", ('Linked <requester>', json.dumps({'requesters': [login['id']]}), card_id))
        linked_requester_fixture("INSERT INTO card_dependencies(cardId,targetCardId,type,color,icon) "
                                 "VALUES(?,'requester-source','blocks','#123456','chain')", (card_id,))
        assert b'class="badge badge-state-image-only minicard-dependencies" role="img" aria-label="Dependencies: 1"' in shown()
        assert b'style="color:#123456"><i class="fa fa-link"' in shown()
        linked_requester_fixture("UPDATE card_dependencies SET icon='chain-broken' WHERE cardId=?", (card_id,))
        assert b'style="color:#123456"><i class="fa fa-chain-broken"' in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsDependenciesOnMinicard': False}}])[0] == 200
        assert b'minicard-dependencies' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsDependenciesOnMinicard': True}}])[0] == 200
        linked_requester_fixture("DELETE FROM card_dependencies WHERE cardId=? AND targetCardId='requester-source'", (card_id,))
        card_set(parentId='requester-source')
        for mode in ('prefix', 'subtext'):
            assert method('/boards/update', [{'_id': board_id}, {'$set': {'presentParentTask': mode + '-with-parent'}}])[0] == 200
            assert ('class="parent-%s" role="img" aria-label="Parent card: Source"' % mode).encode() in shown()
        card_set(parentId=None)
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'presentParentTask': 'no-parent'}}])[0] == 200
        linked_requester_fixture("UPDATE cards SET assignedBy='Linked assigner',cardNumber=8 WHERE id='requester-source'")
        card_set(type='cardType-linkedCard', linkedId='requester-source', requestedBy='Stale requester', assignedBy='Stale assigner')
        page = shown()
        assert b'class="js-linked-link"' in page and b'/requester-source" title="Linked card: Source" aria-label="Linked card: Source"' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLinkedCardOnMinicard': False}}])[0] == 200
        assert b'class="js-linked-link"' not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLinkedCardOnMinicard': True}}])[0] == 200
        assert page.count(b'Linked &lt;requester&gt;') == 2 and b'Stale requester' not in page
        assert page.count(b'class="card-number" role="img" aria-label="Card number: DEV-8">DEV-8') == 2
        assert page.count(b'Linked assigner') == 2 and b'Stale assigner' not in page
        assert b'class="card-requester">owner</span>' in opened()
        assert request('POST', picker_path, {'field': 'requester-remove', 'value': login['id']}, cookie=owner)[0] == 200
        assert b'class="member minicard-requester"' not in shown()
        assert request('POST', picker_path, {'field': 'requester-add', 'value': login['id']}, cookie=owner)[0] == 200
        assert shown().count(b'class="member minicard-requester"') == 2
        linked_requester_fixture("UPDATE cards SET archived=1 WHERE id='requester-source'")
        page = shown()
        assert b'Linked &lt;requester&gt;' not in page and b'Stale requester' not in page
        assert request('POST', picker_path, {'field': 'requester-remove', 'value': login['id']}, cookie=owner)[0] == 403
        card_set(type='cardType-linkedBoard', linkedId=board_id)
        page = shown()
        assert re.search(rb'class="js-linked-link"[^>]+aria-label="Board: [^"]+"', page)
        assert b'class="fa fa-folder" aria-hidden="true"' in page
        card_set(type='cardType-linkedBoard', linkedId='missing-board')
        assert b'class="js-linked-link"' not in shown()
        card_set(type='cardType-card', linkedId=None, requestedBy='', assignedBy='')
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardNumberOnMinicard': False}}])[0] == 200
        linked_requester_fixture("UPDATE boards SET settings_json=json_remove(settings_json,'$.key') WHERE id=?", (board_id,))
        linked_requester_fixture("DELETE FROM cards WHERE id='requester-source'")
        card_set(description='**Minicard preview**', locationAddress='Fallback & address', dateLastActivity='2026-03-21T12:00:00.000Z')
        page = shown()
        assert b'badge-state-image-only" role="img" aria-label="Description" title="**Minicard preview**" aria-description="**Minicard preview**"' in page
        assert b'class="minicard-location"' not in page and b'class="minicard-last-activity"' not in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {
            'allowsDescriptionTextOnMinicard': True, 'allowsLocationOnMinicard': True,
            'allowsActivitiesOnMinicard': True}}])[0] == 200
        page = shown()
        assert b'class="minicard-description-title"' in page and b'<strong>Minicard preview</strong>' in page
        assert b'badge-state-image-only" role="img" aria-label="Description" title="**Minicard preview**"' not in page
        assert b'aria-label="Location: Fallback &amp; address"' in page and b'aria-label="Last activity: 2026-03-21 12:00"' in page
        card_set(extra_json=json.dumps({'locations': [{'address': 'Current & address'}]}))
        page = shown()
        assert b'Current &amp; address' in page and b'Fallback &amp; address' not in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsDescriptionTitleOnMinicard': False}}])[0] == 200
        assert b'class="minicard-description-title"' not in shown() and b'<strong>Minicard preview</strong>' in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {
            'allowsDescriptionTitleOnMinicard': True, 'allowsDescriptionTextOnMinicard': False,
            'allowsLocationOnMinicard': False, 'allowsActivitiesOnMinicard': False}}])[0] == 200
        card_set(description='The card <b>text</b>', locationAddress=None, extra_json='{}')
        card_set(color=None, requestedBy='')
        flow_flags = ['allowsBlockedOnMinicard', 'allowsClassOfServiceOnMinicard',
                      'allowsMoscowOnMinicard', 'allowsWsjfOnMinicard']
        assert method('/boards/update', [{'_id': board_id}, {'$set': dict.fromkeys(flow_flags, True)}])[0] == 200
        card_set(extra_json=json.dumps({'flow': {'blocked': True, 'blockedReason': 'Await review',
                 'classOfService': 'expedite', 'moscow': 'must', 'wsjf': {
                     'businessValue': 5, 'timeCriticality': 3, 'riskReduction': 2, 'jobSize': 2}}}))
        flow_page = shown()
        for label in [b'Blocked: Await review', b'Class of service: Expedite', b'MoSCoW priority: Must have',
                      b'WSJF score: 5']:
            assert b'aria-label="' + label + b'"' in flow_page, label
        card_set(extra_json='{}')
        assert method('/boards/update', [{'_id': board_id}, {'$set': dict.fromkeys(flow_flags, False)}])[0] == 200
        assert b'js-card-collapse-toggle' in opened()
        assert method('setCardCollapsed', [True])[0] == 200 and b'card-details-collapsed' in opened()
        assert method('setCardCollapsed', ['yes'])[0] == 400
        assert method('setCardCollapsed', [False])[0] == 200 and b'card-details-collapsed' not in opened()
        # Card's hamburger: whether each kind may be dragged (setBoardDragging),
        # and Subtasks Settings' deposit - a board the caller may write, a list
        # of it. Negative: a stranger, an unknown kind, a board or list that
        # is not the caller's to use (SubtaskDepositBleed).
        page = shown()
        assert b'class="board-drag-settings"' in page and b'data-kind="subtask"' in page and b'js-field-deposit-board' in page
        assert method('setBoardDragging', [board_id, 'card', False])[0] == 200
        assert b'data-kind="card" aria-label' in shown()
        assert method('setBoardDragging', [board_id, 'card', False], cookie=stranger)[0] == 403
        assert method('setBoardDragging', [board_id, 'nope', False])[0] == 400
        assert method('setBoardDragging', [board_id, 'card', 'no'])[0] == 400
        assert method('setBoardDragging', [board_id, 'card', True])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'subtasksDefaultBoardId': board_id, 'subtasksDefaultListId': list_id}}])[0] == 200
        for bad in [{'subtasksDefaultBoardId': 'not-a-board'}, {'subtasksDefaultListId': 'no-such-list'},
                    {'subtasksDefaultBoardId': 'a"b'}, {'subtasksDefaultListId': 7}]:
            assert method('/boards/update', [{'_id': board_id}, {'$set': bad}])[0] == 403, bad
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='boards'").fetchone():
                    assert con.execute('SELECT subtasksDefaultBoardId,subtasksDefaultListId FROM boards WHERE id=?', (board_id,)).fetchone() == (board_id, list_id)
                    assert json.loads(con.execute('SELECT settings_json FROM boards WHERE id=?', (board_id,)).fetchone()[0])['allowsCardDragging'] is True
        status, subtask_response = method('addSubtaskCard', [card_id, 'Progress label fixture', False])
        assert status == 200, subtask_response
        subtask_id = subtask_response['result']
        assert method('setSubtaskDone', [card_id, subtask_id, True])[0] == 200
        assert b'minicard-subtask-progress" role="img" aria-label="Subtasks: 1/1"' in shown()
        linked_requester_fixture("DELETE FROM cards WHERE id=?", (subtask_id,))
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'subtasksDefaultBoardId': None}}])[0] == 200
        # The Rules need the shared store: here they say so, and write nothing.
        status, _, body, _ = request('POST', '/_methods/rules.createRule',
                                     [board_id, 'R', {'activityType': 'createCard'}, {'actionType': 'archive'}], cookie=owner, as_json=True)
        assert status == 501, body

        # Add card (board.pug's composer posts to /b/:id/cards): first or last in its list.
        status, _, page, _ = request('GET', route, cookie=owner)
        assert b'class="js-add-card list-header-plus-top"' in page and b'template class="js-card-composer-template"' in page
        assert ('action="/b/%s/cards"' % board_id).encode() in page and b'data-pop="list-menu"' in page
        for title, position in [('Top Card', 'top'), ('Bottom Card', 'bottom')]:
            status, headers, page, _ = request('POST', '/b/%s/cards' % board_id,
                                               {'listId': list_id, 'swimlaneId': lane, 'position': position, 'title': title},
                                               cookie=owner)
            assert status == 200 and b'class="board-wrapper' in page and title.encode() in page, (status, page[-300:])
            assert headers.get('X-Up-Location') == route
        cards = json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, list_id), headers=auth)[2])
        titles = [c['title'] for c in cards]
        assert titles[0] == 'Top Card' and titles[-1] == 'Bottom Card' and 'View Card' in titles, titles
        # Negative: no member, no title, no cookie, and an HTML4 form's POST all add nothing.
        status, _, _, _ = request('POST', '/b/%s/cards' % board_id, {'listId': list_id, 'swimlaneId': lane,
                                  'title': 'Stranger Card'}, cookie=stranger)
        assert status == 403, status
        status, _, _, _ = request('POST', '/b/%s/cards' % board_id, {'listId': list_id, 'swimlaneId': lane, 'title': ' '},
                                  cookie=owner)
        assert status == 400, status
        request('POST', '/b/%s/cards' % board_id, {'listId': list_id, 'swimlaneId': lane, 'title': 'Anonymous Card'})
        request('POST', '/b/%s/cards' % board_id, {'listId': list_id, 'swimlaneId': lane, 'title': 'Form Card',
                                                   'sessionId': token}, cookie=owner)
        cards = json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, list_id), headers=auth)[2])
        assert not {'Stranger Card', 'Anonymous Card', 'Form Card'} & {c['title'] for c in cards}, cards

        # The card title's editor (board.pug: POST /b/:id/cards/:cardId/title).
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert ('action="/b/%s/cards/%s/title"' % (board_id, card_id)).encode() in page
        status, headers, page, _ = request('POST', '/b/%s/cards/%s/title' % (board_id, card_id),
                                           {'title': 'Renamed Card'}, cookie=owner)
        assert status == 200 and b'Renamed Card' in page and b'js-card-details' in page, status
        assert headers.get('X-Up-Location') == '%s/%s' % (route, card_id)
        def card_title():
            cards = json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, list_id), headers=auth)[2])
            return [c['title'] for c in cards if c['_id'] == card_id][0]
        assert card_title() == 'Renamed Card'
        # Negative: no member and a card that is not on the board rename nothing.
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, card_id), {'title': 'Stranger'}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/cards/no-such-card/title' % board_id, {'title': 'X'}, cookie=owner)[0] == 404
        assert card_title() == 'Renamed Card'
        # A title may be cleared, as in WeKan's card details (2026-11-26: it is
        # an edit History keeps, card-clear-undo-redo; it used to be refused),
        # and is kept without the spaces around it.
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, card_id), {'title': '  '}, cookie=owner)[0] in (200, 303)
        assert card_title() == ''
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, card_id), {'title': '  Renamed Card  '}, cookie=owner)[0] in (200, 303)
        assert card_title() == 'Renamed Card'

        # Checklists (_cardsec_checklists.pug): add one, add items, check one, delete it.
        base = '/b/%s/cards/%s/checklists' % (board_id, card_id)
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'class="add-checklist-top js-open-inlined-form"' in page and ('action="%s"' % base).encode() in page
        status, _, page, _ = request('POST', base, {'title': '**Steps**'}, cookie=owner)
        assert status == 200 and b'<strong>Steps</strong>' in page
        def checklists():
            return json.loads(request('GET', '/api/boards/%s/cards/%s/checklists' % (board_id, card_id), headers=auth)[2])
        cl = [c for c in checklists() if c['title'] == '**Steps**'][0]
        with sqlite3.connect(database_paths[0]) as conn:
            conn.execute("UPDATE checklists SET showChecklistAtMinicard=1,dueAt='2026-11-20T15:00:00Z' WHERE id=?",
                         (cl['_id'],))
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsChecklistDueDateOnMinicard': True}}])[0] == 200
        assert b'class="minicard-checklist-due" role="img" aria-label="Due: 2026-11-20' in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsChecklistDueDateOnMinicard': False}}])[0] == 200
        assert b'minicard-checklist-due' not in shown()
        assert b'aria-expanded="true" aria-label="Collapse checklist: **Steps**"' in shown()
        assert method('setCollapsedCardSection', [card_id, 'checklist-' + cl['_id'], True])[0] == 200
        assert b'aria-expanded="false" aria-label="Expand checklist: **Steps**"' in shown()
        assert method('setCollapsedCardSection', [card_id, 'checklist-' + cl['_id'], False])[0] == 200
        badge_setting = 'allowsChecklistCountBadgeOnMinicard'
        badge_text = b'class="badge-text check-list-text"'
        assert badge_text not in shown()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {badge_setting: True}}])[0] == 200
        assert badge_text + b'>0/0</span>' in shown()
        for title in ['**First**', 'Second']:
            assert request('POST', '%s/%s/items' % (base, cl['_id']), {'title': title}, cookie=owner)[0] == 200
        cl = [c for c in checklists() if c['_id'] == cl['_id']][0]
        assert [i['title'] for i in cl['items']] == ['**First**', 'Second'], cl
        assert b'aria-valuenow="0" aria-label="**Steps**"' in shown()
        assert b'<strong>First</strong>' in opened()
        assert [match['id'] for match in search_cards('**first**')[1]] == [card_id]
        assert [match['id'] for match in search_cards('**steps**')[1]] == [card_id]
        first = cl['items'][0]['_id']
        status, _, page, _ = request('POST', '%s/%s/items/%s/toggle' % (base, cl['_id'], first), {}, cookie=owner)
        assert status == 200 and b'checklist-progress-bar-container' in page and b'50%' in page
        assert [i['isFinished'] for i in [c for c in checklists() if c['_id'] == cl['_id']][0]['items']] == [True, False]
        assert badge_text + b'>1/2</span>' in shown()
        assert b'role="img" aria-label="Checklists: 1/2"' in shown()
        second_toggle = '%s/%s/items/%s/toggle' % (base, cl['_id'], cl['items'][1]['_id'])
        assert request('POST', second_toggle, {}, cookie=owner)[0] == 200
        completed = shown()
        assert b'class="badge is-finished"' in completed and badge_text + b'>2/2</span>' in completed
        assert request('POST', second_toggle, {}, cookie=owner)[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {badge_setting: False}}])[0] == 200
        assert badge_text not in shown()
        # Negative: a non-member, another card's checklist and an empty title change nothing.
        assert request('POST', base, {'title': 'Stranger'}, cookie=stranger)[0] == 403
        assert request('POST', '%s/%s/items/%s/toggle' % (base, cl['_id'], first), {}, cookie=stranger)[0] == 403
        assert request('POST', '%s/%s/delete' % (base, cl['_id']), {}, cookie=stranger)[0] == 403
        other = '/b/%s/cards/%s/checklists' % (board_id, 'no-such-card')
        assert request('POST', '%s/%s/items' % (other, cl['_id']), {'title': 'X'}, cookie=owner)[0] == 404
        assert request('POST', base, {'title': ' '}, cookie=owner)[0] == 400
        assert [i['isFinished'] for i in [c for c in checklists() if c['_id'] == cl['_id']][0]['items']] == [True, False]
        # Delete, by the form and by WeKan's collection method.
        assert request('POST', '%s/%s/delete' % (base, cl['_id']), {}, cookie=owner)[0] == 200
        assert not [c for c in checklists() if c['_id'] == cl['_id']]
        request('POST', base, {'title': 'By method'}, cookie=owner)
        cl2 = [c for c in checklists() if c['title'] == 'By method'][0]['_id']
        status, _, body, _ = request('POST', '/_methods/%2Fchecklists%2Fremove', [{'title': 'By method'}],
                                     cookie=owner, as_json=True)
        assert status == 403 and 'only remove documents by ID' in json.loads(body)['reason'], 'negative: by ID only'
        status, _, body, _ = request('POST', '/_methods/%2Fchecklists%2Fremove', [{'_id': cl2}], cookie=stranger, as_json=True)
        assert status == 403 and [c for c in checklists() if c['_id'] == cl2], 'negative: a non-member removes nothing'
        status, _, body, _ = request('POST', '/_methods/%2Fchecklists%2Fremove', [{'_id': cl2}], cookie=owner, as_json=True)
        assert status == 200 and json.loads(body) == {'result': 1} and not [c for c in checklists() if c['_id'] == cl2]

        # Comments (_cardsec_comments.pug), with WeKan's comment capability:
        # Comment only may comment, No comments may not (boardRoleCapabilities.js).
        users = {u['username']: u['_id'] for u in json.loads(request('GET', '/api/users', headers=auth)[2])}
        for name, role in [('commenter', 'isCommentOnly'), ('silent', 'isNoComments'), ('worker', 'isWorker')]:
            status, _, body, _ = request('POST', '/api/boards/%s/members/%s/add' % (board_id, users[name]),
                                         {'action': 'add', 'isAdmin': False, role: True}, headers=auth, as_json=True)
            assert status == 200, body
        def cookie_of(name):
            cookies = request('POST', '/sign-in', {'username': name, 'password': 'test-password'})[3]
            return 'meteor_login_token=' + cookie_value(cookies, 'meteor_login_token')
        commenter, silent, worker = cookie_of('commenter'), cookie_of('silent'), cookie_of('worker')
        comments_path = '/b/%s/cards/%s/comments' % (board_id, card_id)
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert ('action="%s"' % comments_path).encode() in page
        status, _, page, _ = request('POST', comments_path, {'comment': '**Owner** <i>note</i>'}, cookie=owner)
        assert status == 200 and b'<strong>Owner</strong> &lt;i&gt;note&lt;/i&gt;' in page and b'<i>note</i>' not in page
        assert request('POST', comments_path, {'comment': 'From comment only'}, cookie=commenter)[0] == 200
        # Comment only may comment but not change the card.
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, card_id), {'title': 'X'}, cookie=commenter)[0] == 403
        # Negative: No comments, a non-member and an empty comment add nothing;
        # the No comments member gets no comment form.
        assert request('POST', comments_path, {'comment': 'From no comments'}, cookie=silent)[0] == 403
        assert b'js-new-comment-form' not in request('GET', '%s/%s' % (route, card_id), cookie=silent)[2]
        assert request('POST', comments_path, {'comment': 'From stranger'}, cookie=stranger)[0] == 403
        assert request('POST', comments_path, {'comment': '  '}, cookie=owner)[0] == 400
        texts = [c['comment'] for c in json.loads(request('GET', '/api/boards/%s/cards/%s/comments' % (board_id, card_id),
                                                          headers=auth)[2])]
        assert texts == ['**Owner** <i>note</i>', 'From comment only'], texts
        status, matches = search_cards('from comment only')
        assert status == 200 and matches == [{'id': card_id, 'title': 'Renamed Card', 'url': card_path}], matches
        assert search_cards('from comment only', stranger)[0] == 404

        # Only the author may change a comment on a restricted board.
        settings_url = '/api/boards/%s/cardSettings' % board_id
        comment_url = '/api/boards/%s/cards/%s/comments' % (board_id, card_id)
        comments = json.loads(request('GET', comment_url, headers=auth)[2])
        own, other = [comment_url + '/' + c['_id'] for c in comments]
        def restrict_comments(flag):
            return request('PUT', settings_url, {'restrictCommentEditing': flag}, headers=auth, as_json=True)[0]
        def revise_comment(url, text):
            return request('PUT', url, {'comment': text}, headers=auth, as_json=True)[0]
        def check_comment_controls(viewer, expected):
            html = request('GET', '%s/%s' % (route, card_id), cookie=viewer)[2]
            for entry in comments:
                for verb in ('edit', 'delete'):
                    path = (comments_path + '/' + entry['_id'] + '/' + verb).encode()
                    assert (path in html) == (entry['_id'] in expected), (path, expected)
        check_comment_controls(owner, {c['_id'] for c in comments})
        check_comment_controls(commenter, {comments[1]['_id']})
        check_comment_controls(silent, set())
        assert revise_comment(other, 'Moderated') == 200
        assert restrict_comments(True) == 200
        # The moderator's last edit is still in history, but the live board
        # now reserves it to the original author.
        status, _, reply, _ = request('POST', '/_methods/changeHistory.undoLast', [board_id], cookie=owner, as_json=True)
        assert status == 403 and b'not-authorized' in reply, (status, reply)
        assert restrict_comments('invalid') == 400
        assert revise_comment(other, 'Refused') == 403
        assert request('DELETE', other, headers=auth)[0] == 403
        assert json.loads(request('GET', other, headers=auth)[2])['comment'] == 'Moderated'
        check_comment_controls(owner, {comments[0]['_id']})
        check_comment_controls(commenter, {comments[1]['_id']})
        other_form = comments_path + '/' + comments[1]['_id']
        assert request('POST', other_form+'/edit', {'comment': 'Refused'}, cookie=owner)[0] == 403
        assert request('POST', other_form+'/delete', {}, cookie=owner)[0] == 403
        assert request('POST', other_form+'/edit', {'comment': 'Own revision'}, cookie=commenter)[0] == 200
        assert json.loads(request('GET', other, headers=auth)[2])['comment'] == 'Own revision'
        assert revise_comment(own, 'My edit') == 200
        assert revise_comment(own, texts[0]) == 200
        assert restrict_comments(False) == 200
        assert revise_comment(other, texts[1]) == 200
        print('PASS: native board setting protects comments from moderation while preserving author edits')

        # Add a list: the swimlane's Add list form (last), and weddy.js's
        # createListAfter after a given list (server/models/lists.js).
        page = request('GET', route, cookie=owner)[2]
        assert b'js-add-list-here' in page and b'js-add-list-inline-template' in page
        assert request('POST', '/b/%s/lists' % board_id, {'title': 'Done', 'swimlaneId': lane}, cookie=owner)[0] == 200
        def list_titles():
            return [l['title'] for l in json.loads(request('GET', '/api/boards/%s/lists' % board_id, headers=auth)[2])]
        assert list_titles()[-1] == 'Done', list_titles()
        status, _, body, _ = request('POST', '/_methods/createListAfter', [{'title': 'Doing', 'boardId': board_id,
                                     'swimlaneId': lane, 'afterListId': list_id, 'type': 'list'}], cookie=owner, as_json=True)
        assert status == 200 and json.loads(body)['result'], body
        assert list_titles() == ['Todo', 'Doing', 'Done'], list_titles()
        # Negative: a non-member, and a list to follow that is not on the board.
        assert request('POST', '/b/%s/lists' % board_id, {'title': 'Stranger', 'swimlaneId': lane}, cookie=stranger)[0] == 403
        status, _, body, _ = request('POST', '/_methods/createListAfter', [{'title': 'Lost', 'boardId': board_id,
                                     'afterListId': 'no-such-list'}], cookie=owner, as_json=True)
        assert status == 404, body
        assert 'Stranger' not in list_titles() and 'Lost' not in list_titles()
        # weddy.js's user and session looks, with the cookie only.
        status, _, body, _ = request('GET', '/api/user', cookie=owner)
        assert status == 200 and json.loads(body)['username'] == 'owner', body
        assert request('GET', '/_session', cookie=owner)[0] == 200
        assert request('GET', '/_session')[0] == 401
        # Negative: the cookie opens no other REST route.
        assert request('GET', '/api/boards/%s' % board_id, cookie=owner)[0] == 401

        # The card's members (_cardsec_members.pug): the "+" and the pop-over of
        # board members, each a form that puts the member on the card or takes
        # them off, with the REST API's member checks and its activity.
        card_path = '/b/%s/cards/%s' % (board_id, card_id)
        def card_doc():
            return json.loads(request('GET', '/api/boards/%s/lists/%s/cards/%s' % (board_id, list_id, card_id),
                                      headers=auth)[2])
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'js-add-members' in page and b'data-pop="card-members"' in page
        assert ('action="%s/members/%s"' % (card_path, login['id'])).encode() in page
        status, _, page, _ = request('POST', '%s/members/%s' % (card_path, login['id']), {}, cookie=owner)
        assert status == 200 and b'card-member js-member' in page and card_doc()['members'] == [login['id']]
        status, _, page, _ = request('POST', '%s/members/%s' % (card_path, login['id']), {}, cookie=owner)
        assert status == 200 and card_doc()['members'] == [], 'the same form takes the member off again'
        # Negative: a user who is no member of the board cannot be put on the
        # card, and a non-member or Comment only changes nothing.
        assert request('POST', '%s/members/%s' % (card_path, users['stranger']), {}, cookie=owner)[0] == 400
        assert request('POST', '%s/members/%s' % (card_path, login['id']), {}, cookie=stranger)[0] == 403
        assert request('POST', '%s/members/%s' % (card_path, users['commenter']), {}, cookie=commenter)[0] == 403
        assert b'js-add-members' not in request('GET', '%s/%s' % (route, card_id), cookie=commenter)[2]
        assert card_doc()['members'] == []
        # The REST API's member route shares the write: on, off, and not a non-member.
        rest_member = '/api/boards/%s/lists/%s/cards/%s/members/%%s' % (board_id, list_id, card_id)
        assert request('POST', rest_member % users['commenter'], {}, headers=auth, as_json=True)[0] == 200
        assert card_doc()['members'] == [users['commenter']]
        assert request('DELETE', rest_member % users['commenter'], headers=auth)[0] == 200
        assert request('POST', rest_member % users['stranger'], {}, headers=auth, as_json=True)[0] == 400
        assert card_doc()['members'] == []

        # Labels (_cardsec_labels.pug): cardLabelsPopup puts a board label on
        # the card or takes it off; createLabelPopup, for a board admin, adds
        # one with the REST API's checks (PUT /api/boards/:id/labels, #5819).
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'js-add-labels' in page and b'data-pop="card-labels"' in page and b'data-pop="create-label"' in page
        status, _, page, _ = request('POST', '/b/%s/labels' % board_id, {'name': 'Urgent <x>', 'color': 'red', 'card': card_id},
                                     cookie=owner)
        assert status == 200 and b'card-details js-card-details' in page, 'back to the open card'
        found = re.findall(rb'/labels/([0-9a-f]+)" up-submit up-target="\.board-wrapper"><button class="card-label '
                           rb'card-label-selectable js-select-label card-label-(\w+)" type="submit">Urgent &lt;x&gt;<', page)
        assert len(found) == 1 and found[0][1] == b'red' and b'<x>' not in page, found
        urgent = found[0][0].decode()
        status, _, page, _ = request('POST', '%s/labels/%s' % (card_path, urgent), {}, cookie=owner)
        assert status == 200 and card_doc()['labelIds'] == [urgent]
        assert ('class="card-label card-label-red" data-label="%s"' % urgent).encode() in page
        assert request('POST', '%s/labels/%s' % (card_path, urgent), {}, cookie=owner)[0] == 200
        assert card_doc()['labelIds'] == [], 'the same form takes it off again'
        # The REST route shares the write: the same name and color is the same label.
        status, _, body, _ = request('PUT', '/api/boards/%s/labels' % board_id, {'label': {'name': 'Urgent <x>', 'color': 'red'}},
                                     headers=auth, as_json=True)
        assert status == 200 and json.loads(body) == urgent, body
        # Negative: not a board admin (a Worker, a non-member), a color not of
        # the palette, a label of no board, and a non-member's card change.
        assert request('POST', '/b/%s/labels' % board_id, {'name': 'W', 'color': 'red'}, cookie=worker)[0] == 403
        assert b'data-pop="create-label"' not in request('GET', '%s/%s' % (route, card_id), cookie=worker)[2]
        assert request('POST', '/b/%s/labels' % board_id, {'name': 'S', 'color': 'red'}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/labels' % board_id, {'name': 'C', 'color': 'chartreuse'}, cookie=owner)[0] == 400
        assert request('POST', '%s/labels/no-such-label' % card_path, {}, cookie=owner)[0] == 404
        assert request('POST', '%s/labels/%s' % (card_path, urgent), {}, cookie=stranger)[0] == 403
        popup = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert popup.count(b'js-select-label') == 1 and card_doc()['labelIds'] == [], 'no label was added'

        # Dates (_cardsec_date.pug): a "+" for each date the board uses, the
        # date picker, and a set or a cleared date with its a-<field> activity.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        for kind in ['received', 'start', 'due', 'end']:
            assert ('class="card-label add-label js-%s-date"' % kind).encode() in page, kind
        assert b'data-pop="edit-date"' in page and b'selected-calendar-picker' in page
        dates = card_path + '/dates/'
        status, _, page, _ = request('POST', dates + 'due', {'at': '2099-12-31T17:00:00.000Z', 'delete': ''}, cookie=owner)
        assert status == 200 and b'js-edit-date card-date due-date' in page and b'2099-12-31 17:00' in page
        assert b'data-date="2099-12-31T17:00:00' in page
        # The minicard shows it, and opens the date picker for whoever may set it.
        board_page = request('GET', route, cookie=owner)[2]
        assert b'minicard-date minicard-date-due date due-date js-edit-date js-due-date' in board_page
        assert b'aria-label="Due: 2099-12-31 17:00"' in board_page
        assert b'data-pop="edit-date"' in board_page, 'the date picker without an opened card'
        assert request('POST', dates + 'start', {'at': '2099-12-30T17:00:00.000Z', 'delete': ''}, cookie=owner)[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'minicardFieldOrder': ['dueDate', 'startDate']}}])[0] == 200
        with sqlite3.connect(data / 'local/files/db/wekan.db') as con:
            stored = con.execute('SELECT settings_json FROM boards WHERE id=?', (board_id,)).fetchone()[0]
            order = json.loads(stored)['minicardFieldOrder']
            assert not {'atRisk', 'forecast', 'blocked', 'classOfService', 'moscow', 'wsjf', 'cardButtons'}.intersection(order), order
        reordered = request('GET', route, cookie=owner)[2]
        assert reordered.index(b'minicard-date-due') < reordered.index(b'minicard-date-start')
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'minicardFieldOrder': []}}])[0] == 200
        assert request('POST', dates + 'start', {'at': '', 'delete': '1'}, cookie=owner)[0] == 200
        worker_page = request('GET', route, cookie=worker)[2]
        readonly_due = re.search(rb'<span class="([^"]*\bminicard-date-due\b[^"]*)"[^>]*>.*?</span>', worker_page, re.S)
        assert readonly_due and b'aria-label="Due: 2099-12-31 17:00"' in readonly_due.group(0)
        assert b'js-due-date' not in worker_page and b'js-edit-date' not in readonly_due.group(1)
        assert request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsDueDateOnMinicard': False}, headers=auth,
                       as_json=True)[0] == 200
        assert b'minicard-date-due' not in request('GET', route, cookie=owner)[2], 'negative: not where the board hides it'
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsDueDate': False, 'allowsDueDateOnMinicard': True}}])[0] == 200
        assert b'minicard-date-due' in request('GET', route, cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsDueDate': True}}])[0] == 200
        assert request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsDueDateOnMinicard': True}, headers=auth,
                       as_json=True)[0] == 200
        status, _, page, _ = request('POST', dates + 'due', {'at': '', 'delete': '1'}, cookie=owner)
        assert status == 200 and b'js-due-date' in page and b'js-edit-date card-date due-date' not in page and b'2099-12-31' not in page
        # Negative: a date that is not one, a year of five digits, a kind that
        # is not a date, a Worker, a non-member, a date the board does not use.
        assert request('POST', dates + 'due', {'at': 'tomorrow'}, cookie=owner)[0] == 400
        assert request('POST', dates + 'due', {'at': '12345-01-01T00:00:00.000Z'}, cookie=owner)[0] == 400
        assert request('POST', dates + 'title', {'at': '2099-12-31T17:00:00.000Z'}, cookie=owner)[0] == 404
        assert request('POST', dates + 'start', {'at': '2099-12-31T17:00:00.000Z'}, cookie=worker)[0] == 403
        assert b'data-pop="edit-date"' not in request('GET', '%s/%s' % (route, card_id), cookie=worker)[2]
        assert request('POST', dates + 'start', {'at': '2099-12-31T17:00:00.000Z'}, cookie=stranger)[0] == 403
        assert request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsEndDate': False}, headers=auth,
                       as_json=True)[0] == 200
        assert request('POST', dates + 'end', {'at': '2099-12-31T17:00:00.000Z'}, cookie=owner)[0] == 403
        assert b'card-details-item-end' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsEndDate': True}, headers=auth,
                       as_json=True)[0] == 200
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert not re.search(rb'class="(?:[^" ]+ )*card-date(?: |")', page), 'no date was set'

        # Swimlanes (swimlaneHeader.jade): the "+" opens swimlaneAddPopup, a
        # swimlane below or above the chosen one, and the caret folds one for
        # this user only (setSwimlaneCollapsedState).
        def lane_titles():
            return [l['title'] for l in json.loads(request('GET', '/api/boards/%s/swimlanes' % board_id, headers=auth)[2])]
        page = request('GET', route, cookie=owner)[2]
        assert b'js-open-add-swimlane-menu' in page and b'data-pop="add-swimlane"' in page and b'js-collapse-swimlane' in page
        first = lane_titles()[0]
        assert request('POST', '/b/%s/swimlanes' % board_id, {'title': 'Below', 'after': lane, 'placement': 'below'},
                       cookie=owner)[0] == 200
        assert request('POST', '/b/%s/swimlanes' % board_id, {'title': 'Above', 'after': lane, 'placement': 'above'},
                       cookie=owner)[0] == 200
        assert lane_titles() == ['Above', first, 'Below'], lane_titles()
        # Negative: a non-member, an empty title, a swimlane of no board.
        assert request('POST', '/b/%s/swimlanes' % board_id, {'title': 'S', 'after': lane}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/swimlanes' % board_id, {'title': ' ', 'after': lane}, cookie=owner)[0] == 400
        assert request('POST', '/b/%s/swimlanes' % board_id, {'title': 'L', 'after': 'no-such-lane'}, cookie=owner)[0] == 404
        assert b'js-open-add-swimlane-menu' not in request('GET', route, cookie=commenter)[2]
        assert lane_titles() == ['Above', first, 'Below']
        status, _, body, _ = request('POST', '/_methods/setSwimlaneCollapsedState', [board_id, lane, True],
                                     cookie=owner, as_json=True)
        assert status == 200, body
        page = request('GET', route, cookie=owner)[2]
        assert ('class="swimlane swimlane-collapsed" data-swimlane="%s"' % lane).encode() in page
        assert ('id="swimlane-%s"' % lane).encode() not in page
        assert ('id="swimlane-%s"' % lane).encode() in request('GET', route, cookie=commenter)[2], 'folded for its user only'
        # Negative: a key that is not an id, a board the user cannot read, the wrong types.
        assert request('POST', '/_methods/setSwimlaneCollapsedState', [board_id, 'a"b', True], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setSwimlaneCollapsedState', [board_id, lane, True], cookie=stranger, as_json=True)[0] == 403
        assert request('POST', '/_methods/setSwimlaneCollapsedState', [board_id, lane, 'yes'], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setSwimlaneCollapsedState', [board_id, lane, False], cookie=owner, as_json=True)[0] == 200
        assert ('id="swimlane-%s"' % lane).encode() in request('GET', route, cookie=owner)[2], 'unfolded again'

        # Custom fields (_cardsec_customFields.pug): a field created from the
        # card's picker, put on the card, its value saved for its type, and
        # taken off again - with the REST API's field policy.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'js-open-custom-fields-settings' in page and b'data-pop="create-custom-field"' in page
        assert request('POST', '/b/%s/custom-fields' % board_id, {'name': 'Budget', 'type': 'currency', 'card': card_id},
                       cookie=owner)[0] == 200
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        field_id = re.search(rb'/custom-fields/([^/"]+)/toggle"', page).group(1).decode()
        fields = card_path + '/custom-fields/' + field_id
        assert request('POST', fields + '/toggle', {}, cookie=owner)[0] == 200
        status, _, page, _ = request('POST', fields, {'value': '123,45'}, cookie=owner)
        assert status == 200 and b'card-details-item-customfield' in page and b'>123.45<' in page, page[-400:]
        assert b'minicard-custom-fields' not in request('GET', route, cookie=owner)[2]
        edit_button = re.search(rb'data-edit-popup="(edit-custom-field-[0-9]+)"', page).group(1)
        assert b'data-pop="' + edit_button + b'"' in page
        assert ('data-field-id="%s"' % field_id).encode() in page
        assert b'name="name" required maxlength="200" value="Budget"' in page
        assert b'data-edit-popup=' not in request('GET', '%s/%s' % (route, card_id), cookie=commenter)[2]
        changes = [{'_id': field_id}, {'$set': {'name': 'Project & budget', 'showOnCard': True}}]
        assert method('/customFields/update', changes, cookie=commenter)[0] == 403
        assert method('/customFields/update', changes)[0] == 200
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'value="Project &amp; budget"' in page and b'name="showOnCard" checked' in page
        assert b'>123.45<' in page, 'editing the definition preserves the card value'
        assert method('/customFields/update', [{'_id': field_id}, {'$set': {'name': 'Budget'}}])[0] == 200
        def field_access(cookie=owner, **flags):
            return method('/customFields/update', [{'_id': field_id}, {'$set': flags}], cookie=cookie)[0]

        assert field_access(silent, readOnly=True) == 403
        assert field_access(readOnly=True) == 200
        assert b'name="readOnly" checked' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        member_page = request('GET', '%s/%s' % (route, card_id), cookie=silent)[2]
        assert b'>123.45<' in member_page and b'js-edit-card-custom-field-value' not in member_page
        assert (fields + '/toggle').encode() not in member_page
        assert request('POST', fields, {'value': '30'}, cookie=silent)[0] == 403
        assert field_access(adminOnly=True) == 200
        assert b'name="adminOnly" checked' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'>123.45<' not in request('GET', '%s/%s' % (route, card_id), cookie=silent)[2]
        assert field_access(adminOnly=False, readOnly=False) == 200
        assert b'>123.45<' in request('GET', '%s/%s' % (route, card_id), cookie=silent)[2]
        allow_mini = [{'_id': board_id}, {'$set': {'allowsCustomFieldsOnMinicard': True}}]
        assert method('/boards/update', allow_mini)[0] == 200
        assert field_access(cardKinds=['story', 'invalid']) == 400
        assert field_access(cardKinds=['story']) == 200
        scoped = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'data-card-kind="story" checked' in scoped and b'>123.45<' not in scoped
        assert (fields + '/toggle').encode() not in scoped
        assert b'minicard-custom-field">' not in request('GET', route, cookie=owner)[2]
        assert request('POST', fields, {'value': '30'}, cookie=owner)[0] == 404
        kind_path = card_path + '/kind'
        assert b'data-pop="card-kind"' in scoped
        assert request('POST', kind_path, {'kind': 'invalid'}, cookie=owner)[0] == 400
        assert request('POST', kind_path, {'kind': 'story'}, cookie=commenter)[0] == 403
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Story reference', 'type': 'number', 'card': card_id}, cookie=owner)[0] == 200
        definitions = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        reference = re.search(rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Story reference', definitions)
        assert reference
        reference_delete, reference_id = (part.decode() for part in reference.groups())
        assert method('/customFields/update', [{'_id': reference_id}, {'$set': {'cardKinds': ['story']}}])[0] == 200
        for _ in range(2):
            assert request('POST', kind_path, {'kind': 'story'}, cookie=owner)[0] == 200
        story_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'<option value="story" selected>' in story_page and b'>123.45<' in story_page
        assert b'class="badge card-kind-badge" role="img" aria-label="Story" title="Story"' in story_page
        assert story_page.count(('data-field="%s"' % reference_id).encode()) == 1
        reference_value = card_path + '/custom-fields/' + reference_id
        assert request('POST', reference_value, {'value': '6.25'}, cookie=owner)[0] == 200
        assert method('/customFields/update', [{'_id': reference_id}, {'$set': {'showSumAtTopOfList': True}}])[0] == 200
        totals_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'name="showSumAtTopOfList" checked' in totals_page and b'&#8721; 6.25' in totals_page
        with sqlite3.connect(data / 'local/files/db/wekan.db') as con:
            list_card_count, = con.execute(
                'SELECT count(*) FROM cards WHERE boardId=? AND listId=? AND swimlaneId=? '
                'AND archived=0 AND deletedAt IS NULL', (board_id, list_id, lane)).fetchone()
        assert list_card_count >= 3, 'the list includes the cards added earlier in this test'
        numeric_title = ('(6.25&#8211;6.25, 1/%d)' % list_card_count).encode()
        assert numeric_title in totals_page
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='card_custom_field_values'").fetchone():
                    con.execute('UPDATE card_custom_field_values SET value=? WHERE cardId=? AND customFieldId=?',
                                ('not a number', card_id, reference_id))
        malformed = request('GET', route, cookie=owner)[2]
        assert b'&#8721; 0' in malformed and b'&#8211;' not in malformed.split(b'list-sum-badge', 1)[1].split(b'</span>', 1)[0]
        assert request('POST', reference_value, {'value': '6.25'}, cookie=owner)[0] == 200
        assert method('/customFields/update', [{'_id': reference_id}, {'$set': {'adminOnly': True}}])[0] == 200
        assert b'list-sum-badge' not in request('GET', route, cookie=silent)[2]
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Story target date', 'type': 'date', 'card': card_id}, cookie=owner)[0] == 200
        definitions = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        date_delete, date_id = (part.decode() for part in re.search(
            rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Story target date', definitions).groups())
        assert method('/customFields/update', [{'_id': date_id},
                      {'$set': {'cardKinds': ['story'], 'showSumAtTopOfList': True}}])[0] == 200
        assert request('POST', kind_path, {'kind': 'story'}, cookie=owner)[0] == 200
        date_path = card_path + '/custom-fields/' + date_id
        assert request('POST', date_path, {'at': '2099-01-03T12:00:00Z'}, cookie=owner)[0] == 200
        date_page = request('GET', route, cookie=owner)[2]
        date_badge = re.search(rb'<span class="list-sum-badge" title="Date range[^<]*</?[^>]*>[^<]*</time></span>', date_page)
        assert date_badge and ('(1/%d)' % list_card_count).encode() in date_badge[0] and b'>2099-01-03</time>' in date_badge[0]
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='card_custom_field_values'").fetchone():
                    con.execute('UPDATE card_custom_field_values SET value=? WHERE cardId=? AND customFieldId=?',
                                ('not a date', card_id, date_id))
        assert b'list-sum-badge" title="Date range' not in request('GET', route, cookie=owner)[2]
        assert request('POST', date_path, {'at': '2099-01-03T12:00:00Z'}, cookie=owner)[0] == 200
        assert re.search(rb'minicard-custom-field">[^<]*123[.,]45', request('GET', route, cookie=owner)[2])
        assert request('POST', kind_path, {'kind': 'task'}, cookie=owner)[0] == 200
        task_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'<option value="task" selected>' in task_page and b'>123.45<' not in task_page
        assert b'class="badge card-kind-badge" role="img" aria-label="Task" title="Task"' in task_page
        assert b'&#8721; 0' in task_page and b'&#8721; 6.25' not in task_page
        assert b'list-sum-badge" title="Date range' not in task_page
        assert request('POST', date_delete, {}, cookie=owner)[0] == 200
        assert request('POST', kind_path, {'kind': ''}, cookie=owner)[0] == 200
        assert b'card-kind-badge' not in request('GET', route, cookie=owner)[2]
        assert request('POST', reference_delete, {}, cookie=owner)[0] == 200
        assert field_access(cardKinds=[]) == 200
        assert b'>123.45<' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        mini_fields = request('GET', route, cookie=owner)[2]
        assert re.search(rb'minicard-custom-field">[^<]*123[.,]45', mini_fields), re.findall(rb'minicard-custom-field[^<]*', mini_fields)
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCustomFieldsOnMinicard': False}}])[0] == 200
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Currency check', 'type': 'currency', 'card': card_id}, cookie=owner)[0] == 200
        definitions = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        check_delete, check_id = (part.decode() for part in re.search(
            rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Currency check', definitions).groups())
        check_path = card_path + '/custom-fields/' + check_id
        assert request('POST', check_path + '/toggle', {}, cookie=owner)[0] == 200
        assert request('POST', check_path, {'value': '12.50'}, cookie=owner)[0] == 200
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='custom_fields'").fetchone():
                    con.execute("UPDATE custom_fields SET settings_json=json_object('extra','keep') WHERE id=?", (check_id,))
        change_currency = [{'_id': check_id}, {'$set': {'settings.currencyCode': 'JPY'}}]
        assert method('/customFields/update', change_currency, cookie=silent)[0] == 403
        assert method('/customFields/update', [{'_id': check_id}, {'$set': {'settings.currencyCode': 'invalid'}}])[0] == 400
        assert method('/customFields/update', change_currency)[0] == 200
        currency_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'value="JPY" selected' in currency_page and b'>12.5 JPY<' in currency_page
        definition = json.loads(request('GET', '/api/boards/%s/custom-fields/%s' % (board_id, check_id), headers=auth)[2])
        assert definition['settings'] == {'extra': 'keep', 'currencyCode': 'JPY'}
        assert request('POST', check_delete, {}, cookie=owner)[0] == 200
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Template check', 'type': 'stringtemplate', 'card': card_id}, cookie=owner)[0] == 200
        definitions = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        template_delete, template_id = (part.decode() for part in re.search(
            rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Template check', definitions).groups())
        assert b'data-template-setting="stringtemplateFormat"' in definitions
        assert b'data-template-setting="stringtemplateSeparator"' in definitions
        template_path = card_path + '/custom-fields/' + template_id
        assert request('POST', template_path + '/toggle', {}, cookie=owner)[0] == 200
        assert request('POST', template_path, [('value', 'one'), ('value', 'two')], cookie=owner)[0] == 200
        template_settings = {'settings.stringtemplateFormat': '[%{value}]', 'settings.stringtemplateSeparator': ' / '}
        assert method('/customFields/update', [{'_id': field_id}, {'$set': template_settings}])[0] == 400
        assert method('/customFields/update', [{'_id': template_id}, {'$set': template_settings}], cookie=silent)[0] == 403
        assert method('/customFields/update', [{'_id': template_id}, {'$set': template_settings}])[0] == 200
        template_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'>[one] / [two]<' in template_page
        assert method('/customFields/update', [{'_id': template_id},
                      {'$set': {'settings.stringtemplateSeparator': ''}}])[0] == 200
        assert b'>[one][two]<' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert request('POST', template_path, [('value', 'a + é'), ('value', '%{card.title}')], cookie=owner)[0] == 200
        context_format = '%{board.title}:%{CARD.TITLE}:%{list.title}:%{swimlane.title}:%{value|urlencode}:%{unknown}'
        assert method('/customFields/update', [{'_id': template_id}, {'$set': {
            'settings.stringtemplateFormat': context_format, 'settings.stringtemplateSeparator': ' / ', 'showOnCard': True}}])[0] == 200
        context_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        current_title = card_title()
        assert current_title == 'Renamed Card'
        prefix = ('View Board:%s:Todo:' % current_title).encode()
        assert prefix in context_page and b'a%20%2B%20%C3%A9:%{unknown}' in context_page
        assert b'%25%7Bcard.title%7D:%{unknown}' in context_page
        assert method('/boards/update', allow_mini)[0] == 200
        mini_template = request('GET', route, cookie=owner)[2]
        template_fields = re.findall(rb'<div class="minicard-custom-field">(.*?)</div>', mini_template, re.S)
        assert any(prefix in field and b'a%20%2B%20%C3%A9:%{unknown}' in field and
                   b'%25%7Bcard.title%7D:%{unknown}' in field for field in template_fields)
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCustomFieldsOnMinicard': False}}])[0] == 200
        regex_expression = '$' + json.dumps(dict(regex='a{1}', replace='%{value}"'), separators=(',', ':'))
        alternate_format = '{%card.title}={%value|urlencode}{%unknown}' + regex_expression
        assert method('/customFields/update', [{'_id': template_id}, {'$set': {
            'settings.stringtemplateFormat': alternate_format}}])[0] == 200
        alternate_page = html.unescape(request('GET', '%s/%s' % (route, card_id), cookie=owner)[2].decode())
        assert 'Shop · Settings' in alternate_page
        assert current_title + '=a%20%2B%20%C3%A9{%unknown}%{value}" + é' in alternate_page
        assert current_title + '=%25%7Bcard.title%7D{%unknown}%{c%{value}"rd.title}' in alternate_page
        print('PASS: native String Template context, encoding and Regex replacement (%s SQLite)' % backend)
        assert request('POST', template_delete, {}, cookie=owner)[0] == 200
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Option check', 'type': 'dropdown', 'card': card_id}, cookie=owner)[0] == 200
        definitions = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        option_delete, option_id = (part.decode() for part in re.search(
            rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Option check', definitions).groups())

        def set_options(previous, items, cookie=owner):
            return method('/customFields/update', [{'_id': option_id},
                          {'$set': {'settings.dropdownItems': dict(previous=previous, items=items)}}], cookie=cookie)[0]

        assert set_options([], [dict(id='', name='Blue'), dict(id='', name='Red')]) == 200
        options_api = '/api/boards/%s/custom-fields/%s' % (board_id, option_id)
        options = json.loads(request('GET', options_api, headers=auth)[2])['settings']['dropdownItems']
        blue, red = ({'id': item['_id'], 'name': item['name']} for item in options)
        metadata = dict(openProjectHref='/api/v3/users/9', openProjectWeight='1.25')
        options[0].update(metadata)
        assert request('PUT', options_api, dict(settings=dict(dropdownItems=options)),
                       headers=auth, as_json=True)[0] == 200
        option_path = card_path + '/custom-fields/' + option_id
        assert request('POST', option_path + '/toggle', {}, cookie=owner)[0] == 200
        assert request('POST', option_path, {'value': blue['id']}, cookie=owner)[0] == 200
        replacement = [dict(id=blue['id'], name='Azure'), dict(id='', name='Green')]
        assert set_options([blue, red], replacement, cookie=silent) == 403
        assert set_options([blue, red], replacement) == 200
        assert set_options([blue, red], replacement) == 400
        options = json.loads(request('GET', options_api, headers=auth)[2])['settings']['dropdownItems']
        assert [(item['_id'], item['name']) for item in options[:1]] == [(blue['id'], 'Azure')]
        assert [item['name'] for item in options] == ['Azure', 'Green']
        assert options[0] == dict(_id=blue['id'], name='Azure', **metadata), options[0]
        assert set(options[1]) == {'_id', 'name'}, options[1]
        previous = [dict(id=item['_id'], name=item['name']) for item in options]
        assert set_options(previous, previous[::-1]) == 200
        reordered = json.loads(request('GET', options_api, headers=auth)[2])['settings']['dropdownItems']
        assert reordered == options[::-1], reordered
        export_status, _, export_body, _ = request(
            'GET', '/api/boards/%s/export?attachments=false' % board_id, headers=auth)
        assert export_status == 200, (export_status, export_body)
        exported_board = json.loads(export_body)
        exported_field = next(field for field in exported_board['customFields']
                              if field['_id'] == option_id)
        assert exported_field['settings']['dropdownItems'] == reordered, exported_field
        import_status, _, import_body, _ = request(
            'POST', '/api/boards/import',
            {'board': exported_board},
            headers=auth, as_json=True)
        assert import_status == 200, (import_status, import_body)
        imported_board = json.loads(import_body)['_id']
        import_status, _, import_body, _ = request(
            'GET', '/api/boards/%s/export?attachments=false' % imported_board, headers=auth)
        assert import_status == 200, (import_status, import_body)
        imported_export = json.loads(import_body)
        imported_field = next(field for field in imported_export['customFields']
                              if field['name'] == exported_field['name'])
        assert imported_field['_id'] != option_id, imported_field
        assert imported_field['settings']['dropdownItems'] == reordered, imported_field
        assignments = [(card['_id'], field['value']) for card in imported_export['cards']
                       for field in card.get('customFields', []) if field['_id'] == imported_field['_id']
                       and field['value'] is not None]
        assert len(assignments) == 1 and assignments[0][0] != card_id, assignments
        assert assignments[0][1] == blue['id'], assignments
        assert set_options(previous, previous) == 400
        current = previous[::-1]
        dropdown_db = data / 'local/files/db/wekan.db'
        with sqlite3.connect(dropdown_db) as con:
            con.execute('CREATE TRIGGER test_dropdown_reorder AFTER UPDATE OF sort '
                        'ON custom_field_dropdown_items BEGIN '
                        'UPDATE custom_field_dropdown_items SET sort=NEW.sort+10 '
                        'WHERE customFieldId=NEW.customFieldId AND id=NEW.id; END')
        try:
            assert set_options(current, previous) == 500
            unchanged = json.loads(request('GET', options_api, headers=auth)[2])['settings']['dropdownItems']
            assert unchanged == reordered, unchanged
        finally:
            with sqlite3.connect(dropdown_db) as con:
                con.execute('DROP TRIGGER test_dropdown_reorder')
        print('PASS: card dropdown reorder preserves metadata and rolls back a changed final order (%s SQLite)' % backend)
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'>Azure<' in page and b'data-option-id="' + blue['id'].encode() + b'" value="Azure"' in page
        assert set_options(current, []) == 200
        cleared = json.loads(request('GET', options_api, headers=auth)[2])['settings']
        assert cleared.get('dropdownItems') == [], cleared
        assert set_options([], [dict(id='', name='After clear')]) == 200
        rebuilt = json.loads(request('GET', options_api, headers=auth)[2])['settings']['dropdownItems']
        assert [item['name'] for item in rebuilt] == ['After clear'], rebuilt
        print('PASS: native dropdown can add choices again after clearing (%s SQLite)' % backend)
        assert request('POST', option_delete, {}, cookie=owner)[0] == 200
        timer_flags = [{'_id': board_id}, {'$set': {'allowsFlowtimeOnMinicard': True, 'allowsPomodoroOnMinicard': True}}]
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    con.execute("UPDATE cards SET extra_json=json_patch(extra_json,?) WHERE id=?", (json.dumps(dict(
                        flowStartAt='2026-01-01T10:00:00Z', flowInterruptions=2, pomodoroStartAt='2026-01-01T10:00:00Z',
                        pomodoroPhase='work', pomodoroCount=3)), card_id))
        timer_page = request('GET', route, cookie=owner)[2]
        assert b'badge minicard-flowtime' not in timer_page and b'badge minicard-pomodoro' not in timer_page
        assert method('/boards/update', timer_flags)[0] == 200
        timer_page = request('GET', route, cookie=owner)[2]
        assert b'2 interruptions' in timer_page and b'3 completed' in timer_page
        assert b'minicard-flowtime" role="img" aria-label="Flowtime: 2 interruptions"' in timer_page
        assert b'minicard-pomodoro" role="img" aria-label="Pomodoro: 3 completed"' in timer_page
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    con.execute("UPDATE cards SET extra_json=json_remove(extra_json,'$.flowStartAt','$.pomodoroPhase') WHERE id=?", (card_id,))
        stopped = request('GET', route, cookie=owner)[2]
        assert b'badge minicard-flowtime' not in stopped and b'badge minicard-pomodoro' not in stopped
        flow_path = card_path + '/flowtime/'
        assert request('POST', flow_path + 'start', {}, cookie=silent)[0] == 200
        assert request('POST', flow_path + 'start', {}, cookie=commenter)[0] == 403
        assert request('POST', flow_path + 'interrupt', {}, cookie=owner)[0] == 200
        active_flow = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'data-flow-start=' in active_flow and b'1 interruptions' in active_flow
        spent_rows = "SELECT count(*) FROM _wl_change_history WHERE json_extract(document,'$.cardId')=? " \
                     "AND json_extract(document,'$.newContent.field')='spentTime'"
        previous_spent_rows = 0
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='_wl_change_history'").fetchone():
                        previous_spent_rows = con.execute(spent_rows, (card_id,)).fetchone()[0]
                    con.execute("UPDATE cards SET spentTime=2,extra_json=json_set(extra_json,'$.flowStartAt',"
                                "strftime('%Y-%m-%dT%H:%M:%SZ','now','-1 hour')) WHERE id=?", (card_id,))
        for _ in range(2):
            assert request('POST', flow_path + 'stop', {}, cookie=owner)[0] == 200
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if not con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    continue
                hours, started = con.execute("SELECT spentTime,json_extract(extra_json,'$.flowStartAt') FROM cards WHERE id=?",
                                             (card_id,)).fetchone()
                assert 3 <= hours < 3.02 and started is None
                assert con.execute(spent_rows, (card_id,)).fetchone() == (previous_spent_rows + 1,)
        assert b'data-flow-start=' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsFlowtime': False}}])[0] == 200
        assert request('POST', flow_path + 'start', {}, cookie=owner)[0] == 403
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsFlowtime': True}}])[0] == 200
        pomodoro_path = card_path + '/pomodoro/'
        assert request('POST', pomodoro_path + 'start', {'minutes': '10'}, cookie=commenter)[0] == 403
        assert request('POST', pomodoro_path + 'start', {'minutes': '0'}, cookie=owner)[0] == 400
        assert request('POST', pomodoro_path + 'start', {'minutes': '10'}, cookie=owner)[0] == 200

        def pomodoro_form():
            timer = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
            end, started, phase = (part.decode() for part in re.search(
                rb'data-pomodoro-end="([^"]+)" data-started="([^"]+)" data-phase="([^"]+)"', timer).groups())
            return end, dict(started=started, phase=phase)

        def set_timer_start(delta, count=None):
            for db_path in database_paths:
                with sqlite3.connect(db_path) as con:
                    if not con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                        continue
                    if count is not None:
                        con.execute("UPDATE cards SET spentTime=2,extra_json=json_set(extra_json,'$.pomodoroCount',?) WHERE id=?",
                                    (count, card_id))
                    con.execute("UPDATE cards SET extra_json=json_set(extra_json,'$.pomodoroStartAt',"
                                "strftime('%Y-%m-%dT%H:%M:%SZ','now',?)) WHERE id=?", (delta, card_id))

        _, work = pomodoro_form()
        assert request('POST', pomodoro_path + 'advance', work, cookie=owner)[0] == 409
        set_timer_start('-11 minutes', 3)
        _, work = pomodoro_form()
        for _ in range(2):
            assert request('POST', pomodoro_path + 'advance', work, cookie=owner)[0] == 204
        deadline, rest = pomodoro_form()
        from datetime import datetime
        assert rest['phase'] == 'break'
        assert (datetime.fromisoformat(deadline.replace('Z', '+00:00')) -
                datetime.fromisoformat(rest['started'].replace('Z', '+00:00'))).total_seconds() == 900
        assert b'4 completed' in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        set_timer_start('-16 minutes')
        _, rest = pomodoro_form()
        assert request('POST', pomodoro_path + 'advance', rest, cookie=owner)[0] == 204
        assert request('POST', pomodoro_path + 'start', {'minutes': '10'}, cookie=owner)[0] == 200
        set_timer_start('-3 minutes')
        assert request('POST', pomodoro_path + 'stop', {}, cookie=owner)[0] == 200
        for db_path in database_paths:
            with sqlite3.connect(db_path) as con:
                if not con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                    continue
                hours, started = con.execute("SELECT spentTime,json_extract(extra_json,'$.pomodoroStartAt') FROM cards WHERE id=?",
                                             (card_id,)).fetchone()
                assert abs(hours - (2 + 13/60)) < 0.002 and started is None
                assert con.execute(spent_rows, (card_id,)).fetchone() == (previous_spent_rows + 3,)
        for term in ('123.45', '+123,450'):
            assert [match['id'] for match in search_cards(term)[1]] == [card_id]
        assert search_cards('123')[1] == []
        assert search_cards('1.2345e2')[1] == []
        def set_field_admin_only(value):
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='custom_fields'").fetchone():
                        con.execute('UPDATE custom_fields SET adminOnly=? WHERE id=?', (value, field_id))
        assert [match['id'] for match in search_cards('123.45', commenter)[1]] == [card_id]
        set_field_admin_only(1)
        assert search_cards('123.45', commenter) == (200, [])
        assert [match['id'] for match in search_cards('123.45')[1]] == [card_id]
        set_field_admin_only(0)
        # Negative: a value that is no number, a field of no board, a
        # non-member, a type that is not one, an empty name.
        assert request('POST', fields, {'value': '1.2.3'}, cookie=owner)[0] == 400
        assert request('POST', card_path + '/custom-fields/no-such-field', {'value': '1'}, cookie=owner)[0] == 404
        assert request('POST', fields, {'value': '9'}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/custom-fields' % board_id, {'name': 'X', 'type': 'script'}, cookie=owner)[0] == 400
        assert request('POST', '/b/%s/custom-fields' % board_id, {'name': ' ', 'type': 'text'}, cookie=owner)[0] == 400
        assert request('POST', '/b/%s/custom-fields' % board_id, {'name': 'S', 'type': 'text'}, cookie=stranger)[0] == 403
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'>123.45<' in page and page.count(b'js-select-field') == 1, 'nothing else was written'
        # The Filter sidebar's Advanced Filter (src/wladvf.pas): by the field's
        # name; one that does not parse keeps the last that did (?last=).
        from urllib.parse import quote
        shown = lambda q: ('data-card-id="%s"' % card_id).encode() in request('GET', route + '?' + q, cookie=owner)[2]
        assert shown('advanced=' + quote('Budget > 100')) and not shown('advanced=' + quote('Budget < 100'))
        assert shown('advanced=' + quote('Budget == 123.45')) and not shown('advanced=' + quote('not Budget == 123.45'))
        page = request('GET', route + '?advanced=' + quote('Budget <') + '&last=' + quote('Budget < 100'), cookie=owner)[2]
        assert ('data-card-id="%s"' % card_id).encode() not in page and b'data-applied="Budget &lt; 100"' in page
        assert b'class="js-field-advanced-filter" type="text" value="Budget &lt;"' in page, 'the typed one stays in the field'
        # Negative: no field of that name, a regex that does not compile, text
        # that is SQL - none filters, and none reaches the database as SQL.
        for bad in ("Nope == 1", "Budget == /(/", "Budget == x' OR 1=1 --", "' OR 1=1 --"):
            page = request('GET', route + '?advanced=' + quote(bad), cookie=owner)[2]
            assert ('data-card-id="%s"' % card_id).encode() in page and b'data-applied=""' in page, bad
        assert request('POST', fields + '/toggle', {}, cookie=owner)[0] == 200
        assert b'card-details-item-customfield' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        # The layout, the user's own (toggleCustomFieldsGrid).
        assert request('POST', '/_methods/toggleCustomFieldsGrid', [], cookie=owner, as_json=True)[0] == 200
        assert request('POST', '/_methods/toggleCustomFieldsGrid', [], as_json=True)[0] == 401

        # Delete a field from the picker without removing its values from a second board.
        assert request('POST', '/b/%s/custom-fields' % board_id,
                       {'name': 'Shared Budget', 'type': 'currency', 'card': card_id}, cookie=owner)[0] == 200
        picker_page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        confirmation = re.search(rb'action="([^"]+/custom-fields/([^/"]+)/delete)"><p>Shared Budget', picker_page)
        assert confirmation and b'js-confirm-delete-custom-field' in picker_page
        delete_path, shared_id = (part.decode() for part in confirmation.groups())
        assert b'js-confirm-delete-custom-field' not in request('GET', '%s/%s' % (route, card_id), cookie=commenter)[2]
        assert request('POST', delete_path, {}, cookie=commenter)[0] == 403
        assert request('POST', delete_path.replace('/cards/' + card_id, '/cards/missing'), {}, cookie=owner)[0] == 404
        other_board = json.loads(request('POST', '/api/boards', {'title': 'Shared field board', 'owner': login['id']},
                                         headers=auth, as_json=True)[2])
        other_id, other_lane = other_board['_id'], other_board['defaultSwimlaneId']
        other_list = json.loads(request('POST', '/api/boards/%s/lists' % other_id, {'title': 'Other list'},
                                        headers=auth, as_json=True)[2])['_id']
        other_card = json.loads(request('POST', '/api/boards/%s/lists/%s/cards' % (other_id, other_list),
                                        {'title': 'Other card', 'authorId': login['id'], 'swimlaneId': other_lane},
                                        headers=auth, as_json=True)[2])['_id']
        for db_path in database_paths:
            with closing(sqlite3.connect(db_path)) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='custom_fields'").fetchone():
                    break
        else:
            raise AssertionError('Board database unavailable')
        with sqlite3.connect(db_path) as con:
            con.execute('INSERT INTO custom_field_boards (customFieldId,boardId) VALUES (?,?)', (shared_id, other_id))
        for board_, card_, value_ in [(board_id, card_id, '4.20'), (other_id, other_card, '7.50')]:
            path = '/b/%s/cards/%s/custom-fields/%s' % (board_, card_, shared_id)
            assert request('POST', path + '/toggle', {}, cookie=owner)[0] == 200
            assert request('POST', path, {'value': value_}, cookie=owner)[0] == 200
        with sqlite3.connect(db_path) as con:
            con.execute('UPDATE board_members SET isAdmin=0 WHERE boardId=? AND userId=?', (other_id, login['id']))
        assert request('POST', delete_path, {}, cookie=owner)[0] == 403
        assert delete_path.encode() not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        with sqlite3.connect(db_path) as con:
            con.execute('UPDATE board_members SET isAdmin=1 WHERE boardId=? AND userId=?', (other_id, login['id']))
        assert request('POST', delete_path, {}, cookie=owner)[0] == 200
        assert request('POST', delete_path, {}, cookie=owner)[0] == 404
        with sqlite3.connect(db_path) as con:
            assert con.execute('SELECT boardId FROM custom_field_boards WHERE customFieldId=?', (shared_id,)).fetchall() == [(other_id,)]
            assert con.execute('SELECT cardId,CAST(value AS REAL) FROM card_custom_field_values WHERE customFieldId=?',
                               (shared_id,)).fetchall() == [(other_card, 7.5)]
        other_path = '/b/%s/cards/%s/custom-fields/%s/delete' % (other_id, other_card, shared_id)
        assert request('POST', other_path, {}, cookie=owner)[0] == 200
        with sqlite3.connect(db_path) as con:
            assert con.execute('SELECT 1 FROM custom_fields WHERE id=?', (shared_id,)).fetchone() is None
            assert con.execute('SELECT 1 FROM card_custom_field_values WHERE customFieldId=?', (shared_id,)).fetchone() is None

        rest_fields = '/api/boards/%s/custom-fields' % board_id
        status, _, reply, _ = request('POST', rest_fields, {'name': 'REST delete check', 'type': 'text'},
                                      headers=auth, as_json=True)
        assert status == 200
        rest_id = json.loads(reply)['_id']
        status, _, reply, _ = request('DELETE', rest_fields + '/' + rest_id, headers=auth)
        assert status == 200 and json.loads(reply) == {'_id': rest_id}

        # Attachments (_cardsec_attachments.pug): a file uploaded onto the card,
        # served by WeKan's file route - a raster image inline, anything else
        # as a download with nosniff - and deleted.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'js-add-attachment' in page and b'data-pop="card-attachments"' in page and b'id="pdf-viewer-slot"' in page
        dot_png = bytes.fromhex('89504e470d0a1a0a0000000d4948445200000001000000010806000000'
                                '1f15c4890000000d49444154789c6360000000000500010d0a2db40000000049454e44ae426082')
        status, _, page, _ = upload('dot.png', 'image/png', dot_png, owner)
        assert status == 200 and b'attachment-name">dot.png<' in page, page[-300:]
        assert b'class="minicard-attachment-name"' not in request('GET', route, cookie=owner)[2]
        assert b'minicard-attachment-count' not in request('GET', route, cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsBadgeAttachmentOnMinicard': True}}])[0] == 200
        count_page = request('GET', route, cookie=owner)[2]
        assert b'minicard-attachment-count" role="img" aria-label="Count of attachments: 1"' in count_page and b'class="badge-text">1</span>' in count_page
        assert b'minicard-attachment-name' not in count_page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsBadgeAttachmentOnMinicard': False}}])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsAttachmentListOnMinicard': True}}])[0] == 200
        assert b'class="minicard-attachment-name" role="img" aria-label="Attachments: dot.png"' in request('GET', route, cookie=owner)[2] and b' dot.png</div>' in request('GET', route, cookie=owner)[2]
        for day in range(1, 6):
            linked_requester_fixture(
                'INSERT INTO attachments(id,boardId,cardId,name,createdAt) VALUES(?,?,?,?,?)',
                (f'mini-new-{day}', board_id, card_id, f'New {day}', f'2099-01-0{day}T00:00:00Z'))
        names_page = request('GET', route, cookie=owner)[2]
        assert names_page.count(b'class="minicard-attachment-name"') == 5
        assert names_page.index(b' New 5</div>') < names_page.index(b' New 1</div>')
        assert b' dot.png</div>' not in names_page
        linked_requester_fixture("DELETE FROM attachments WHERE cardId=? AND id LIKE 'mini-new-%'", (card_id,))
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsAttachmentListOnMinicard': False}}])[0] == 200
        assert b'class="minicard-attachment-name"' not in request('GET', route, cookie=owner)[2]
        att = re.search(rb'data-attachment="([^"]+)"', page).group(1).decode()
        assert b'card-attachment-count' not in page
        for settings, expected in [({'allowsAttachmentCountOnCard': True}, True),
                                   ({'allowsAttachments': False}, False),
                                   ({'allowsAttachments': True}, True),
                                   ({'allowsAttachmentCountOnCard': False}, False)]:
            assert method('/boards/update', [{'_id': board_id}, {'$set': settings}])[0] == 200
            page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
            assert (b'card-attachment-count">(1)</span>' in page) == expected
            assert (b'card-attachmentGallery' in page) == (settings.get('allowsAttachments') is not False)
        status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s/original/dot.png' % att, cookie=owner)
        assert status == 200 and body == dot_png and headers.get('Content-Type') == 'image/png', headers
        assert headers.get('Content-Disposition', '').startswith('inline') and headers.get('X-Content-Type-Options') == 'nosniff'
        original_url = '/cdn/storage/attachments/%s/original/dot.png' % att
        assert headers['Cache-Control'] == 'private, no-cache'
        validator = {'If-None-Match': headers['ETag']}
        status, cached_headers, cached_body, _ = request('GET', original_url, cookie=owner, headers=validator)
        assert status == 304 and not cached_body and cached_headers['ETag'] == validator['If-None-Match']
        assert cached_headers['Vary'] == 'Cookie, Authorization, X-Auth-Token'
        assert request('GET', original_url, cookie=stranger, headers=validator)[0] == 404
        status, range_headers, partial, _ = request('GET', original_url, cookie=owner, headers={'Range': 'bytes=0-7'})
        assert status == 206 and partial == dot_png[:8]
        assert range_headers['Cache-Control'] == 'private, no-cache'
        etag = headers['ETag']
        for if_range, expected, expected_body in (
            (etag, 206, dot_png[:8]),
            ('W/' + etag, 200, dot_png),
            ('"stale"', 200, dot_png),
        ):
            status, _, attachment_bytes, _ = request(
                'GET', original_url, cookie=owner, headers={'Range': 'bytes=0-7', 'If-Range': if_range})
            assert (status, attachment_bytes) == (expected, expected_body)
        print('PASS: attachment If-Range validators (%s SQLite)' % backend)
        def png_chunk(kind, payload):
            return struct.pack('>I', len(payload)) + kind + payload + struct.pack('>I', zlib.crc32(kind + payload))
        large_png = (b'\x89PNG\r\n\x1a\n' + png_chunk(b'IHDR', struct.pack('>IIBBBBB', 640, 320, 8, 2, 0, 0, 0))
                     + png_chunk(b'IDAT', zlib.compress((b'\0' + b'\x33\x66\x99' * 640) * 320)) + png_chunk(b'IEND', b''))
        before = set(re.findall(rb'data-attachment="([^"]+)"', page))
        status, _, page, _ = upload('wide.png', 'image/png', large_png, owner)
        assert status == 200
        wide, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - before
        thumb_url = '/cdn/storage/attachments/%s/thumbnail' % wide.decode()
        status, headers, thumbnail, _ = request('GET', thumb_url, cookie=owner)
        assert status == 200
        assert headers['Cache-Control'] == 'private, no-cache' and headers['X-Content-Type-Options'] == 'nosniff'
        assert headers['Vary'] == 'Cookie, Authorization, X-Auth-Token'
        validator = {'If-None-Match': headers['ETag']}
        status, cached_headers, cached_body, _ = request('GET', thumb_url, cookie=owner, headers=validator)
        assert status == 304 and not cached_body and cached_headers['ETag'] == validator['If-None-Match']
        assert cached_headers['Cache-Control'] == 'private, no-cache'
        assert request('GET', thumb_url, cookie=stranger, headers=validator)[0] == 404
        webp = load_test_webp(server)
        if os.environ.get('WELITE_TEST_REQUIRE_WEBP') == '1' or (
                sys.platform == 'win32' and server.with_name('libwebp.dll').is_file()):
            assert webp is not None, 'Could not load the required WebP codec'
        if webp:
            webp.WebPGetInfo.argtypes = (ctypes.c_char_p, ctypes.c_size_t,
                                        ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int))
            def webp_size(data):
                w, h = ctypes.c_int(), ctypes.c_int()
                assert webp.WebPGetInfo(data, len(data), ctypes.byref(w), ctypes.byref(h)) == 1
                return w.value, h.value
            assert headers['Content-Type'] == 'image/webp' and webp_size(thumbnail) == (512, 256)
            before = set(re.findall(rb'data-attachment="([^"]+)"', page))
            status, _, page, _ = upload('preview.webp', 'image/webp', thumbnail, owner)
            assert status == 200
            webp_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - before
            status, headers, converted, _ = request('GET', '/cdn/storage/attachments/%s/thumbnail' % webp_id.decode(), cookie=owner)
            assert status == 200 and headers['Content-Type'] == 'image/webp' and webp_size(converted) == (512, 256)
            assert request('POST', '%s/attachments/%s/delete' % (card_path, webp_id.decode()), {}, cookie=owner)[0] == 200
            print('PASS: WebP decode and encode over HTTP (%s SQLite)' % backend)
        else:
            assert headers['Content-Type'] == 'image/png'
            assert thumbnail.startswith(b'\x89PNG\r\n\x1a\n') and struct.unpack('>II', thumbnail[16:24]) == (512, 256)
        assert request('GET', thumb_url, cookie=stranger)[0] == 404
        assert request('POST', '%s/attachments/%s/delete' % (card_path, wide.decode()), {}, cookie=owner)[0] == 200
        bmp = (struct.pack('<2sIHHI', b'BM', 78, 0, 0, 54) + struct.pack('<IiiHHIIiiII', 40, 3, 2, 1, 24, 0, 24, 0, 0, 0, 0)
               + (b'\x99\x66\x33' * 3 + b'\x00' * 3) * 2)
        status, _, page, _ = upload('small.bmp', 'image/bmp', bmp, owner)
        assert status == 200
        bmp_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
        bmp_thumb = '/cdn/storage/attachments/%s/thumbnail' % bmp_id.decode()
        assert ('src="%s"' % bmp_thumb).encode() in page
        status, headers, thumbnail, _ = request('GET', bmp_thumb, cookie=owner)
        assert status == 200
        if webp:
            assert headers['Content-Type'] == 'image/webp' and webp_size(thumbnail) == (3, 2)
        else:
            assert headers['Content-Type'] == 'image/png' and struct.unpack('>II', thumbnail[16:24]) == (3, 2)
        assert request('POST', '%s/attachments/%s/delete' % (card_path, bmp_id.decode()), {}, cookie=owner)[0] == 200
        icon_png = (b'\x89PNG\r\n\x1a\n'
                    + png_chunk(b'IHDR', struct.pack('>IIBBBBB', 2, 1, 8, 6, 0, 0, 0))
                    + png_chunk(b'IDAT', zlib.compress(b'\x00' + bytes((255, 0, 0, 96)) * 2))
                    + png_chunk(b'IEND', b''))
        icon = struct.pack('<HHHBBBBHHII', 0, 1, 1, 2, 1, 0, 0, 1, 32, len(icon_png), 22) + icon_png
        for name, mime, icon_bytes, expected in (
            ('small.ico', 'image/vnd.microsoft.icon', icon, 200),
            ('truncated.ico', 'image/x-icon', icon[:-1], 302),
        ):
            status, _, page, _ = upload(name, mime, icon_bytes, owner)
            assert status == 200
            icon_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            icon_url = '/cdn/storage/attachments/' + icon_id.decode()
            status, _, thumbnail, _ = request('GET', icon_url + '/thumbnail', cookie=owner)
            assert status == expected, (mime, status)
            if expected == 200:
                assert (webp_size(thumbnail) if webp else struct.unpack('>II', thumbnail[16:24])) == (2, 1)
                assert request('GET', icon_url, cookie=owner)[2] == icon
            assert request('POST', '%s/attachments/%s/delete' % (card_path, icon_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: PNG-backed ICO thumbnails over HTTP (%s SQLite)' % backend)
        def workbook_previews():
            status, _, workbook, _ = request(
                'GET', '/api/boards/%s/exportExcel?fields=card-details,attachments' % board_id, cookie=owner)
            assert status == 200, (status, workbook[:500])
            with zipfile.ZipFile(io.BytesIO(workbook)) as bundle:
                return [bundle.read(name) for name in bundle.namelist() if name.startswith('xl/media/')]

        baseline_previews = workbook_previews()

        def new_workbook_previews():
            previews = workbook_previews()
            for earlier in baseline_previews:
                previews.remove(earlier)
            return previews

        pam_header = (b'P7\n# 16-bit image with opacity\nWIDTH 2\nHEIGHT 1\n'
                      b'DEPTH 4\nMAXVAL 1023\nTUPLTYPE RGB_ALPHA\nENDHDR\n')
        pam = pam_header + struct.pack('>8H', 1023, 0, 0, 256, 0, 1023, 0, 1023)
        monochrome = b'P7\nWIDTH 2\nHEIGHT 1\nDEPTH 1\nMAXVAL 1\nTUPLTYPE BLACKANDWHITE\nENDHDR\n\0\1'
        for payload, expected in (
            (pam, 200),
            (monochrome, 200),
            (pam[:-1], 302),
            (pam[:-2] + b'\x04\0', 302),
            (pam.replace(b'WIDTH 2', b'WIDTH 2\nWIDTH 2'), 302),
        ):
            status, _, page, _ = upload('small.pam', 'image/x-portable-arbitrarymap', payload, owner)
            assert status == 200
            pam_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            pam_url = '/cdn/storage/attachments/' + pam_id.decode()
            status, headers, thumbnail, _ = request('GET', pam_url + '/thumbnail', cookie=owner)
            assert status == expected, (status, expected, headers)
            if expected == 200:
                assert (webp_size(thumbnail) if webp else struct.unpack('>II', thumbnail[16:24])) == (2, 1)
                if payload == pam:
                    if webp:
                        decode = webp.WebPDecodeRGBAInto
                        decode.argtypes = (ctypes.c_char_p, ctypes.c_size_t, ctypes.c_void_p,
                                           ctypes.c_size_t, ctypes.c_int)
                        decode.restype = ctypes.c_void_p
                        pixels = ctypes.create_string_buffer(8)
                        assert decode(thumbnail, len(thumbnail), pixels, len(pixels), 8)
                        assert pixels.raw[3] == 64
                    else:
                        offset, chunks = 8, []
                        assert thumbnail[24:26] == bytes((8, 6))
                        while offset < len(thumbnail):
                            length, kind = struct.unpack_from('>I4s', thumbnail, offset)
                            if kind == b'IDAT':
                                chunks.append(thumbnail[offset + 8:offset + 8 + length])
                            offset += 12 + length
                        # The first pixel has no preceding bytes in any PNG filter.
                        assert zlib.decompress(b''.join(chunks))[1:5] == bytes((255, 0, 0, 64))
            assert [struct.unpack('>II', png[16:24]) for png in new_workbook_previews()] == (
                [(2, 1)] if expected == 200 else [])
            assert request('GET', pam_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, pam_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: PAM thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        pfm = b'PF\n1 2\n1.0\n' + struct.pack('>6f', 0, 1, 0, 1, 0, 0)
        for payload, expected in ((pfm, 200), (pfm[:-1], 404)):
            status, _, page, _ = upload('sample.pfm', 'application/octet-stream', payload, owner)
            assert status == 200
            pfm_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            pfm_url = '/cdn/storage/attachments/' + pfm_id.decode()
            status, headers, thumbnail, _ = request('GET', pfm_url + '/thumbnail', cookie=owner)
            assert status == expected, (status, expected, headers)
            if expected == 200:
                assert (webp_size(thumbnail) if webp else struct.unpack('>II', thumbnail[16:24])) == (1, 2)
                assert (pfm_url + '/thumbnail').encode() in page
            assert [struct.unpack('>II', png[16:24]) for png in new_workbook_previews()] == (
                [(1, 2)] if expected == 200 else [])
            assert request('GET', pfm_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, pfm_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: PFM thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        wbmp = b'\x00\x00\x81\x01\x02' + (b'\x80' + bytes(15) + b'\x80') * 2
        for payload, expected in ((wbmp, 200), (wbmp[:-1], 302), (b'\x01' + wbmp[1:], 302)):
            status, _, page, _ = upload('sample.wbmp', 'image/vnd.wap.wbmp', payload, owner)
            assert status == 200
            wbmp_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            wbmp_url = '/cdn/storage/attachments/' + wbmp_id.decode()
            status, _, thumbnail, _ = request('GET', wbmp_url + '/thumbnail', cookie=owner)
            assert status == expected
            if expected == 200:
                assert (webp_size(thumbnail) if webp else struct.unpack('>II', thumbnail[16:24])) == (129, 2)
            assert [struct.unpack('>II', png[16:24]) for png in new_workbook_previews()] == (
                [(129, 2)] if expected == 200 else [])
            assert request('GET', wbmp_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, wbmp_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: WBMP thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        if has_test_tiff():
            tiff = make_tiff(bytes((128,)), 1)
            for mime, payload, expected in (
                ('image/tiff', tiff, 200),
                ('image/x-tiff', make_tiff(zlib.compress(bytes((128,))), 8), 200),
                ('image/tiff', tiff[:-1], 302),
            ):
                status, _, page, _ = upload('sample.tiff', mime, payload, owner)
                assert status == 200
                tiff_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
                tiff_url = '/cdn/storage/attachments/' + tiff_id.decode()
                status, _, thumbnail, _ = request('GET', tiff_url + '/thumbnail', cookie=owner)
                assert status == expected, (status, expected, thumbnail)
                if expected == 200:
                    assert (webp_size(thumbnail) if webp else struct.unpack('>II', thumbnail[16:24])) == (1, 1)
                images = new_workbook_previews()
                assert len(images) == int(expected == 200)
                for png in images:
                    assert png.startswith(b'\x89PNG\r\n\x1a\n')
                    assert struct.unpack('>II', png[16:24]) == (1, 1)
                assert request('GET', tiff_url, cookie=owner)[2] == payload
                assert request('POST', '%s/attachments/%s/delete' % (card_path, tiff_id.decode()), {}, cookie=owner)[0] == 200
            print('PASS: TIFF thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        if has_test_gif():
            # A red pixel and a transparent pixel in the first frame; the
            # second frame paints both pixels green.
            gif = bytes.fromhex(
                '47494638396102000100800000ff000000ff00'
                '21f9040100000100'
                '2c0000000002000100000202440a00'
                '2c00000000020001000002024c0a003b'
            )
            for payload, expected in ((gif, 1), (gif[:34], 0)):
                status, _, page, _ = upload('animation.gif', 'image/gif', payload, owner)
                assert status == 200
                gif_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
                gif_url = '/cdn/storage/attachments/' + gif_id.decode()
                assert request('GET', gif_url + '/thumbnail', cookie=owner)[0] == (200 if expected else 302)
                images = new_workbook_previews()
                assert len(images) == expected
                for png in images:
                    assert struct.unpack('>II', png[16:24]) == (2, 1)
                    depth, color_type = png[24:26]
                    assert depth in (8, 16) and color_type in (2, 6), (depth, color_type)
                    chunks, offset, transparent = [], 8, None
                    while offset < len(png):
                        length, kind = struct.unpack_from('>I4s', png, offset)
                        chunk = png[offset + 8:offset + 8 + length]
                        if kind == b'IDAT':
                            chunks.append(chunk)
                        elif kind == b'tRNS':
                            transparent = chunk
                        offset += 12 + length
                    channels = 4 if color_type == 6 else 3
                    pixel_bytes = channels * (depth // 8)
                    row = bytearray(zlib.decompress(b''.join(chunks)))
                    # This fixture has one row, so the prior row is zero.
                    for i in range(1 + pixel_bytes, len(row)):
                        left = row[i - pixel_bytes]
                        predictor = (0, left, 0, left // 2, left)[row[0]]
                        row[i] = (row[i] + predictor) & 255
                    scale = 257 if depth == 16 else 1
                    samples = tuple(row[1:]) if depth == 8 else struct.unpack('>' + 'H' * (2 * channels), row[1:])
                    assert samples[:3] == (255 * scale, 0, 0)
                    if channels == 4:
                        assert samples[3] == 255 * scale and samples[7] == 0
                    else:
                        assert transparent == struct.pack('>HHH', *samples[3:])
                assert request('GET', gif_url, cookie=owner)[2] == payload
                assert request('POST', '%s/attachments/%s/delete' % (card_path, gif_id.decode()), {}, cookie=owner)[0] == 200
            print('PASS: GIF first-frame thumbnails and workbook previews (%s SQLite)' % backend)
        farbfeld = struct.pack('>8sII4H', b'farbfeld', 1, 1, 65535, 0, 0, 0x8080)
        for mime, payload, expected in (
            ('image/farbfeld', farbfeld, 200),
            ('image/x-farbfeld', farbfeld, 200),
            ('application/octet-stream', farbfeld, 200),
            ('image/farbfeld', farbfeld[:-1], 302),
            ('image/farbfeld', farbfeld + b'extra', 302),
            ('image/farbfeld', farbfeld[:8] + struct.pack('>I', 0xffffffff) + farbfeld[12:], 302),
        ):
            status, _, page, _ = upload('sample.ff', mime, payload, owner)
            assert status == 200
            ff_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            ff_url = '/cdn/storage/attachments/' + ff_id.decode()
            status, _, _, _ = request('GET', ff_url + '/thumbnail', cookie=owner)
            assert status == expected, (status, expected)
            images = new_workbook_previews()
            assert len(images) == int(expected == 200)
            for png in images:
                assert struct.unpack('>II', png[16:24]) == (1, 1)
                depth, kind = png[24:26]
                assert depth in (8, 16) and kind == 6
                chunks, offset = [], 8
                while offset < len(png):
                    length, chunk_kind = struct.unpack_from('>I4s', png, offset)
                    if chunk_kind == b'IDAT':
                        chunks.append(png[offset + 8:offset + 8 + length])
                    offset += 12 + length
                assert zlib.decompress(b''.join(chunks))[1:] == (
                    struct.pack('>4H', 65535, 0, 0, 0x8080) if depth == 16 else bytes((255, 0, 0, 128)))
            assert request('GET', ff_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, ff_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: farbfeld thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        xbm_header = b'#define sample_width 2\n#define sample_height 1\n'
        for mime, definition, expected in (
            ('image/x-xbitmap', b'static char sample_bits[] = {0x01};', 200),
            ('application/octet-stream', b'static short sample_bits[] = {0x0001,};', 200),
            ('image/x-xbitmap', b'static char sample_bits[] = {,0x01};', 302),
            ('image/x-xbitmap', b'static char sample_bits[] = {0x01}; /* comment */', 200),
            ('image/x-xbitmap', b'static char sample_bits[] = {0x01}; extra', 302),
            ('image/x-xbitmap', b'static char sample_bits[] = {0x01}; /* incomplete', 302),
        ):
            payload = xbm_header + definition
            status, _, page, _ = upload('sample.XBM', mime, payload, owner)
            assert status == 200
            xbm_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            xbm_url = '/cdn/storage/attachments/' + xbm_id.decode()
            assert request('GET', xbm_url + '/thumbnail', cookie=owner)[0] == expected
            previews = new_workbook_previews()
            assert len(previews) == int(expected == 200)
            for png in previews:
                assert struct.unpack('>II', png[16:24]) == (2, 1)
            assert request('GET', xbm_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, xbm_id.decode()), {}, cookie=owner)[0] == 200
        oversized_xbm = b'#define sample_width 4096\n#define sample_height 2048\nstatic char sample_bits[] = {0x01};'
        status, _, page, _ = upload('sparse.xbm', 'image/x-xbitmap', oversized_xbm, owner)
        assert status == 200
        sparse_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
        sparse_url = '/cdn/storage/attachments/' + sparse_id.decode()
        assert request('GET', sparse_url + '/thumbnail', cookie=owner)[0] == 302
        assert new_workbook_previews() == []
        assert request('GET', sparse_url, cookie=owner)[2] == oversized_xbm
        assert request('POST', '%s/attachments/%s/delete' % (card_path, sparse_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: XBM thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        raster_header = (0x59a66a95, 1, 1, 24, 4, 1, 0, 0)
        raster = struct.pack('>8I', *raster_header) + bytes((0, 0, 255, 0))
        rgb = struct.pack('>8I', 0x59a66a95, 1, 1, 32, 4, 3, 0, 0) + bytes((0, 255, 0, 0))
        palette = bytes((0, 255, 0, 0, 0, 0))
        indexed = struct.pack('>8I', 0x59a66a95, 1, 1, 4, 2, 1, 1, len(palette)) + palette
        encoded = struct.pack('>8I', 0x59a66a95, 1, 1, 8, 3, 2, 1, len(palette)) + palette
        mono = struct.pack('>8I', 0x59a66a95, 1, 1, 1, 2, 0, 0, 0) + b'\x80\0'
        gray = struct.pack('>8I', 0x59a66a95, 1, 1, 8, 3, 2, 0, 0) + b'\x80\0\0'
        for name, mime, payload, expected in (
            ('sample.sunras', 'application/octet-stream', indexed + b'\x10\0', 200),
            ('mono.im1', 'application/octet-stream', mono, 200),
            ('gray.im8', 'application/octet-stream', gray, 200),
            ('sample.im1', 'application/octet-stream', raster, 200),
            ('sample.im8', 'application/octet-stream', raster, 200),
            ('sample.im24', 'application/octet-stream', raster, 200),
            ('sample.ras', 'image/x-ora-rasf', raster, 200),
            ('sample.ras', 'image/x-sun-raster', encoded + b'\x80\x01\x01', 200),
            ('sample.ras', 'image/x-sun-raster', indexed + b'\x20\0', 302),
            ('sample.ras', 'image/x-sun-raster', encoded + b'\x80\x02\x01', 302),
            ('sample.ras', 'image/x-sun-raster',
             struct.pack('>8I', 0x59a66a95, 4096, 2048, 8, 3, 2, 0, 0) + b'\x80\xff\x01', 302),
            ('sample.ras', 'image/x-sun-raster', encoded + b'\x01\0\x80', 302),
            ('sample.ras', 'image/x-sun-raster', raster, 200),
            ('sample.ras', 'application/octet-stream', rgb, 200),
            ('sample.ras', 'image/x-sun-rasterfile', raster[:-1], 302),
            ('sample.ras', 'image/x-sun-raster', raster + b'extra', 302),
        ):
            status, _, page, _ = upload(name, mime, payload, owner)
            assert status == 200
            raster_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            raster_url = '/cdn/storage/attachments/' + raster_id.decode()
            status, _, _, _ = request('GET', raster_url + '/thumbnail', cookie=owner)
            assert status == expected, (status, expected)
            images = new_workbook_previews()
            assert len(images) == int(expected == 200)
            for png in images:
                assert struct.unpack('>II', png[16:24]) == (1, 1)
                chunks, offset = [], 8
                while offset < len(png):
                    length, chunk_kind = struct.unpack_from('>I4s', png, offset)
                    if chunk_kind == b'IDAT':
                        chunks.append(png[offset + 8:offset + 8 + length])
                    offset += 12 + length
                depth, kind = png[24:26]
                assert depth in (8, 16) and kind in (2, 6), (depth, kind)
                rgb_pixel = {'mono.im1': [0, 0, 0], 'gray.im8': [128, 128, 128]}.get(name, [255, 0, 0])
                pixel = rgb_pixel + ([255] if kind == 6 else [])
                expected_pixel = bytes(pixel) if depth == 8 else struct.pack('>' + 'H' * len(pixel), *(v * 257 for v in pixel))
                actual_pixel = zlib.decompress(b''.join(chunks))[1:]
                assert actual_pixel == expected_pixel, (depth, kind, actual_pixel)
            assert request('GET', raster_url, cookie=owner)[2] == payload
            assert request('POST', '%s/attachments/%s/delete' % (card_path, raster_id.decode()), {}, cookie=owner)[0] == 200
        print('PASS: Sun raster thumbnails, workbook previews and original downloads (%s SQLite)' % backend)
        qoi = struct.pack('>4sIIBB', b'qoif', 1, 1, 4, 0) + bytes((255, 255, 0, 0, 96)) + bytes(7) + b'\x01'
        status, _, page, _ = upload('small.qoi', 'image/qoi', qoi, owner)
        assert status == 200
        qoi_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
        qoi_url = '/cdn/storage/attachments/' + qoi_id.decode()
        thumb = (qoi_url + '/thumbnail').encode()
        assert b'src="' + thumb + b'"' in page and b'data-src="' + thumb + b'"' in page
        status, headers, thumbnail, _ = request('GET', thumb.decode(), cookie=owner)
        assert status == 200
        if webp:
            assert headers['Content-Type'] == 'image/webp' and webp_size(thumbnail) == (1, 1)
        else:
            assert headers['Content-Type'] == 'image/png' and struct.unpack('>II', thumbnail[16:24]) == (1, 1)
        status, headers, original, _ = request('GET', qoi_url, cookie=owner)
        assert status == 200 and original == qoi and headers['Content-Disposition'].startswith('attachment')
        photo_action = '%s/attachments/%s' % (card_path, qoi_id.decode())
        status, _, page, _ = request('POST', photo_action + '/cover', {}, cookie=owner)
        assert status == 200 and b'class="minicard-cover"><img src="' + thumb + b'"' in page
        status, _, page, _ = request('POST', photo_action + '/background', {}, cookie=owner)
        background = b'background-image: url(' + thumb + b')'
        assert status == 200 and background in page and b'js-remove-background-image' in page
        assert background in request('GET', route, cookie=worker)[2]
        status, _, page, _ = request('POST', photo_action + '/background', {}, cookie=owner)
        assert status == 200 and background not in page
        assert request('POST', photo_action + '/delete', {}, cookie=owner)[0] == 200
        print('PASS: QOI gallery, cover, background, and original download (%s SQLite)' % backend)
        jpeg = base64.b64decode(
            '/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAgEBAQEBAUFBQUFBQYGBgYGBgYGBgYGBgYHBwcICAgHBwcGBgcH'
            'CAgICAkJCQgICAgJCQoKCgwMCwsODg4RERT/xABMAAEBAAAAAAAAAAAAAAAAAAAABwEBAQAAAAAAAAAAAAAAAAAABQcQAQAAAAAAAAAAAAAAAAAA'
            'AAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAEAAgDASIAAhEAAxEA/9oADAMBAAIRAxEAPwCOAL+Lf//Z')
        def oriented_jpeg(byte_order, orientation):
            encoding = '<' if byte_order == b'II' else '>'
            exif = (b'Exif\0\0' + byte_order + struct.pack(encoding + 'HIH', 42, 8, 1)
                    + struct.pack(encoding + 'HHIHHI', 0x112, 3, 1, orientation, 0, 0))
            return jpeg[:2] + b'\xff\xe1' + struct.pack('>H', len(exif) + 2) + exif + jpeg[2:]

        for mime, source, expected in [('image/jpeg', jpeg, (8, 4)),
                                       ('image/pjpeg', oriented_jpeg(b'II', 6), (4, 8)),
                                       ('image/jpeg', oriented_jpeg(b'MM', 8), (4, 8))]:
            status, _, page, _ = upload('photo.jpg', mime, source, owner)
            assert status == 200
            jpg_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            status, headers, thumbnail, _ = request('GET', '/cdn/storage/attachments/%s/thumbnail' % jpg_id.decode(), cookie=owner)
            assert status == 200, (status, headers)
            if webp:
                assert headers['Content-Type'] == 'image/webp' and webp_size(thumbnail) == expected
            else:
                assert headers['Content-Type'] == 'image/png' and struct.unpack('>II', thumbnail[16:24]) == expected
            assert request('POST', '%s/attachments/%s/delete' % (card_path, jpg_id.decode()), {}, cookie=owner)[0] == 200
        status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s/original/dot.png?download=true' % att, cookie=owner)
        assert status == 200 and headers.get('Content-Disposition', '').startswith('attachment'), headers
        rename = '/b/%s/cards/%s/attachments/%s/rename' % (board_id, card_id, att)
        assert b'class="js-attachment-rename"' in opened()
        assert request('POST', rename, {'name': 'new name'}, cookie=stranger)[0] == 403
        assert request('POST', rename, {'name': '../bad'}, cookie=owner)[0] == 400
        status, _, page, _ = request('POST', rename, {'name': 'new & name'}, cookie=owner)
        assert status == 200 and b'attachment-name">new &amp; name.png<' in page
        status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s?download=true' % att, cookie=owner)
        assert status == 200 and body == dot_png and 'new & name.png' in unquote(headers['Content-Disposition'])
        assert b'attachment-name">new &amp; name.png<' in opened()
        history_status, _, history_html, _ = request('GET', '/b/%s/history?card=%s&group=attachments' % (board_id, card_id), cookie=owner)
        assert history_status == 200 and b'new &amp; name.png' in history_html
        status, _, reply, _ = request('POST', '/_methods/changeHistory.undoLast', [board_id], cookie=owner, as_json=True)
        assert status == 200 and json.loads(reply)['result']['undone'] is True, (status, reply)
        assert b'attachment-name">dot.png<' in opened()
        status, _, reply, _ = request('POST', '/_methods/changeHistory.redoLast', [board_id], cookie=owner, as_json=True)
        assert status == 200 and json.loads(reply)['result']['redone'] is True, (status, reply)
        assert b'attachment-name">new &amp; name.png<' in opened()
        with sqlite3.connect(data / 'local/files/db/wekan.db') as conn:
            rename_row, = conn.execute(
                "SELECT id FROM _wl_change_history WHERE json_extract(document,'$.entityId')=? "
                "AND json_extract(document,'$.newContent.field')='name'", (att,)).fetchone()
        status, _, reply, _ = request('POST', '/_methods/changeHistory.undoLast', [board_id], cookie=owner, as_json=True)
        assert status == 200 and json.loads(reply)['result']['undone'] is True, (status, reply)
        status, _, reply, _ = request('POST', '/_methods/changeHistory.restore', [rename_row], cookie=owner, as_json=True)
        assert status == 200 and json.loads(reply)['result']['restored'] == 1, (status, reply)
        assert b'attachment-name">new &amp; name.png<' in opened()
        notes = b'x' * 70000 + '\nIndexed résumé\tquartz'.encode()
        status, _, page, _ = upload('notes.csv', 'text/csv', notes, owner)
        assert status == 200
        text_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
        assert [match['id'] for match in search_cards('résumé quartz')[1]] == [card_id]
        assert request('POST', '%s/attachments/%s/delete' % (card_path, text_id.decode()), {}, cookie=owner)[0] == 200
        assert search_cards('résumé quartz') == (200, [])
        for encoding, mark in [('utf-16-le', b'\xff\xfe'), ('utf-16-be', b'\xfe\xff')]:
            status, _, page, _ = upload('wide.txt', 'text/plain', mark + 'UTF-16\n🦊 quartz'.encode(encoding), owner)
            assert status == 200
            wide_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            assert [match['id'] for match in search_cards('🦊 quartz')[1]] == [card_id]
            assert request('POST', '%s/attachments/%s/delete' % (card_path, wide_id.decode()), {}, cookie=owner)[0] == 200
        def office_package(parts):
            package = io.BytesIO()
            with zipfile.ZipFile(package, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
                for path, xml in parts.items():
                    archive.writestr(path, xml)
            return package.getvalue()

        def docx(xml):
            return office_package({'word/document.xml': xml, 'word/header1.xml': '<text>unindexed header</text>'})

        word_ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
        document = (f'<n:document xmlns:n="{word_ns}"><n:body><n:p>'
                    '<n:r><n:t>Docu</n:t></n:r><n:r><n:t>ment</n:t><n:tab/>'
                    '<n:t>quartz &amp; résumé</n:t></n:r></n:p>'
                    '<n:p><n:r><n:t>second paragraph</n:t></n:r></n:p></n:body></n:document>')
        for mime, archive, query, expected in [
            ('application/vnd.openxmlformats-officedocument.wordprocessingml.document',
             docx(document), 'document quartz & résumé second paragraph', [card_id]),
            ('application/octet-stream',
             docx(document.replace(word_ns, 'http://purl.oclc.org/ooxml/wordprocessingml/main')),
             'document quartz', [card_id]),
            ('application/octet-stream',
             docx('<!DOCTYPE n:document>' + document), 'document quartz', []),
            ('application/octet-stream',
             docx(document.replace('quartz', 'quartz' + ' ' * (2 * 1024 * 1024))),
             'document quartz', []),
        ]:
            status, _, page, _ = upload('document.docx', mime, archive, owner)
            assert status == 200
            doc_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            assert [match['id'] for match in search_cards(query)[1]] == expected
            assert search_cards('unindexed header') == (200, [])
            assert request('GET', '/cdn/storage/attachments/' + doc_id.decode(), cookie=owner)[2] == archive
            assert request('POST', '%s/attachments/%s/delete' % (card_path, doc_id.decode()), {}, cookie=owner)[0] == 200
            assert search_cards(query) == (200, [])
        def slide(text):
            return ('<s:sld xmlns:s="http://schemas.openxmlformats.org/presentationml/2006/main" '
                    'xmlns:d="http://schemas.openxmlformats.org/drawingml/2006/main">'
                    '<s:cSld><s:spTree><s:sp><s:txBody><d:p><d:r>'
                    f'<d:t>{text}</d:t></d:r></d:p></s:txBody></s:sp></s:spTree></s:cSld></s:sld>')

        slides = office_package({
            'ppt/slides/slide10.xml': slide('tenth'),
            'ppt/slides/slide2.xml': slide('second'),
            'ppt/slides/slide1.xml': slide('first &amp; figures'),
            'ppt/notesSlides/notesSlide1.xml': slide('unindexed notes'),
        })
        pptx_type = 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
        for mime in (pptx_type, 'application/octet-stream'):
            status, _, page, _ = upload('presentation.pptx', mime, slides, owner)
            assert status == 200
            slide_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            term = 'first & figures second tenth'
            assert [match['id'] for match in search_cards(term)[1]] == [card_id]
            assert search_cards('unindexed notes') == (200, [])
            assert request('GET', '/cdn/storage/attachments/' + slide_id.decode(), cookie=owner)[2] == slides
            assert request('POST', '%s/attachments/%s/delete' % (card_path, slide_id.decode()), {}, cookie=owner)[0] == 200
            assert search_cards(term) == (200, [])
        sheet_ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'
        workbook = office_package({
            'xl/worksheets/sheet10.xml':
                f'<s:worksheet xmlns:s="{sheet_ns}"><s:sheetData><s:row><s:c t="inlineStr">'
                '<s:is><s:t>tenth sheet</s:t></s:is></s:c></s:row></s:sheetData></s:worksheet>',
            'xl/worksheets/sheet2.xml':
                f'<s:worksheet xmlns:s="{sheet_ns}"><s:sheetData><s:row><s:c t="str">'
                '<s:f>unindexed formula</s:f><s:v>cached output</s:v></s:c></s:row></s:sheetData></s:worksheet>',
            'xl/worksheets/sheet1.xml':
                f'<s:worksheet xmlns:s="{sheet_ns}"><s:sheetData><s:row><s:c t="s"><s:v>1</s:v></s:c>'
                '<s:c t="inlineStr"><s:is><s:r><s:t>in</s:t></s:r><s:r><s:t>line text</s:t></s:r></s:is></s:c>'
                '<s:c t="s"><s:v>98765</s:v></s:c></s:row></s:sheetData></s:worksheet>',
            'xl/sharedStrings.xml':
                f'<s:sst xmlns:s="{sheet_ns}"><s:si/><s:si><s:r><s:t>shared &amp; </s:t></s:r>'
                '<s:r><s:t>résumé</s:t></s:r></s:si><s:si><s:t>unreferenced string</s:t></s:si></s:sst>',
        })
        xlsx_type = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        for mime in (xlsx_type, 'application/octet-stream'):
            status, _, page, _ = upload('workbook.xlsx', mime, workbook, owner)
            assert status == 200
            workbook_id, = set(re.findall(rb'data-attachment="([^"]+)"', page)) - {att.encode()}
            term = 'shared & résumé inline text cached output tenth sheet'
            assert [match['id'] for match in search_cards(term)[1]] == [card_id]
            for absent in ('unindexed formula', 'unreferenced string', '98765'):
                assert search_cards(absent) == (200, [])
            assert request('GET', '/cdn/storage/attachments/' + workbook_id.decode(), cookie=owner)[2] == workbook
            assert request('POST', '%s/attachments/%s/delete' % (card_path, workbook_id.decode()), {}, cookie=owner)[0] == 200
            assert search_cards(term) == (200, [])
        check_pdf_search()
        status, _, page, _ = upload('page.html', 'text/html', b'<script>alert(1)</script>', owner)
        html_att = [a for a in re.findall(rb'data-attachment="([^"]+)"', page) if a.decode() != att][0].decode()
        status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s' % html_att, cookie=owner)
        assert status == 200 and headers.get('Content-Type') == 'application/octet-stream', 'negative: HTML is never shown'
        assert headers.get('Content-Disposition', '').startswith('attachment') and headers.get('X-Content-Type-Options') == 'nosniff'
        # An SVG is an image again (svgResponse.js): stored sanitized, served
        # sanitized again, inline, under a policy that lets nothing run or load.
        known = lambda page: [a.decode() for a in re.findall(rb'data-attachment="([^"]+)"', page)]
        evil = (b'<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4" onload="window.ran=1">'
                b'<script>window.ran=2</script><rect width="4" height="4" fill="#2b6cb0"/></svg>')
        before = known(request('GET', '%s/%s' % (route, card_id), cookie=owner)[2])
        status, _, page, _ = upload('evil.svg', 'image/svg+xml', evil, owner)
        assert status == 200, page[-300:]
        svg_att = [a for a in known(page) if a not in before][0]
        for query in ('', '?download=true'):
            status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s%s' % (svg_att, query), cookie=owner)
            assert status == 200 and headers.get('Content-Type') == 'image/svg+xml', headers
            assert "default-src 'none'" in headers.get('Content-Security-Policy', '') and 'sandbox' in headers['Content-Security-Policy']
            assert b'<rect width="4" height="4" fill="#2b6cb0"></rect>' in body and b'script' not in body and b'onload' not in body
        assert request('GET', '/cdn/storage/attachments/%s' % svg_att, cookie=owner)[1]['Content-Disposition'] == 'inline'
        assert ('data-pop="attachment-actions-%s"' % svg_att).encode() in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2], \
            'an image: a cover and a background'
        stored = [f for f in data.glob('**/attachme/**/*.bin') if b'#2b6cb0' in f.read_bytes()]
        assert stored and all(b'script' not in f.read_bytes() for f in stored), 'stored sanitized'
        # Negative: an SVG that is not well-formed is only downloaded, never shown.
        before = known(page)
        page = upload('broken.svg', 'image/svg+xml', b'<svg xmlns="http://www.w3.org/2000/svg"><g><script>x()</script></svg>', owner)[2]
        broken = [a for a in known(page) if a not in before][0]
        status, headers, body, _ = request('GET', '/cdn/storage/attachments/%s' % broken, cookie=owner)
        assert headers.get('Content-Type') == 'application/octet-stream' and headers['Content-Disposition'].startswith('attachment')
        assert ('data-pop="attachment-actions-%s"' % broken).encode() not in page, 'no image'
        for a in (svg_att, broken):
            assert request('POST', '%s/attachments/%s/delete' % (card_path, a), {}, cookie=owner)[0] == 200
        # Negative: no file to a non-member, nor without the cookie; no upload by
        # Comment only or a non-member; no delete by a non-member.
        assert request('GET', '/cdn/storage/attachments/%s' % att, cookie=stranger)[0] == 404
        assert request('GET', '/cdn/storage/attachments/%s' % att)[0] == 403
        assert upload('x.txt', 'text/plain', b'x', commenter)[0] == 403
        assert upload('x.txt', 'text/plain', b'x', stranger)[0] == 403
        assert request('POST', card_path + '/attachments', {'file': 'x'}, cookie=owner)[0] == 400, 'no file, no upload'
        assert request('POST', '%s/attachments/%s/delete' % (card_path, att), {}, cookie=stranger)[0] == 403
        assert request('POST', '%s/attachments/no-such/delete' % card_path, {}, cookie=owner)[0] == 404
        # attachmentActionsPopup: an image as the card's cover and the board's
        # background, and off again; nothing else is either.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert ('data-pop="attachment-actions-%s"' % att).encode() in page and b'js-add-background-image' in page
        assert ('data-pop="attachment-actions-%s"' % html_att).encode() not in page, 'only an image'
        cover_img = ('<div class="minicard-cover"><img src="/cdn/storage/attachments/%s/thumbnail"' % att).encode()
        background = ('style="background-image: url(/cdn/storage/attachments/%s); background-size: cover;"' % att).encode()
        status, _, page, _ = request('POST', '%s/attachments/%s/cover' % (card_path, att), {}, cookie=owner)
        assert status == 200 and cover_img in page and b'js-remove-cover' in page
        opened_cover = ('<img class="card-details-cover-image" src="/cdn/storage/attachments/%s/thumbnail"' % att).encode()
        assert opened_cover in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCoverAttachmentOnCard': False}}])[0] == 200
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert opened_cover not in page and cover_img in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCoverAttachmentOnCard': True}}])[0] == 200
        assert opened_cover in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCoverAttachmentOnMinicard': False}}])[0] == 200
        assert cover_img not in request('GET', route, cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCoverAttachmentOnMinicard': True}}])[0] == 200
        assert cover_img in request('GET', route, cookie=owner)[2]
        assert request('POST', '%s/attachments/%s/cover' % (card_path, att), {}, cookie=owner)[0] == 200
        assert cover_img not in request('GET', route, cookie=owner)[2], 'the same image again takes it off'
        status, _, page, _ = request('POST', '%s/attachments/%s/background' % (card_path, att), {}, cookie=owner)
        assert status == 200 and background in page and b'js-remove-background-image' in page
        assert background in request('GET', route, cookie=worker)[2], "the board's, for every member"
        # Negative: no HTML file as either, no background by a member who is
        # not an admin, nothing by a non-member, and no attachment of another card.
        assert request('POST', '%s/attachments/%s/cover' % (card_path, html_att), {}, cookie=owner)[0] == 400
        assert request('POST', '%s/attachments/%s/background' % (card_path, html_att), {}, cookie=owner)[0] == 400
        assert request('POST', '%s/attachments/%s/background' % (card_path, att), {}, cookie=worker)[0] == 403
        assert b'js-add-background-image' not in request('GET', '%s/%s' % (route, card_id), cookie=worker)[2]
        assert request('POST', '%s/attachments/%s/cover' % (card_path, att), {}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/cards/%s/attachments/%s/cover' % (board_id, 'other-card', att), {}, cookie=owner)[0] == 404
        assert background in request('GET', route, cookie=owner)[2]
        assert request('POST', '%s/attachments/%s/background' % (card_path, att), {}, cookie=owner)[0] == 200
        assert background not in request('GET', route, cookie=owner)[2]
        assert request('POST', '%s/attachments/%s/background' % (card_path, att), {}, cookie=owner)[0] == 200
        assert request('POST', '%s/attachments/%s/cover' % (card_path, att), {}, cookie=owner)[0] == 200

        for a in (att, html_att):
            assert request('POST', '%s/attachments/%s/delete' % (card_path, a), {}, cookie=owner)[0] == 200
        assert b'minicard-cover' not in request('GET', route, cookie=owner)[2] and b'background-image' not in \
            request('GET', route, cookie=owner)[2], 'a deleted image is neither'
        assert b'class="attachment-name"' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert request('GET', '/cdn/storage/attachments/%s' % att, cookie=owner)[0] == 404

        # The card's menu (cardDetailsActionsPopup): move to another list of the
        # board, copy, the other board's places, archive - and the negatives.
        second_list = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'Second', 'swimlaneId': lane}, headers=auth,
                                         as_json=True)[2])['_id']
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'js-open-card-details-menu' in page and b'data-pop="card-actions"' in page and b'card-details-list-picker' in page
        status, _, page, _ = request('POST', card_path + '/move-to', {'boardId': board_id, 'swimlaneId': lane,
                                                                      'listId': second_list}, cookie=owner)
        assert status == 200, page[-400:]
        assert json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, second_list), headers=auth)[2])[0]['_id'] == card_id
        # Negative: a list of no board, another board, a non-member, Comment only.
        assert request('POST', card_path + '/move-to', {'listId': 'no-such-list'}, cookie=owner)[0] == 400
        assert request('POST', card_path + '/move-to', {'boardId': 'other', 'listId': list_id}, cookie=owner)[0] == 403
        assert request('POST', card_path + '/move-to', {'listId': list_id}, cookie=stranger)[0] == 403
        assert request('POST', card_path + '/move-to', {'listId': list_id}, cookie=commenter)[0] == 403
        assert request('POST', card_path + '/move-to', {'listId': list_id, 'swimlaneId': lane}, cookie=owner)[0] == 200
        status, _, page, _ = request('POST', card_path + '/copy-to', {'boardId': board_id, 'swimlaneId': lane,
                                                                      'listId': second_list, 'title': 'The copy'}, cookie=owner)
        assert status == 200
        copies = json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, second_list), headers=auth)[2])
        assert [c['title'] for c in copies] == ['The copy'], copies
        assert request('POST', card_path + '/copy-to', {'swimlaneId': lane, 'listId': second_list}, cookie=stranger)[0] == 403
        status, _, body, _ = request('GET', '/b/%s/places' % board_id, cookie=owner)
        assert status == 200 and second_list in [l['_id'] for l in json.loads(body)['lists']]
        assert request('GET', '/b/%s/places' % board_id, cookie=stranger)[0] == 403
        copy_path = '/b/%s/cards/%s' % (board_id, copies[0]['_id'])
        assert request('POST', copy_path + '/archive', {}, cookie=stranger)[0] == 403
        status, _, page, _ = request('POST', copy_path + '/archive', {}, cookie=owner)
        assert status == 200 and ('data-card-id="%s"' % copies[0]['_id']).encode() not in page
        assert json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, second_list), headers=auth)[2]) == []
        assert request('POST', copy_path + '/archive', {}, cookie=owner)[0] == 404, 'an archived card is not archived again'

        # The board's header and sidebar: rename (its admin), star, the
        # sidebar's Archive and restore, and the archived boards.
        page = request('GET', route, cookie=owner)[2]
        assert b'js-edit-board-title' in page and b'data-pop="board-title"' in page and b'js-star-board' in page
        assert b'js-toggle-page-sidebar' in page and b'js-open-board-menu' in page and b'data-pop="member-menu"' in page
        assert b'js-edit-board-title' not in request('GET', route, cookie=worker)[2], 'only its admin renames the board'
        status, headers, _, _ = request('POST', '/b/%s/title' % board_id, {'title': 'Renamed <Board>'}, cookie=owner)
        assert status == 303 and headers.get('Location', '').startswith('/b/%s/' % board_id), (status, headers)
        assert json.loads(request('GET', '/api/boards/%s' % board_id, headers=auth)[2])['title'] == 'Renamed <Board>'
        assert request('POST', '/b/%s/title' % board_id, {'title': 'W'}, cookie=worker)[0] == 403
        assert request('POST', '/b/%s/title' % board_id, {'title': 'S'}, cookie=stranger)[0] == 403
        title_api = '/api/boards/%s/title' % board_id
        title_update = {'title': 'View Board'}
        assert request('PUT', title_api, title_update, headers=auth, as_json=True)[0] == 428
        _, board_headers, _, _ = request('GET', '/api/boards/%s' % board_id, headers=auth)
        title_headers = dict(auth, **{'If-Match': board_headers['ETag']})
        assert request('PUT', title_api, title_update, headers=title_headers, as_json=True)[0] == 200
        assert request('PUT', title_api, title_update, headers=title_headers, as_json=True)[0] == 412
        assert json.loads(request('GET', '/api/boards/%s' % board_id, headers=auth)[2])['title'] == 'View Board'
        status, _, body, _ = request('POST', '/_methods/toggleBoardStar', [board_id], cookie=owner, as_json=True)
        assert status == 200 and b'js-star-board is-active' in request('GET', route, cookie=owner)[2]
        assert request('POST', '/_methods/toggleBoardStar', [board_id], cookie=owner, as_json=True)[0] == 200
        assert b'js-star-board is-active' not in request('GET', route, cookie=owner)[2]
        assert request('POST', '/_methods/toggleBoardStar', [board_id], cookie=stranger, as_json=True)[0] == 404
        # Archive: the card archived earlier is in the sidebar, and comes back.
        page = request('GET', route, cookie=owner)[2]
        assert ('data-kind="cards" data-id="%s"' % copies[0]['_id']).encode() in page
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': copies[0]['_id']}, cookie=stranger)[0] == 403
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'users', 'id': copies[0]['_id']}, cookie=owner)[0] == 404
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': copies[0]['_id']}, cookie=owner)[0] == 200
        assert [c['_id'] for c in json.loads(request('GET', '/api/boards/%s/lists/%s/cards' % (board_id, second_list),
                                                     headers=auth)[2])] == [copies[0]['_id']]
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': copies[0]['_id']}, cookie=owner)[0] == 404, \
            'a card that is not archived is not restored'
        # The archived boards: a member's, and not a non-member's.
        archived = json.loads(request('POST', '/api/boards', {'title': 'Old Board', 'owner': login['id']}, headers=auth, as_json=True)[2])['_id']
        # The REST API has no board archive route: archived in its database, as WeKan's Archive would.
        for path in database_paths:
            with sqlite3.connect(path) as con:
                if con.execute("SELECT 1 FROM sqlite_master WHERE name='boards'").fetchone():
                    con.execute('UPDATE boards SET archived=1 WHERE id=?', (archived,))
        assert ('js-board %s archived' % archived).encode() in request('GET', '/allboards/archive', cookie=owner)[2]
        assert ('js-board %s' % archived).encode() not in request('GET', '/allboards/archive', cookie=stranger)[2]
        assert ('js-board %s' % archived).encode() not in request('GET', '/allboards/remaining', cookie=owner)[2]

        # Requested By and Assigned By: Edit when set, Add when empty; free text.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'card-details-item-requested-by' in page and b'card-details-item-assigned-by' in page
        status, _, page, _ = request('POST', card_path + '/people', {'field': 'requestedBy', 'value': ' Customer <One> '},
                                     cookie=owner)
        assert status == 200 and b'Customer &lt;One&gt;' in page and b'<One>' not in page
        card_page = lambda: request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'<div class="viewer">Customer &lt;One&gt;</div>' in card_page(), 'stored trimmed'
        # Negative: no other field by this form, no Worker, no non-member, and
        # not on a board that does not show it.
        assert request('POST', card_path + '/people', {'field': 'title', 'value': 'X'}, cookie=owner)[0] == 403
        assert request('POST', card_path + '/people', {'field': 'assignedBy', 'value': 'W'}, cookie=worker)[0] == 403
        assert request('POST', card_path + '/people', {'field': 'assignedBy', 'value': 'S'}, cookie=stranger)[0] == 403
        assert request('POST', card_path + '/people', {'field': 'assignedBy', 'value': 'x' * 1001}, cookie=owner)[0] == 400
        status, _, body, _ = request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsAssignedBy': False},
                                     headers=auth, as_json=True)
        assert status == 200, body
        assert request('POST', card_path + '/people', {'field': 'assignedBy', 'value': 'Off'}, cookie=owner)[0] == 403
        assert b'card-details-item-assigned-by' not in request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        status, _, body, _ = request('PUT', '/api/boards/%s/cardSettings' % board_id, {'allowsAssignedBy': True},
                                     headers=auth, as_json=True)
        page = card_page()
        assert status == 200, body
        assert card_doc()['title'] == 'Renamed Card' and b'card-details-item-assigned-by' in page
        assert b'>W<' not in page and b'>S<' not in page and b'>Off<' not in page and b'fa-plus' in page

        # The description's editor.
        page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2]
        assert b'data-opens="edit-description"' in page and ('action="%s/description"' % card_path).encode() in page
        status, _, page, _ = request('POST', card_path + '/description', {'description': 'New <b>words</b>'}, cookie=owner)
        assert status == 200 and b'New &lt;b&gt;words&lt;/b&gt;' in page and card_doc()['description'] == 'New <b>words</b>'
        # Negative: a Worker sees it without the editor and cannot change it, nor can a non-member.
        assert b'data-opens="edit-description"' not in request('GET', '%s/%s' % (route, card_id), cookie=worker)[2]
        assert request('POST', card_path + '/description', {'description': 'Worker'}, cookie=worker)[0] == 403
        assert request('POST', card_path + '/description', {'description': 'Stranger'}, cookie=stranger)[0] == 403
        assert card_doc()['description'] == 'New <b>words</b>'

        # The card's vote (cardDetails.jade, WeKan's cards.vote), set in the
        # database as WeKan's vote popup would set it.
        def card_db(sql, *args):
            out = None
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='cards'").fetchone():
                        out = con.execute(sql, args).fetchone()
            return out
        vote_of = lambda: json.loads(card_db("SELECT json_extract(extra_json,'$.vote') FROM cards WHERE id=?", card_id)[0])
        card_page = lambda who=owner: request('GET', '%s/%s' % (route, card_id), cookie=who)[2]
        no_vote = card_page()
        assert b'class="js-vote-setup"' in no_vote, 'an admin can set up voting'
        assert b'js-vote-positive' not in no_vote, 'no vote, no ballot controls'
        assert request('POST', card_path + '/vote', {'vote': 'positive'}, cookie=owner)[0] == 403, 'no vote to vote in'
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote',json(?)) WHERE id=?",
                json.dumps({'question': 'Ship <it>?', 'public': True, 'positive': [], 'negative': []}), card_id)
        page = card_page()
        assert b'<div class="viewer">Ship &lt;it&gt;?</div>' in page and b'js-show-positive-votes">0<' in page
        assert b'js-vote js-vote-positive"' in page and ('action="%s/vote"' % card_path).encode() in page
        status, _, page, _ = request('POST', card_path + '/vote', {'vote': 'positive'}, cookie=owner)
        assert status == 200 and b'js-vote-positive voted' in page and b'js-show-positive-votes">1<' in page
        assert vote_of()['positive'] == [login['id']] and vote_of()['negative'] == []
        mini_vote = request('GET', route, cookie=owner)[2]
        assert b'minicard-vote" role="img" aria-label="Ship &lt;it&gt;?: 1 for it (Me), 0 against"' in mini_vote and b'badge-icon text-green"><i class="fa fa-thumbs-up"' in mini_vote
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsVoteOnMinicard': False}}])[0] == 200
        assert b'minicard-vote' not in request('GET', route, cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsVoteOnMinicard': True}}])[0] == 200
        # The other side moves the vote; the same side again takes it back.
        assert request('POST', card_path + '/vote', {'vote': 'negative'}, cookie=owner)[0] == 200
        assert vote_of()['positive'] == [] and vote_of()['negative'] == [login['id']]
        assert b'aria-label="Ship &lt;it&gt;?: 0 for it, 1 against (Me)"' in request('GET', route, cookie=owner)[2]
        assert b'js-vote-negative voted' in card_page() and b'js-vote-positive voted' not in card_page()
        assert request('POST', card_path + '/vote', {'vote': 'negative'}, cookie=owner)[0] == 200
        assert vote_of()['positive'] == [] and vote_of()['negative'] == [], 'withdrawn'
        # Any member votes, a Worker too, and two votes count as two.
        assert request('POST', card_path + '/vote', {'vote': 'positive'}, cookie=worker)[0] == 200
        assert request('POST', card_path + '/vote', {'vote': 'positive'}, cookie=owner)[0] == 200
        assert len(vote_of()['positive']) == 2 and b'js-show-positive-votes">2<' in card_page()
        # Negative: no other answer, no non-member, and nobody after the end.
        assert request('POST', card_path + '/vote', {'vote': 'maybe'}, cookie=owner)[0] == 400
        assert request('POST', card_path + '/vote', {'vote': 'positive'}, cookie=stranger)[0] == 404
        assert b'card-details-group-vote' not in card_page(stranger)
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote.allowNonBoardMembers',json('true')) WHERE id=?", card_id)
        assert request('POST', card_path + '/vote', {'vote': 'negative'}, cookie=stranger)[0] == 404, \
            'a vote open to non-members is still on a board they cannot see'
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote.end','2001-01-01T00:00:00.000Z') WHERE id=?", card_id)
        assert request('POST', card_path + '/vote', {'vote': 'negative'}, cookie=owner)[0] == 403
        assert b'js-vote-form' not in card_page() and b'js-show-positive-votes">2<' in card_page(), 'the result stays'
        assert len(vote_of()['positive']) == 2 and vote_of()['negative'] == []
        # A private vote shows the counts without the voters' names to open.
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote.public',json('false')) WHERE id=?", card_id)
        private_vote = card_page()
        assert b'js-show-positive-votes">2<' in private_vote
        assert b'class="vote-positive-voter"' not in private_vote
        assert b'class="vote-negative-voter"' not in private_vote
        # setLanguage (server/models/users.js): a supported language, the user's own.
        assert request('POST', '/_methods/setLanguage', ['la'], cookie=owner, as_json=True)[0] == 200
        assert b'Quaestio suffragii' in card_page() and b'Voting question' in card_page(worker)
        assert request('POST', '/_methods/setLanguage', ['xx-nope'], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setLanguage', [1], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setLanguage', ['fi'], as_json=True)[0] == 401
        assert b'Quaestio suffragii' in card_page()
        # The same with WeKan's own login token in the cookie (a REST login's).
        assert b'Quaestio suffragii' in card_page('meteor_login_token=' + login['token'])
        assert request('POST', '/_methods/setLanguage', ['en'], cookie=owner, as_json=True)[0] == 200
        assert b'Voting question' in card_page()

        # Watching (server/notifications/watch.js): the card, the user's own,
        # and the board's level, the user's own; muted is no watcher at all.
        def board_db(sql, *args):
            out = None
            for path in database_paths:
                with sqlite3.connect(path) as con:
                    if con.execute("SELECT 1 FROM sqlite_master WHERE name='boards'").fetchone():
                        out = con.execute(sql, args).fetchone()
            return out
        card_watchers = lambda: json.loads(card_db("SELECT COALESCE(json_extract(extra_json,'$.watchers'),'[]') FROM cards WHERE id=?", card_id)[0])
        # WIP limits (server/models/lists.js: applyWipLimit, enableWipLimit,
        # enableSoftLimit - a board admin's), and the Archive's restore at a
        # hard limit (#6772, wipRestore.js): a card goes back to its own list
        # only while it has room, else to a list with room the user chooses;
        # Restore all leaves the rest and says how many. A soft limit only warns.
        def wip_card(list_, title):
            return json.loads(request('POST', '/api/boards/%s/lists/%s/cards' % (board_id, list_),
                                      {'title': title, 'authorId': login['id'], 'swimlaneId': lane}, headers=auth, as_json=True)[2])['_id']
        wip_full = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'WIP Full', 'swimlaneId': lane}, headers=auth,
                                      as_json=True)[2])['_id']
        wip_room = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'WIP Room', 'swimlaneId': lane}, headers=auth,
                                      as_json=True)[2])['_id']
        wip_of = lambda l: card_db('SELECT wip_value, wip_enabled, wip_soft FROM lists WHERE id=?', l)
        method = lambda name, args, who=owner: request('POST', '/_methods/' + name, args, cookie=who, as_json=True)
        archived_one, other_one = wip_card(wip_full, 'WIP archived'), wip_card(wip_full, 'WIP other')
        assert request('POST', '/b/%s/cards/%s/archive' % (board_id, archived_one), {}, cookie=owner)[0] == 200
        filler = wip_card(wip_full, 'WIP filler')
        assert request('POST', '/b/%s/cards/%s/archive' % (board_id, other_one), {}, cookie=owner)[0] == 200
        # Negative: a non-admin member, a stranger, an anonymous caller, a
        # list that is not there, and arguments of the wrong shape.
        for who in (worker, stranger):
            status, _, body, _ = method('applyWipLimit', [wip_full, 1], who)
            assert status == 403 and b'not-authorized' in body, (status, body)
        assert method('enableWipLimit', [wip_full], worker)[0] == 403
        assert method('enableSoftLimit', [wip_full], worker)[0] == 403
        assert method('applyWipLimit', [wip_full, 1], None)[0] in (401, 403)
        assert method('applyWipLimit', ['no-such-list', 1])[0] == 404
        for args in ([wip_full, '1'], [wip_full], [wip_full, 1, 2], [1, 1]):
            assert method('applyWipLimit', args)[0] == 400, args
        assert wip_of(wip_full) == (1, 0, 0), 'nothing refused was written'
        # The value: what was typed, and 1 for anything below one.
        assert method('applyWipLimit', [wip_full, 3])[0] == 200 and wip_of(wip_full)[0] == 3
        assert method('applyWipLimit', [wip_full, -5])[0] == 200 and wip_of(wip_full)[0] == 1
        assert method('applyWipLimit', [wip_full, 0])[0] == 200 and wip_of(wip_full)[0] == 1
        assert method('enableWipLimit', [wip_full])[0] == 200 and wip_of(wip_full) == (1, 1, 0)
        # Hard limit 1, one open card: the archived cards' list is full.
        page = request('GET', route, cookie=owner)[2]
        assert ('data-pop="restore-card-%s"' % archived_one).encode() in page and b'js-restore-wip-reached' in page
        # The link itself submits: the server, not a page drawn before the
        # limit changed, decides whether the list has room.
        assert ('<a class="js-restore-card" href="#" data-pop=').encode() not in page
        assert b'js-restore-all-cards' in page and b'js-select-restore-target-list' in page
        pop = page.split(('data-pop="restore-card-%s"' % archived_one).encode(), 1)[1].split(b'</template>')[0]
        assert b'WIP Room' in pop and b'WIP Full' not in pop.split(b'js-restore-wip-reached')[1].split(b'</p>', 1)[1], \
            'the full list is not offered'
        # Restore to its own full list: refused, the board drawn with its popup open.
        status, _, body, _ = request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': archived_one}, cookie=owner)
        assert status == 200 and ('js-open-pop-on-load" data-pop="restore-card-%s"' % archived_one).encode() in body
        assert card_db('SELECT archived FROM cards WHERE id=?', archived_one)[0] == 1, 'still archived'
        # Negative: the full list named as the target, and a list of no board.
        for to in (wip_full, 'no-such-list'):
            assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': archived_one, 'toList': to},
                           cookie=owner)[0] == 409, to
        assert card_db("SELECT COUNT(*) FROM cards WHERE listId=? AND archived=0", wip_full)[0] == 1
        # To a list with room: restored there.
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': archived_one, 'toList': wip_room},
                       cookie=owner)[0] == 200
        assert card_db('SELECT archived, listId FROM cards WHERE id=?', archived_one) == (0, wip_room)
        # Restore all: the other card's list is still full - left out, counted.
        status, _, body, _ = request('POST', '/b/%s/archive/restore-all-cards' % board_id, {}, cookie=owner)
        assert status == 200 and b'js-restore-all-skipped' in body and b'data-pop="restore-all-skipped"' in body
        assert card_db('SELECT archived FROM cards WHERE id=?', other_one)[0] == 1
        assert request('POST', '/b/%s/archive/restore-all-cards' % board_id, {}, cookie=stranger)[0] == 403
        # A soft limit only warns: the card goes back to its own list at once.
        assert method('enableSoftLimit', [wip_full])[0] == 200 and wip_of(wip_full) == (1, 1, 1)
        assert b'data-pop="restore-card-%s"' % other_one.encode() not in request('GET', route, cookie=owner)[2]
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': other_one}, cookie=owner)[0] == 200
        assert card_db('SELECT archived, listId FROM cards WHERE id=?', other_one) == (0, wip_full)
        # Off again, and the test's lists gone.
        assert method('enableWipLimit', [wip_full])[0] == 200 and wip_of(wip_full)[1] == 0
        for l in (wip_full, wip_room):
            assert method('lists.softRemove', [l])[0] == 200
        # The attachment API for an assigned-only member (WeKan's AssignedBleed
        # read siblings and UnassignedAttachBleed): their own card's files
        # listed, read, uploaded and deleted; another card's refused - info,
        # download, upload, the REST delete and api.attachment.delete. A raw
        # upload takes any body but JSON. Negative: the owner sees both.
        worker_auth = {'Authorization': 'Bearer ' + json.loads(request('POST', '/users/login', {'username': 'worker',
                                                                         'password': 'test-password'})[2])['token']}
        board_db('UPDATE board_members SET isWorker=0, isNormalAssignedOnly=1 WHERE boardId=? AND userId=?', board_id, users['worker'])
        mine_card, hidden_card = wip_card(list_id, 'AO mine'), wip_card(list_id, 'AO hidden')
        card_db('INSERT INTO card_assignees(cardId,userId) VALUES(?,?)', mine_card, users['worker'])
        mine_comments = '/api/boards/%s/cards/%s/comments' % (board_id, mine_card)
        hidden_comments = '/api/boards/%s/cards/%s/comments' % (board_id, hidden_card)
        assert request('GET', hidden_comments, headers=worker_auth)[0] == 403
        assert request('POST', hidden_comments, {'comment': 'Refused'}, headers=worker_auth, as_json=True)[0] == 403
        card_db("CREATE TRIGGER revoke_comment_access AFTER INSERT ON card_comments "
                "BEGIN DELETE FROM card_assignees WHERE cardId=NEW.cardId AND userId=NEW.userId; END")
        try:
            status, _, reply, _ = request('POST', mine_comments, {'comment': 'Revoke'}, headers=worker_auth, as_json=True)
            assert status == 500, (status, reply)
            assert card_db('SELECT count(*) FROM card_comments WHERE cardId=?', mine_card) == (0,)
            assert card_db('SELECT userId FROM card_assignees WHERE cardId=?', mine_card) == (users['worker'],)
        finally:
            card_db('DROP TRIGGER revoke_comment_access')
        status, _, reply, _ = request('POST', mine_comments, {'comment': 'Allowed'}, headers=worker_auth, as_json=True)
        assert status == 200, (status, reply)
        mine_comment = mine_comments+'/'+json.loads(reply)['_id']
        assert request('GET', mine_comment, headers=worker_auth)[0] == 200
        assert request('DELETE', mine_comment, headers=worker_auth)[0] == 200
        print('PASS: assigned comments roll back on revocation and allow retry')
        def raw_upload(card, headers, name='a.txt'):
            return request('POST', '/api/attachment/upload?boardId=%s&swimlaneId=%s&listId=%s&cardId=%s&fileName=%s&fileType=text/plain'
                           % (board_id, lane, list_id, card, name), b'synthetic file', headers=dict(headers, **{'Content-Type': 'text/plain'}))
        status, _, body, _ = raw_upload(mine_card, auth)
        assert status == 200, body
        mine_att = json.loads(body)['attachmentId']
        hidden_att = json.loads(raw_upload(hidden_card, auth)[2])['attachmentId']
        listed = json.loads(request('GET', '/api/attachment/list/%s' % board_id, headers=worker_auth)[2])
        assert [a['attachmentId'] for a in listed['attachments'] if a['attachmentId'] in (mine_att, hidden_att)] == [mine_att], listed
        assert request('GET', '/api/boards/%s/attachments' % board_id, headers=worker_auth)[0] == 403, 'the board-wide read refuses them'
        assert request('GET', '/api/attachment/info/%s' % mine_att, headers=worker_auth)[0] == 200
        for path in ('/api/attachment/info/%s', '/api/attachment/download/%s'):
            status, _, body, _ = request('GET', path % hidden_att, headers=worker_auth)
            assert status == 403 and b'synthetic' not in body, (path, status)
        assert raw_upload(hidden_card, worker_auth)[0] == 403
        assert raw_upload(mine_card, worker_auth, 'own.txt')[0] == 200
        assert request('DELETE', '/api/attachment/delete/%s' % hidden_att, headers=worker_auth)[0] == 403
        status, _, body, _ = request('POST', '/_methods/api.attachment.delete', [hidden_att], cookie=worker, as_json=True)
        assert status == 403 and b'not-authorized' in body, body
        assert card_db('SELECT COUNT(*) FROM attachments WHERE id=?', hidden_att)[0] == 1, 'the hidden file stays'
        owner_listed = json.loads(request('GET', '/api/attachment/list/%s' % board_id, headers=auth)[2])
        assert {mine_att, hidden_att} <= {a['attachmentId'] for a in owner_listed['attachments']}
        # The file routes with a Bearer token (WeKan's universalFileServer):
        # another card's file refused, at both addresses; their own served.
        for route_ in ('/cdn/storage/attachments/%s', '/cfs/files/attachments/%s'):
            status, _, body, _ = request('GET', route_ % hidden_att, headers=worker_auth)
            assert status == 403 and b'synthetic' not in body, (route_, status)
            status, _, body, _ = request('GET', route_ % mine_att, headers=worker_auth)
            assert status == 200 and body == b'synthetic file', (route_, status)
        assert request('GET', '/cdn/storage/attachments/%s' % hidden_att, headers=auth)[0] == 200, 'negative: the owner reads it'
        assert request('GET', '/cdn/storage/attachments/%s' % hidden_att, headers={'Authorization': 'Bearer nonsense'})[0] == 403
        # searchAttachmentDocumentText: a member's search (no extracted text in
        # a store of WeLite's own), a stranger's refused, a short one empty.
        doc_search = lambda args, who=owner: request('POST', '/_methods/searchAttachmentDocumentText', args, cookie=who, as_json=True)
        status, _, body, _ = doc_search([board_id, 'synthetic'])
        assert status == 200 and json.loads(body)['result'] == [], body
        assert json.loads(doc_search([board_id, ' a '])[2])['result'] == []
        assert doc_search([board_id, 'synthetic'], stranger)[0] == 403
        assert doc_search([board_id, 'synthetic'], worker)[0] == 200, 'an assigned-only member searches their own'
        for bad in ([board_id], [board_id, 5], [5, 'x']):
            assert doc_search(bad)[0] == 400, bad
        assert request('DELETE', '/api/attachment/delete/%s' % mine_att, headers=worker_auth)[0] == 200, 'their own card\'s file'
        assert request('DELETE', '/api/attachment/delete/%s' % hidden_att, headers=auth)[0] == 200
        board_db('UPDATE board_members SET isWorker=1, isNormalAssignedOnly=0 WHERE boardId=? AND userId=?', board_id, users['worker'])
        # #6902, One shared list header row (sharedListHeaders): every
        # swimlane shows every list of the board, the first swimlane's headers
        # are the row; without it a list stays in its own swimlane.
        lane2 = json.loads(request('POST', '/api/boards/%s/swimlanes' % board_id, {'title': 'Second lane'}, headers=auth,
                                   as_json=True)[2])['_id']
        own_list = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'Lane two list', 'swimlaneId': lane2},
                                      headers=auth, as_json=True)[2])['_id']
        card_db('UPDATE lists SET swimlaneId=? WHERE id=?', lane2, own_list)
        shown = lambda: request('GET', route, cookie=owner)[2].count(('id="js-list-%s"' % own_list).encode())
        assert shown() == 1 and b'shared-list-headers' not in request('GET', route, cookie=owner)[2], 'negative: its own swimlane only'
        card_db("UPDATE boards SET settings_json=json_set(CASE WHEN json_valid(settings_json) THEN settings_json ELSE '{}' END,"
                "'$.sharedListHeaders',json('true')) WHERE id=?", board_id)
        page = request('GET', route, cookie=owner)[2]
        lanes = card_db('SELECT COUNT(*) FROM swimlanes WHERE boardId=? AND archived=0', board_id)[0]
        assert shown() == lanes and lanes >= 2, (shown(), lanes)
        assert b'class="board-canvas shared-list-headers"' in page and page.count(b'is-first-swimlane') == 1
        assert card_db('SELECT swimlaneId FROM lists WHERE id=?', own_list)[0] == lane2, 'nothing written to the list'
        card_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.sharedListHeaders') WHERE id=?", board_id)
        assert shown() == 1
        # An assigned-only member sees the board, and of its cards only those
        # assigned to them (WeKan's isVisibleBy, assignedOnlyCardScope):
        # another card is neither on the board, nor opened from its address,
        # nor in the Archive. Negative: a stranger still sees no board.
        board_db('UPDATE board_members SET isWorker=0, isReadAssignedOnly=1 WHERE boardId=? AND userId=?', board_id, users['worker'])
        archived_hidden = wip_card(list_id, 'AO archived hidden')
        assert request('POST', '/b/%s/cards/%s/archive' % (board_id, archived_hidden), {}, cookie=owner)[0] == 200
        page = request('GET', route, cookie=worker)[2]
        assert b'AO mine' in page and b'class="board-canvas' in page, 'their own card, on the board'
        assert b'AO hidden' not in page and b'AO archived hidden' not in page and b'View Card' not in page, 'no other card'
        assert b'js-sidebar-activities' not in page
        opened = request('GET', '%s/%s' % (route, hidden_card), cookie=worker)[2]
        assert b'AO hidden' not in opened and ('data-card="%s"' % hidden_card).encode() not in opened, 'nor opened by its address'
        opened = request('GET', '%s/%s' % (route, mine_card), cookie=worker)[2]
        assert ('class="card-details js-card-details" data-card="%s"' % mine_card).encode() in opened or \
            ('data-card="%s"' % mine_card).encode() in opened, 'their own card opens'
        assert b'AO mine' not in request('GET', route, cookie=stranger)[2], 'negative: a stranger sees no board'
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, mine_card), {'title': 'Renamed by reader'}, cookie=worker)[0] == 403, \
            'negative: a reader changes nothing'
        board_db('UPDATE board_members SET isWorker=1, isReadAssignedOnly=0 WHERE boardId=? AND userId=?', board_id, users['worker'])
        # WeKan's createBoardFromCard: the card becomes a link to a new board of
        # the caller's. Negative: a stranger, a card not theirs for an
        # assigned-only writer, one already a link, an archived one.
        arch_ao = lambda ids, who=owner: request('POST', '/_methods/archiveSelectedCards', [board_id, ids], cookie=who, as_json=True)
        convert = lambda cid, who=owner, title='From a card': request('POST', '/_methods/createBoardFromCard', [cid, title], cookie=who,
                                                                      as_json=True)
        to_board = wip_card(list_id, 'To be a board')
        assert convert(to_board, stranger)[0] == 403
        status, _, body, _ = convert(to_board)
        assert status == 200, body
        made = json.loads(body)['result']
        assert card_db('SELECT type, linkedId FROM cards WHERE id=?', to_board) == ('cardType-linkedBoard', made)
        assert board_db('SELECT title FROM boards WHERE id=?', made)[0] == 'From a card'
        assert board_db('SELECT isAdmin FROM board_members WHERE boardId=? AND userId=?', made, login['id'])[0] == 1
        assert board_db('SELECT COUNT(*) FROM swimlanes WHERE boardId=?', made)[0] == 1
        assert card_db("SELECT userId,json_extract(data_json,'$.activityTypeId') FROM activities "
                       "WHERE boardId=? AND activityType='createBoard'", made) == (login['id'], made)
        status, _, body, _ = convert(to_board)
        assert status == 400 and b'invalid-linked-card' in body, 'already a link'
        archived_conv = wip_card(list_id, 'Archived conv')
        assert request('POST', '/b/%s/cards/%s/archive' % (board_id, archived_conv), {}, cookie=owner)[0] == 200
        assert convert(archived_conv)[0] == 400
        board_db('UPDATE board_members SET isWorker=0, isNormalAssignedOnly=1 WHERE boardId=? AND userId=?', board_id, users['worker'])
        assert convert(hidden_card, worker)[0] == 403
        assert card_db('SELECT type FROM cards WHERE id=?', hidden_card)[0] == 'cardType-card', 'not theirs: not converted'
        assert arch_ao([hidden_card], worker)[0] == 403 and arch_ao([mine_card, hidden_card], worker)[0] == 403
        assert card_db('SELECT archived FROM cards WHERE id=?', mine_card)[0] == 0, 'a refused selection archives none'
        status, _, body, _ = arch_ao([mine_card], worker)
        assert status == 200 and json.loads(body)['result'] == {'archived': 1}, 'their own card'
        assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': mine_card}, cookie=owner)[0] == 200
        assert convert(mine_card, worker, '')[0] == 200, 'their own card, named after itself'
        # WeKan's board announcement (#1566): a board admin's, plain text, shown
        # until a member dismisses it, and again after an edit. Negative: a
        # member who is not an admin, a text over 2000 characters, a stranger.
        announce = lambda body, who=owner, enabled='true': request('POST', '/b/%s/announcement' % board_id,
                                                                  {'body': body, 'enabled': enabled}, cookie=who)
        assert announce('<b>Freeze</b> on Friday')[0] == 200
        page = request('GET', route, cookie=worker)[2]
        assert b'class="announcement board-announcement js-board-announcement"' in page and b'&lt;b&gt;Freeze&lt;/b&gt; on Friday' in page and b'<b>Freeze</b>' not in page
        assert b'data-popup="boardAnnouncementPopup"' not in page, 'the editor is an admin\'s'
        assert b'data-popup="boardAnnouncementPopup"' in request('GET', route, cookie=owner)[2]
        assert announce('Not yours', worker)[0] == 403 and announce('x' * 2001)[0] == 400
        assert b'Not yours' not in request('GET', route, cookie=owner)[2]
        dismiss = lambda who=worker: request('POST', '/_methods/dismissBoardAnnouncement', [board_id], cookie=who, as_json=True)
        status, _, body, _ = dismiss()
        assert status == 200 and json.loads(body)['result'], body
        assert b'class="announcement board-announcement js-board-announcement"' not in request('GET', route, cookie=worker)[2], 'dismissed'
        assert b'class="announcement board-announcement js-board-announcement"' in request('GET', route, cookie=owner)[2], 'only for the member who dismissed it'
        assert dismiss(stranger)[0] == 404
        time.sleep(0.01)
        assert announce('Freeze moved to Monday')[0] == 200
        assert b'Freeze moved to Monday' in request('GET', route, cookie=worker)[2], 'shown again after an edit'
        assert announce('   ')[0] == 200 and b'class="announcement board-announcement js-board-announcement"' not in request('GET', route, cookie=owner)[2], 'no text: off'
        # header.jade's Create Board (createBoardForm): one board, or one a line;
        # Member Settings' Submit editors with Enter on the page's body.
        # Negative: no title, and a board an admin's only by Admin Panel.
        page = request('GET', '/', cookie=stranger)[2]
        assert b'id="header-new-board-icon"' in page and b'data-pop="create-board"' in page and b'data-submit-on-enter=""' in page
        status, headers, _, _ = request('POST', '/boards', {'title': 'Made from the header'}, cookie=stranger)
        assert status == 303 and '/b/' in headers['Location'], (status, headers)
        made = board_db("SELECT id FROM boards WHERE title='Made from the header'")[0]
        assert board_db('SELECT isAdmin FROM board_members WHERE boardId=? AND userId=?', made, users['stranger'])[0] == 1
        assert board_db('SELECT permission FROM boards WHERE id=?', made)[0] == 'private'
        assert request('POST', '/boards', {'title': 'Line one\n\nLine two\n', 'titleMode': 'separate'}, cookie=stranger)[0] == 303
        assert board_db("SELECT COUNT(*) FROM boards WHERE title IN ('Line one','Line two')")[0] == 2, 'one board a line, no empty one'
        assert request('POST', '/boards', {'title': '   '}, cookie=stranger)[0] == 400
        assert request('POST', '/boards', {'title': 'Anonymous'})[0] != 303
        card_db("UPDATE users SET profile_json=json_set(CASE WHEN json_valid(profile_json) THEN profile_json ELSE '{}' END,'$.submitOnEnter',json('true')) WHERE id=?",
                users['stranger'])
        assert b'data-submit-on-enter="true"' in request('GET', '/', cookie=stranger)[2]
        board_db('UPDATE board_members SET isWorker=1, isNormalAssignedOnly=0 WHERE boardId=? AND userId=?', board_id, users['worker'])
        board_watchers = lambda: json.loads(board_db("SELECT COALESCE(json_extract(settings_json,'$.watchers'),'[]') FROM boards WHERE id=?", board_id)[0])
        page = card_page()
        assert ('class="js-toggle-watch-card" href="%s/watch"' % card_path).encode() in page
        status, _, page, _ = request('POST', card_path + '/watch', {}, cookie=owner)
        assert status == 200 and b'js-toggle-watch-card is-checked' in page and card_watchers() == [login['id']]
        assert request('POST', card_path + '/watch', {}, cookie=worker)[0] == 200
        assert len(card_watchers()) == 2 and b'js-toggle-watch-card is-checked' in card_page(worker)
        assert request('POST', card_path + '/watch', {}, cookie=owner)[0] == 200
        assert card_watchers() == [users['worker']], 'unwatched, the other watcher kept'
        assert b'js-toggle-watch-card is-checked' not in card_page()
        # Negative: no non-member, and an assigned-only member only their own cards.
        assert request('POST', card_path + '/watch', {}, cookie=stranger)[0] == 404
        assert request('POST', '/b/%s/cards/%s/watch' % (board_id, 'nope'), {}, cookie=owner)[0] == 404
        board_db('UPDATE board_members SET isNormalAssignedOnly=1 WHERE boardId=? AND userId=?', board_id, users['commenter'])
        assert request('POST', card_path + '/watch', {}, cookie=commenter)[0] == 404
        board_db('UPDATE board_members SET isNormalAssignedOnly=0 WHERE boardId=? AND userId=?', board_id, users['commenter'])
        assert users['commenter'] not in card_watchers()
        # The board: muted by default, a level by the popup, muted again.
        page = request('GET', route, cookie=owner)[2]
        assert b'js-watch-board' in page and b'data-pop="watch"' in page and b'Muted &#10003;' in page
        status, _, page, _ = request('POST', '/b/%s/watch?level=watching' % board_id, {}, cookie=owner)
        assert status == 200 and b'Watching &#10003;' in page
        assert request('POST', '/b/%s/watch?level=tracking' % board_id, {}, cookie=worker)[0] == 200
        assert request('POST', '/b/%s/watch?level=tracking' % board_id, {}, cookie=owner)[0] == 200
        assert sorted((w['userId'], w['level']) for w in board_watchers()) == \
            sorted([(login['id'], 'tracking'), (users['worker'], 'tracking')]), 'one entry each'
        assert request('POST', '/b/%s/watch?level=muted' % board_id, {}, cookie=owner)[0] == 200
        assert board_watchers() == [{'userId': users['worker'], 'level': 'tracking'}]
        assert b'Muted &#10003;' in request('GET', route, cookie=owner)[2]
        # Negative: no other level, and no non-member.
        assert request('POST', '/b/%s/watch?level=loud' % board_id, {}, cookie=owner)[0] == 400
        assert request('POST', '/b/%s/watch?level=watching' % board_id, {}, cookie=stranger)[0] == 404
        assert board_watchers() == [{'userId': users['worker'], 'level': 'tracking'}]

        # Planning Poker (cardDetails.jade, WeKan's cards.pokerVote), on a board
        # that allows it: the user's card is one card, and no other.
        poker_of = lambda: json.loads(card_db("SELECT COALESCE(json_extract(extra_json,'$.poker'),'{}') FROM cards WHERE id=?", card_id)[0])
        no_poker = card_page()
        assert b'card-details-group-poker' in no_poker, 'an admin can set up Planning Poker'
        assert b'js-poker-vote-five' not in no_poker, 'no round, no ballot controls'
        assert b'card-details-group-poker' not in card_page(worker)
        assert request('POST', card_path + '/poker', {'state': 'five'}, cookie=owner)[0] == 403, 'no Planning Poker'
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.poker',json(?)) WHERE id=?",
                json.dumps({'question': 'Size <it>', 'estimation': 13, 'end': {'$date': '2999-01-01T00:00:00.000Z'}}), card_id)
        page = card_page()
        assert b'<div class="viewer">Size &lt;it&gt;</div>' in page and b'js-poker-vote-one-hundred" type="submit" name="state" value="oneHundred">100<' in page
        status, _, page, _ = request('POST', card_path + '/poker', {'state': 'five'}, cookie=owner)
        assert status == 200 and b'js-poker-vote-five poker-voted' in page and poker_of()['five'] == [login['id']]
        mini_poker = request('GET', route, cookie=owner)[2]
        assert b'minicard-poker" role="img" aria-label="Planning Poker: Size &lt;it&gt; (Votes: Me)" title="Size &lt;it&gt;"' in mini_poker
        assert b'badge-icon text-green"><i class="fa fa-check-square"' in mini_poker
        assert b'class="badge-text">13</span>' not in mini_poker
        assert request('POST', card_path + '/poker', {'state': 'eight'}, cookie=owner)[0] == 200
        assert request('POST', card_path + '/poker', {'state': 'eight'}, cookie=worker)[0] == 200
        assert poker_of()['five'] == [] and sorted(poker_of()['eight']) == sorted([login['id'], users['worker']])
        assert sum(len(v) for v in poker_of().values() if isinstance(v, list)) == 2, 'one card each'
        # Negative: no card outside the deck, no non-member, not after the end,
        # and not on a board that turned Planning Poker off.
        assert request('POST', card_path + '/poker', {'state': 'seven'}, cookie=owner)[0] == 400
        assert request('POST', card_path + '/poker', {'state': 'one'}, cookie=stranger)[0] == 404
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.poker.end',json(?)) WHERE id=?",
                json.dumps({'$date': '2001-01-01T00:00:00.000Z'}), card_id)
        assert request('POST', card_path + '/poker', {'state': 'one'}, cookie=owner)[0] == 403
        assert b'js-poker-vote-one' not in card_page() and b'Size &lt;it&gt;' in card_page()
        ended_poker = request('GET', route, cookie=owner)[2]
        assert b'class="badge-text">13</span>' in ended_poker
        assert b'minicard-poker" role="img" aria-label="Planning Poker: Size &lt;it&gt;: 13 (Votes: Me)"' in ended_poker
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsPokerOnMinicard': False}}])[0] == 200
        assert b'minicard-poker' not in request('GET', route, cookie=owner)[2]
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsPokerOnMinicard': True}}])[0] == 200
        card_db("UPDATE cards SET extra_json=json_remove(extra_json,'$.poker.end') WHERE id=?", card_id)
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsPoker',json('false')) WHERE id=?", board_id)
        assert b'card-details-group-poker' not in card_page()
        assert request('POST', card_path + '/poker', {'state': 'one'}, cookie=owner)[0] == 403
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.allowsPoker') WHERE id=?", board_id)
        assert poker_of()['one'] == [] and len(poker_of()['eight']) == 2

        # The Filter sidebar (client/lib/filter.js): card text and labels in the
        # board's URL, the board drawn with only the cards they match.
        def shown(query=''):
            page = request('GET', route + query, cookie=owner)[2]
            return set(x.decode() for x in re.findall(rb'class="minicard-wrapper js-minicard" up-href="[^"]*" up-follow '
                                                     rb'up-clickable up-target="\.board-wrapper" data-card="([^"]+)"', page)), page
        everything, page = shown()
        assert card_id in everything and len(everything) >= 2
        assert b'js-open-filter-view"' in page and b'js-filter-active' not in page and b'js-filter-view is-hidden' in page
        assert request('POST', '%s/labels/%s' % (card_path, urgent), {}, cookie=owner)[0] == 200
        status, _, body, _ = request('PUT', '/api/boards/%s/labels' % board_id, {'label': {'name': 'Second', 'color': 'blue'}},
                                     headers=auth, as_json=True)
        assert status == 200, body
        second = json.loads(body)
        second = second.get('_id', second) if isinstance(second, dict) else second
        assert shown('?labels=' + urgent)[0] == {card_id}
        assert shown('?xlabels=' + urgent)[0] == everything - {card_id}, 'exclusion'
        assert card_id not in shown('?labels=__none__')[0]
        assert shown('?labels=%s,__none__' % urgent)[0] == everything
        assert shown('?labels=%s,%s' % (urgent, second))[0] == {card_id}, 'any'
        assert shown('?labels=%s,%s&labelMode=and' % (urgent, second))[0] == set(), 'every one'
        assert shown('?labels=%s&xlabels=%s' % (urgent, urgent))[0] == set(), 'exclusion wins'
        assert request('POST', comments_path, {'comment': 'Zebra quartz'}, cookie=owner)[0] == 200
        found, page = shown('?text=ZEBRA%20Quartz')
        assert found == {card_id}, 'a comment, case-insensitive'
        assert b'js-filter-active' in page and b'js-filter-reset' in page and b'value="ZEBRA Quartz"' in page
        assert ('data-filter-id="%s" data-state="in"' % urgent).encode() in shown('?labels=' + urgent)[1]
        assert ('data-filter-id="%s" data-state="out"' % urgent).encode() in shown('?xlabels=' + urgent)[1]
        # Negative: no label of another board or none at all filters, a quote is
        # text and nothing more, and the filter is the viewer's display only.
        found, page = shown('?labels=nolabel&xlabels=%27')
        assert found == everything and b'js-filter-active' not in page
        assert shown('?text=%27)%20OR%201%3D1%20--')[0] == set()
        assert shown('?text=' + 'x' * 2000)[0] == set()
        assert request('GET', route + '?labels=' + urgent, cookie=stranger)[0] == 404
        assert card_doc()['labelIds'] == [urgent]
        assert request('POST', '%s/labels/%s' % (card_path, urgent), {}, cookie=owner)[0] == 200

        # Sort Cards (cardsSortPopup): a display order of each list's cards by
        # ?sort=, ties in the manual order, and no card's sort changed.
        sort_list = json.loads(request('POST', '/api/boards/%s/lists' % board_id, {'title': 'Sorting', 'swimlaneId': lane},
                                       headers=auth, as_json=True)[2])['_id']
        sorted_ids = {}
        for i, title in enumerate(['Cherry', 'Apple', 'Banana', 'Damson']):
            made = json.loads(request('POST', '/api/boards/%s/lists/%s/cards' % (board_id, sort_list),
                                      {'title': title, 'authorId': login['id'], 'swimlaneId': lane},
                                      headers=auth, as_json=True)[2])
            assert '_id' in made, made
            sorted_ids[title] = made['_id']
            card_db('UPDATE cards SET sort=?, createdAt=? WHERE id=?', float(i), '2030-01-%02dT12:00:00.000Z' % (10 + i), sorted_ids[title])
        card_db("UPDATE cards SET dueAt='2030-01-05T12:00:00.000Z' WHERE id=?", sorted_ids['Cherry'])
        card_db("UPDATE cards SET dueAt='2030-01-03T12:00:00.000Z' WHERE id=?", sorted_ids['Apple'])
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote',json(?)) WHERE id=?",
                json.dumps({'positive': ['x', 'y'], 'negative': []}), sorted_ids['Banana'])
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.vote',json(?)) WHERE id=?",
                json.dumps({'positive': ['x'], 'negative': ['y', 'z']}), sorted_ids['Damson'])
        assert request('POST', '/b/%s/cards/%s/labels/%s' % (board_id, sorted_ids['Damson'], second), {}, cookie=owner)[0] == 200
        assert request('POST', '/b/%s/cards/%s/labels/%s' % (board_id, sorted_ids['Apple'], urgent), {}, cookie=owner)[0] == 200
        title_of = {v: k for k, v in sorted_ids.items()}
        def sort_order(query=''):
            page = request('GET', route + query, cookie=owner)[2]
            body = page[page.index(('id="js-list-%s"' % sort_list).encode()):]
            body = body[:body.index(b'class="list js-list"')] if b'class="list js-list"' in body else body
            return ','.join(title_of[x.decode()] for x in re.findall(rb'class="minicard-wrapper js-minicard" up-href="[^"]*" up-follow '
                                                                      rb'up-clickable up-target="\.board-wrapper" data-card="([^"]+)"', body)), page
        manual, page = sort_order()
        assert manual == 'Cherry,Apple,Banana,Damson', manual
        # The board's label order is the one the board shows its labels in.
        shown_labels = [x.decode() for x in re.findall(rb'js-toggle-label-filter" data-filter-id="([^"]+)"', page)]
        label_order = 'Apple,Damson' if shown_labels.index(urgent) < shown_labels.index(second) else 'Damson,Apple'
        label_order += ',Cherry,Banana'
        assert b'js-sort-cards"' in page and b'js-sort-reset' not in page and b'data-pop="cards-sort"' in page
        for query, want in [('due', 'Banana,Damson,Apple,Cherry'), ('title', 'Apple,Banana,Cherry,Damson'),
                            ('created-desc', 'Damson,Banana,Apple,Cherry'), ('created-asc', 'Cherry,Apple,Banana,Damson'),
                            ('votes', 'Banana,Cherry,Apple,Damson'), ('label-order', label_order)]:
            got, page = sort_order('?sort=' + query)
            assert got == want, (query, got, want)
            assert b'js-sort-cards emphasis' in page and b'js-sort-reset' in page
            assert ('class="js-sort-card-order js-sort-%s is-active" href="#" data-sort="%s"' % (query, query)).encode() in page
            assert page.count(b' is-active" href="#" data-sort=') == 1
        # Negative: an order WeKan does not have is no order, markup is no
        # order, and no card's sort changed.
        got, page = sort_order('?sort=sort')
        assert got == manual and b'js-sort-reset' not in page
        assert sort_order('?sort=%22%3E%3Cscript%3E')[0] == manual
        assert [card_db('SELECT sort FROM cards WHERE id=?', sorted_ids[t])[0] for t in ['Cherry', 'Apple', 'Banana', 'Damson']] == [0, 1, 2, 3]

        # #6423: PUT .../cards/:id with a listId moves the card within its board,
        # with WeKan's moveCard activity.
        moved = sorted_ids['Cherry']

        def move_headers(source_list):
            card_api = '/api/boards/%s/lists/%s/cards/%s' % (board_id, source_list, moved)
            status, headers, body, _ = request('GET', card_api, headers=auth)
            assert status == 200, body
            return dict(auth, **{'If-Match': headers['ETag']})

        status, _, body, _ = request('PUT', '/api/boards/%s/lists/%s/cards/%s' % (board_id, sort_list, moved),
                                     {'listId': list_id}, headers=move_headers(sort_list), as_json=True)
        assert status == 200, body
        assert card_db('SELECT listId FROM cards WHERE id=?', moved)[0] == list_id
        assert card_db("SELECT count(*) FROM activities WHERE cardId=? AND activityType='moveCard'", moved)[0] == 1
        status, _, body, _ = request('PUT', '/api/boards/%s/lists/%s/cards/%s' % (board_id, list_id, moved),
                                     {'listId': sort_list}, headers=move_headers(list_id), as_json=True)
        assert status == 200 and card_db('SELECT listId FROM cards WHERE id=?', moved)[0] == sort_list, body
        # Negative: no list of another board, no other board, and no non-member.
        other = json.loads(request('POST', '/api/boards', {'title': 'Elsewhere', 'owner': login['id']}, headers=auth, as_json=True)[2])['_id']
        other_list = json.loads(request('POST', '/api/boards/%s/lists' % other, {'title': 'There'}, headers=auth, as_json=True)[2])['_id']
        assert request('PUT', '/api/boards/%s/lists/%s/cards/%s' % (board_id, sort_list, moved), {'listId': other_list},
                       headers=move_headers(sort_list), as_json=True)[0] == 400
        assert request('PUT', '/api/boards/%s/lists/%s/cards/%s' % (board_id, sort_list, moved), {'listId': other_list, 'boardId': other},
                       headers=move_headers(sort_list), as_json=True)[0] == 400
        stranger_login = json.loads(request('POST', '/users/login', {'username': 'stranger', 'password': 'test-password'})[2])
        assert request('PUT', '/api/boards/%s/lists/%s/cards/%s' % (board_id, sort_list, moved), {'listId': list_id},
                       headers={'Authorization': 'Bearer ' + stranger_login['token']}, as_json=True)[0] in (401, 403, 404)
        assert card_db('SELECT listId FROM cards WHERE id=?', moved)[0] == sort_list

        # The sidebar's members (membersWidget): a board admin searches, adds
        # and removes one, with the REST API's own membership checks.
        active = lambda uid: card_db('SELECT isActive FROM board_members WHERE boardId=? AND userId=?', board_id, uid)
        page = request('GET', route, cookie=owner)[2]
        assert b'js-manage-board-members' in page and b'data-pop="add-member"' in page
        assert b'js-manage-board-members' not in request('GET', route, cookie=worker)[2]
        found = json.loads(request('GET', '/b/%s/members/search?q=STRAN' % board_id, cookie=owner)[2])
        assert [u['username'] for u in found] == ['stranger'], found
        card_db("UPDATE users SET profile_json=json_set(COALESCE(profile_json,'{}'),'$.fullname','Ää Stranger') WHERE id=?",
                users['stranger'])
        found = json.loads(request('GET', '/b/%s/members/search?' % board_id +
                                   urlencode({'q': 'Ää'}), cookie=owner)[2])
        assert [u['username'] for u in found] == ['stranger'], found
        assert json.loads(request('GET', '/b/%s/members/search?q=work' % board_id, cookie=owner)[2]) == [], 'already a member'
        assert json.loads(request('GET', '/b/%s/members/search?q=%%25' % board_id, cookie=owner)[2]) == [], 'text, not a pattern'
        assert request('GET', '/b/%s/members/search?q=stran' % board_id, cookie=worker)[0] == 404
        assert request('POST', '/b/%s/members' % board_id, {'userId': users['stranger']}, cookie=worker)[0] == 404
        assert active(users['stranger']) in (None, (0,))
        status, _, page, _ = request('POST', '/b/%s/members' % board_id, {'userId': users['stranger']}, cookie=owner)
        assert status == 200 and active(users['stranger']) == (1,)
        assert ('data-pop="remove-member-%s"' % users['stranger']).encode() in page
        assert ('data-pop="remove-member-%s"' % login['id']).encode() in page and \
            ('class="js-remove-member" href="#" data-user="%s"' % login['id']).encode() not in page, 'not oneself'
        # Negative: a member who is not an admin is offered no removal and
        # removes nobody; nobody who does not exist is added.
        assert b'js-remove-member' not in request('GET', route, cookie=worker)[2]
        assert request('POST', '/b/%s/members/%s/remove' % (board_id, users['stranger']), {}, cookie=worker)[0] == 404
        assert request('POST', '/b/%s/members' % board_id, {'userId': 'nobody'}, cookie=owner)[0] == 404
        status, _, page, _ = request('POST', '/b/%s/members/%s/remove' % (board_id, users['stranger']), {}, cookie=owner)
        assert status == 200 and active(users['stranger']) == (0,)
        assert ('data-user="%s"' % users['stranger']).encode() not in page, 'gone from the sidebar'
        assert request('POST', '/b/%s/members/%s/remove' % (board_id, users['stranger']), {}, cookie=owner)[0] == 404

        # WeKan's viewer (src/wlmd.pas): a Markdown link in a title is a link on
        # the minicard and in the card; HTML in it stays text.
        titled = sorted_ids['Banana']
        titled_path = '/b/%s/cards/%s' % (board_id, titled)
        assert request('POST', titled_path + '/title', {'title': '[Wekan](https://example.invalid/x) <b>no</b>'}, cookie=owner)[0] == 200
        page = request('GET', '%s/%s' % (route, titled), cookie=owner)[2]
        link = b'<a href="https://example.invalid/x" rel="nofollow noopener" target="_blank">Wekan</a> &lt;b&gt;no&lt;/b&gt;'
        for title_class in (b'minicard-title-text', b'card-details-title-edit-zone js-open-inlined-form'):
            assert b'<span class="' + title_class + b'"><span class="viewer">' + link in page
        assert request('POST', titled_path + '/title', {'title': '[x](javascript:alert(1)) <img src=x onerror=alert(1)>'}, cookie=owner)[0] == 200
        page = request('GET', route, cookie=owner)[2]
        assert b'href="javascript' not in page and b'<img src=x' not in page and b'&lt;img src=x onerror=alert(1)&gt;' in page
        assert request('POST', titled_path + '/title', {'title': 'Banana'}, cookie=owner)[0] == 200

        # #6712: a list folded per user, per swimlane (setListCollapsedState).
        key = '%s:%s' % (sort_list, lane)
        folded = lambda who=owner: ('class="list js-list list-collapsed" id="js-list-%s"' % sort_list).encode() in request('GET', route, cookie=who)[2]
        assert not folded() and b'js-collapse"' in request('GET', route, cookie=owner)[2]
        assert request('POST', '/_methods/setListCollapsedState', [board_id, key, True], cookie=owner, as_json=True)[0] == 200
        assert folded() and not folded(worker), "the owner's, not the worker's"
        assert request('POST', '/_methods/setListCollapsedState', [board_id, key, False], cookie=owner, as_json=True)[0] == 200
        assert not folded()
        # Negative: keys are ids (PrototypeBleed), the board one the user reads.
        for bad in ('__proto__.x', 'a:b:c', 'x"]', ':' + lane, ''):
            assert request('POST', '/_methods/setListCollapsedState', [board_id, bad, True], cookie=owner, as_json=True)[0] == 400, bad
        assert request('POST', '/_methods/setListCollapsedState', [board_id, key, 'yes'], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setListCollapsedState', [board_id, key, True], cookie=stranger, as_json=True)[0] == 403
        assert not folded()

        # Admin Panel / People (people.pug): a site admin edits a user, switches
        # Admin and Active, and makes a user with setCreateUser.
        user_row = lambda uid: card_db('SELECT username,isAdmin,loginDisabled,json_extract(profile_json,\'$.fullname\') FROM users WHERE id=?', uid)
        assert card_db('SELECT isAdmin FROM users WHERE id=?', login['id'])[0] == 1, 'the first account is the admin'
        page = request('GET', '/people', cookie=owner)[2]
        assert b'admin-panel-tabs' in page and b'data-id="people-setting"' in page and b'<td class="username">worker</td>' in page
        assert b'js-go-setting' in page and b'js-go-setting' not in request('GET', '/', cookie=worker)[2]
        assert ('data-pop="edit-user-%s"' % users['worker']).encode() in page
        assert ('class="text-green js-toggle-active-status" data-user-id="%s"' % users['worker']).encode() in page
        status, headers, _, _ = request('POST', '/admin/people/%s/edit' % users['worker'],
                                        {'username': 'worker', 'fullname': 'Renamed <Worker>', 'initials': 'RW',
                                         'email': 'worker@example.invalid', 'isAdmin': 'false', 'loginDisabled': 'false', 'password': ''}, cookie=owner)
        assert status == 303 and headers['Location'] == '/admin/people' and user_row(users['worker'])[3] == 'Renamed <Worker>'
        assert b'Renamed &lt;Worker&gt;' in request('GET', '/people', cookie=owner)[2]
        assert request('POST', '/admin/people/%s' % users['worker'], {'loginDisabled': 'true'}, cookie=owner)[0] == 303
        assert user_row(users['worker'])[2] == 1 and user_row(users['worker'])[3] == 'Renamed <Worker>', 'only Active changed'
        assert request('GET', route, cookie=worker)[0] in (302, 404), 'signed out when deactivated'
        assert request('POST', '/admin/people/%s' % users['worker'], {'loginDisabled': 'false'}, cookie=owner)[0] == 303
        assert user_row(users['worker'])[2] == 0
        worker = cookie_of('worker')
        # A new password signs the user in with it, and out of the old sessions.
        assert request('POST', '/admin/people/%s/edit' % users['silent'], {'username': 'silent', 'fullname': 'S', 'initials': '',
                       'email': '', 'isAdmin': 'false', 'loginDisabled': 'false', 'password': 'New-pass-99'}, cookie=owner)[0] == 303
        assert json.loads(request('POST', '/users/login', {'username': 'silent', 'password': 'New-pass-99'})[2]).get('token')
        assert 'token' not in json.loads(request('POST', '/users/login', {'username': 'silent', 'password': 'test-password'})[2])
        status, _, body, _ = request('POST', '/_methods/setCreateUser', ['Made User', 'made_user', 'MU', 'Made-pass-1', 'false', 'false',
                                     'made@example.invalid', [], [], []], cookie=owner, as_json=True)
        made = json.loads(body).get('result')
        assert status == 200 and made and user_row(made)[0] == 'made_user', body
        assert json.loads(request('POST', '/users/login', {'username': 'made_user', 'password': 'Made-pass-1'})[2]).get('token')
        # Negative: only a site admin, one's own admin and access stay, names
        # are WeKan's, an address and a username are one account's.
        assert request('GET', '/people', cookie=worker)[0] == 404
        assert request('POST', '/admin/people/%s' % login['id'], {'isAdmin': 'false'}, cookie=worker)[0] == 404
        assert request('POST', '/_methods/setCreateUser', ['X', 'x_user', 'X', 'pw-12345', 'false', 'false', 'x@example.invalid', [], [], []],
                       cookie=worker, as_json=True)[0] == 403
        assert request('POST', '/admin/people/%s' % login['id'], {'isAdmin': 'false', 'loginDisabled': 'true'}, cookie=owner)[0] == 303
        assert user_row(login['id'])[1:3] == (1, 0), "one's own"
        status, headers, _, _ = request('POST', '/admin/people/%s/edit' % users['worker'], {'username': 'made_user'}, cookie=owner)
        assert status == 303 and 'error=error-username-taken' in headers['Location'] and user_row(users['worker'])[0] == 'worker'
        status, headers, _, _ = request('POST', '/admin/people/%s/edit' % users['worker'], {'username': 'a b/c'}, cookie=owner)
        assert 'error=error-user-notCreated' in headers['Location']
        status, headers, _, _ = request('POST', '/admin/people/%s/edit' % users['worker'], {'username': 'worker', 'email': 'made@example.invalid'}, cookie=owner)
        assert 'error=error-email-taken' in headers['Location']
        assert request('POST', '/_methods/setCreateUser', ['X', 'made_user', 'X', 'pw-12345', 'false', 'false', 'y@example.invalid', [], [], []],
                       cookie=owner, as_json=True)[0] == 409
        assert request('POST', '/_methods/setCreateUser', ['X', 'y_user', 'X', 'pw-12345', 'yes', 'false', 'y@example.invalid', [], [], []],
                       cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/admin/people/nobody/edit', {'username': 'x'}, cookie=owner)[0] == 404

        # A refused sign-in in the HTML5 view: its own form again, with WeKan's
        # error, the typed username kept as text, the password toggle, no cookie.
        status, _, page, cookies = request('POST', '/sign-in', {'username': 'owner"<x>', 'password': 'wrong'})
        assert status == 403 and b'class="at-error js-login-error"' in page and b'password-toggle-btn' in page
        assert b'value="owner&quot;&lt;x&gt;"' in page and cookie_value(cookies, 'meteor_login_token') is None
        status, _, page, _ = request('POST', '/sign-in', {'username': 'owner', 'password': 'wrong'}, agent=IBROWSE)
        assert b'HTML 3.2' in page, 'the HTML4 view keeps its own form'

        # The HTML5 view's sign-up (signup.pug): WeKan's fields, two visibility
        # buttons, the address kept, signed in by the login cookie.
        page = request('GET', '/sign-up')[2]
        for field in (b'id="at-field-username"', b'id="at-field-email"', b'id="at-field-password"', b'id="at-field-password_again"'):
            assert field in page, field
        assert page.count(b'password-toggle-btn') == 2
        status, headers, _, cookies = request('POST', '/sign-up', {'username': 'html5_user', 'email': 'H5@Example.invalid',
                                                                  'password': 'pw-h5-123', 'confirm': 'pw-h5-123'})
        assert status == 302 and headers['Location'] == '/' and cookie_value(cookies, 'meteor_login_token')
        made = card_db("SELECT id FROM users WHERE username='html5_user'")[0]
        assert card_db('SELECT address FROM user_emails WHERE userId=?', made)[0] == 'h5@example.invalid'
        assert card_db('SELECT isAdmin FROM users WHERE id=?', made)[0] == 0
        # Negative: the form again with the error and what was typed - no
        # second account by a name or an address, no mismatch, no address.
        for form, code, key in [({'username': 'html5_user', 'email': 'x@example.invalid'}, 400, None),
                                ({'username': 'other_h5', 'email': 'h5@example.invalid'}, 409, None),
                                ({'username': 'other_h5', 'email': 'o@example.invalid', 'confirm': 'nope'}, 400, None),
                                ({'username': 'other_h5', 'email': ''}, 400, None)]:
            body = dict({'password': 'pw-h5-123', 'confirm': 'pw-h5-123'}, **form)
            status, _, page, cookies = request('POST', '/sign-up', body)
            assert status == code and b'class="at-error js-signup-error"' in page, (form, status)
            assert ('value="%s"' % form['username']).encode() in page and cookie_value(cookies, 'meteor_login_token') is None
        assert card_db("SELECT count(*) FROM users WHERE username='other_h5'")[0] == 0

        # The card's and the board's activities (activities.jade), in the
        # reader's language, every name escaped.
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, moved), {'title': 'Moved <b>x</b>'}, cookie=owner)[0] == 200
        page = request('GET', '%s/%s' % (route, moved), cookie=owner)[2]
        assert b'data-section="activities"' in page and b'class="activities js-card-activities"' in page
        act = card_db("SELECT id FROM activities WHERE cardId=? AND activityType='moveCard' ORDER BY createdAt LIMIT 1", moved)[0]
        assert ('<div class="activity" data-id="%s">' % act).encode() in page
        assert b'Moved &lt;b&gt;x&lt;/b&gt;' in page and b'Moved <b>x</b>' not in page
        assert b'js-sidebar-activities' in page and b'js-sidebar-activities' not in request('GET', route, cookie=worker)[2], 'for a board admin'
        assert request('POST', '/b/%s/cards/%s/title' % (board_id, moved), {'title': 'Cherry'}, cookie=owner)[0] == 200

        # The minicard's assignees, newest comments and "Mark as complete", as
        # the board's Card Settings show them.
        mini = lambda who=owner: request('GET', route, cookie=who)[2]
        card_db('INSERT OR IGNORE INTO card_members(cardId,userId) VALUES(?,?)', card_id, users['worker'])
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.allowsMembersOnMinicard') WHERE id=?", board_id)
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMembers': False}}])[0] == 200
        assert b'minicard-members' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMembersOnMinicard': True}}])[0] == 200
        assert b'class="minicard-members js-minicard-members" role="group" aria-label="Members"' in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMembers': True, 'allowsMembersOnMinicard': False}}])[0] == 200
        assert b'minicard-members' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMembersOnMinicard': True}}])[0] == 200
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.stickers',json(?)) WHERE id=?",
                json.dumps([{'icon': 'star', 'name': '<Review>', 'highlight': 'green'},
                            {'icon': 'bad icon', 'name': 'Invalid sticker'}]), card_id)
        sticker_page = mini()
        assert b'class="badge-icon minicard-sticker" role="img" aria-label="&lt;Review&gt;" title="&lt;Review&gt;"' in sticker_page
        assert b'fa-star sticker-green' in sticker_page and b'Invalid sticker' not in sticker_page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsStickersOnMinicard': False}}])[0] == 200
        assert b'minicard-stickers' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsStickersOnMinicard': True}}])[0] == 200
        card_db("UPDATE cards SET extra_json=json_remove(extra_json,'$.stickers') WHERE id=?", card_id)
        assert b'js-open-minicard-details-menu' in mini()
        assert b'js-open-minicard-details-menu' not in mini(worker)
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMinicardMenu': False}}])[0] == 200
        assert b'js-open-minicard-details-menu' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMinicardMenu': True}}])[0] == 200
        assert method('setCardCollapsedState', [board_id, card_id, True])[0] == 200
        page = mini()
        assert b'minicard-collapsed' in page
        assert b'aria-expanded="false" aria-label="Uncollapse"><i class="fa fa-caret-right" aria-hidden="true"' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMinicardCollapse': False}}])[0] == 200
        assert b'minicard-collapsed' not in mini() and b'js-collapse-minicard' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsMinicardCollapse': True}}])[0] == 200
        assert b'minicard-collapsed' in mini()
        assert method('setCardCollapsedState', [board_id, card_id, False])[0] == 200
        assert b'minicard-comments' not in mini() and b'js-toggle-card-complete' not in mini(), 'off by default'
        board_db('INSERT INTO board_labels(boardId,id,name,color) VALUES(?,?,?,?)', board_id, 'ltest1', 'Needs <review>', 'sky')
        card_db('INSERT INTO card_labels(cardId,labelId) VALUES(?,?)', card_id, 'ltest1')
        label = b'<div class="minicard-labels">'
        title = b'<div class="minicard-title">'
        page = mini()
        assert 0 <= page.rfind(title, 0, page.index(label)) < page.index(label)
        assert b'title="Needs &lt;review&gt;">Needs &lt;review&gt;</span>' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'labelsAboveTitleOnMinicard': True}}])[0] == 200
        assert method('setShowLabelTextOverride', [False])[0] == 200
        page = mini()
        assert 0 <= page.index(label) < page.index(title, page.index(label))
        assert b'title="Needs &lt;review&gt;" role="img" aria-label="Needs &lt;review&gt;"></span>' in page
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLabelsOnMinicard': False}}])[0] == 200
        assert label not in mini()
        assert method('setShowLabelTextOverride', [None])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsLabelsOnMinicard': True, 'labelsAboveTitleOnMinicard': False}}])[0] == 200
        card_db('DELETE FROM card_labels WHERE cardId=? AND labelId=?', card_id, 'ltest1')
        board_db('DELETE FROM board_labels WHERE boardId=? AND id=?', board_id, 'ltest1')
        assert b'minicard-swimlane-name' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsSwimlaneNameOnMinicard': True}}])[0] == 200
        assert b'aria-label="Swimlane: ' in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsShowListsOnMinicard': True}}])[0] == 200
        assert b'aria-label="List: ' in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsShowListsOnMinicard': False}}])[0] == 200
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsSwimlaneNameOnMinicard': False}}])[0] == 200
        assert b'check-list-sort' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardSortingByNumberOnMinicard': True}}])[0] == 200
        assert b'check-list-sort' in mini() and b'aria-label="Card sorting by number: ' in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardSortingByNumber': False}}])[0] == 200
        assert b'check-list-sort' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCardSortingByNumber': True, 'allowsCardSortingByNumberOnMinicard': False}}])[0] == 200
        with sqlite3.connect(database_paths[0]) as conn:
            conn.execute('BEGIN')
            try:
                conn.execute("UPDATE card_comments SET boardId='preview-fixture-board' WHERE cardId=? AND boardId=? AND text<>'Zebra quartz'", (card_id, board_id))
                conn.commit()
                assert b'aria-label="Comments: 1" title="Zebra quartz" aria-description="Zebra quartz"' in mini()
            finally:
                conn.execute("UPDATE card_comments SET boardId=? WHERE cardId=? AND boardId='preview-fixture-board'", (board_id, card_id))
        assert re.search(rb'minicard-comment-count" role="img" aria-label="Comments: [1-9][0-9]*"', mini())
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCommentCountOnMinicard': False}}])[0] == 200
        assert b'minicard-comment-count' not in mini()
        assert method('/boards/update', [{'_id': board_id}, {'$set': {'allowsCommentCountOnMinicard': True}}])[0] == 200
        card_db('INSERT INTO card_assignees(cardId,userId) VALUES(?,?)', card_id, users['worker'])
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsCommentsOnMinicard',json('true'),"
                 "'$.allowsDueCompleteOnMinicard',json('true')) WHERE id=?", board_id)
        page = mini()
        assert b'<div class="minicard-assignees js-minicard-assignees" role="group" aria-label="Assignees"><span class="member" title="Renamed &lt;Worker&gt;"><span class="member-initials" role="img" aria-label="Renamed &lt;Worker&gt;">RW</span></span>' in page
        assert b'<span class="minicard-comment-text">Zebra quartz</span>' in page and page.count(b'class="minicard-comment"') >= 3
        toggle = ('class="minicard-complete-toggle js-toggle-card-complete" href="#" data-card="%s" data-complete="true"' % card_id).encode()
        assert toggle in page and toggle not in mini(worker), 'not for a Worker'
        assert toggle + b' title="Mark as complete" aria-label="Mark as complete"' in page
        status, _, _, _ = request('POST', card_path + '/complete', {'complete': 'true'}, cookie=owner)
        assert status == 204 and card_db('SELECT dueComplete FROM cards WHERE id=?', card_id)[0] == 1
        assert ('data-card="%s" data-complete="false"' % card_id).encode() in mini()
        assert b'class="badge minicard-complete-status">Completed</span>' in mini(worker)
        assert b'minicard-complete-status' not in mini()

        # Negative: no non-member, and the assignees follow the board's setting.
        assert request('POST', card_path + '/complete', {'complete': 'false'}, cookie=stranger)[0] == 403
        assert card_db('SELECT dueComplete FROM cards WHERE id=?', card_id)[0] == 1
        assert request('POST', card_path + '/complete', {'complete': 'false'}, cookie=owner)[0] == 204
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsAssigneeOnMinicard',json('false')) WHERE id=?", board_id)
        assert b'minicard-assignees' not in mini()
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.allowsAssigneeOnMinicard','$.allowsCommentsOnMinicard',"
                 "'$.allowsDueCompleteOnMinicard') WHERE id=?", board_id)
        card_db('DELETE FROM card_assignees WHERE cardId=?', card_id)

        # #5729: the user's own same width for every list, and personal widths
        # while the board allows them; a width is 200 to 1000 (#6465).
        call = lambda name, args, who=owner: request('POST', '/_methods/' + name, args, cookie=who, as_json=True)
        styled = lambda w, who=owner: ('id="js-list-%s" data-list="%s" data-swimlane="%s" style="--list-width:%dpx;"'
                                       % (sort_list, sort_list, lane, w)).encode() in request('GET', route, cookie=who)[2]
        assert call('setFixedListWidthEnabled', [board_id, True])[0] == 200 and styled(220), 'the default width'
        assert call('setFixedListWidth', [board_id, 360])[0] == 200 and styled(360) and not styled(360, worker)
        status, _, body, _ = call('setFixedListWidth', [board_id, 150])
        assert status == 400 and json.loads(body)['error'] == 'invalid-width' and styled(360)
        assert call('setFixedListWidth', [board_id, 5000])[0] == 400 and call('setFixedListWidth', [board_id, '300'])[0] == 400
        assert call('setFixedListWidthEnabled', [board_id, False])[0] == 200 and not styled(360)
        assert call('applyListWidthToStorage', [board_id, sort_list, 410, 410])[0] == 200 and not styled(410), 'not allowed yet'
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.allowsPersonalListWidth',json('true')) WHERE id=?", board_id)
        assert styled(410) and not styled(410, worker)
        # Negative: keys are ids and never an object's own (PrototypeBleed), and
        # a board the user reads.
        for key in ('__proto__', 'constructor', 'prototype'):
            assert call('applyListWidthToStorage', [board_id, key, 300, 300])[0] == 400, key
        assert call('applyListWidthToStorage', [board_id, 'x"]', 300, 300])[0] == 400
        assert call('setFixedListWidthEnabled', [board_id, True], stranger)[0] == 403
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.allowsPersonalListWidth') WHERE id=?", board_id)
        assert not styled(410)

        # editProfilePopup and WeKan's setUsername/setEmail: one's own name and
        # initials; username and address for a site admin, or where Admin Panel
        # allows it (off in a store without accountSettings).
        page = request('GET', '/', cookie=worker)[2]
        assert b'class="js-edit-profile"' in page and b'data-pop="edit-profile"' in page
        assert b'class="js-profile-username" type="text" value="worker" readonly' in page, 'not changeable by a member'
        status, headers, _, _ = request('POST', '/profile', {'fullname': 'Worker <Two>', 'initials': 'W2'}, cookie=worker)
        assert status == 303 and user_row(users['worker'])[3] == 'Worker <Two>'
        assert request('POST', '/_methods/setUsername', ['renamed_worker', users['worker']], cookie=worker, as_json=True)[0] == 403
        assert request('POST', '/_methods/setEmail', ['w2@example.invalid', users['worker']], cookie=worker, as_json=True)[0] == 403
        assert request('POST', '/_methods/setUsername', ['taken', login['id']], cookie=worker, as_json=True)[0] == 403, 'nobody else'
        assert user_row(users['worker'])[0] == 'worker'
        assert request('POST', '/_methods/setUsername', ['worker_two', users['worker']], cookie=owner, as_json=True)[0] == 200
        assert user_row(users['worker'])[0] == 'worker_two'
        status, _, body, _ = request('POST', '/_methods/setUsername', ['made_user', users['worker']], cookie=owner, as_json=True)
        assert status == 409 and json.loads(body)['error'] == 'username-already-taken'
        assert request('POST', '/_methods/setUsername', ['a/b', users['worker']], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setEmail', ['made@example.invalid', users['worker']], cookie=owner, as_json=True)[0] == 409
        assert request('POST', '/_methods/setEmail', ['Worker2@Example.invalid', users['worker']], cookie=owner, as_json=True)[0] == 200
        assert card_db('SELECT address,verified FROM user_emails WHERE userId=?', users['worker']) == ('worker2@example.invalid', 0)
        assert request('POST', '/_methods/setUsername', ['worker', users['worker']], cookie=owner, as_json=True)[0] == 200

        # Multi-Selection: a list's cards selected, then archived together with
        # WeKan's archiveSelectedCards - the whole selection checked first.
        page = request('GET', route, cookie=owner)[2]
        assert b'js-multiselection-activate' in page and b'js-multiselection-view is-hidden' in page and b'js-select-cards' in page
        assert b'js-multiselection-activate' not in request('GET', route, cookie=commenter)[2]
        arch = lambda ids, who=owner, board=board_id: request('POST', '/_methods/archiveSelectedCards', [board, ids], cookie=who, as_json=True)
        pair = [sorted_ids['Apple'], sorted_ids['Damson']]
        assert arch(pair, stranger)[0] == 403 and arch(pair + ['nope'])[0] == 400 and arch([])[0] == 400
        assert arch([pair[0], 5])[0] == 400
        assert card_db('SELECT count(*) FROM cards WHERE id IN (?,?) AND archived=0', *pair)[0] == 2, 'nothing archived by a refused selection'
        # A late failure must roll back earlier cards and their activity rows.
        card_db("CREATE TRIGGER stop_second BEFORE UPDATE OF archived ON cards "
                "WHEN NEW.id='%s' AND NEW.archived=1 BEGIN SELECT RAISE(ABORT,'test'); END" % pair[1])
        try:
            assert arch(pair)[0] == 500
            assert card_db('SELECT count(*) FROM cards WHERE id IN (?,?) AND archived=0', *pair)[0] == 2
            assert card_db("SELECT count(*) FROM activities WHERE activityType='archivedCard' AND cardId IN (?,?)", *pair)[0] == 0
        finally:
            card_db("DROP TRIGGER stop_second")
        status, _, body, _ = arch(pair + [pair[0]])
        assert status == 200 and json.loads(body)['result'] == {'archived': 2}, ('each card once', body)
        assert card_db('SELECT count(*) FROM cards WHERE id IN (?,?) AND archived=1', *pair)[0] == 2
        assert card_db("SELECT count(*) FROM activities WHERE activityType='archivedCard' AND cardId IN (?,?)", *pair)[0] == 2
        assert arch(pair)[0] == 400, 'not archived twice'
        for cid in pair:
            assert request('POST', '/b/%s/archive/restore' % board_id, {'kind': 'cards', 'id': cid}, cookie=owner)[0] == 200

        # The board's visibility (boardVisibilityList), by a board admin, and
        # #3249: an instance board read by every signed-in user, edited only
        # by its members, never seen signed out.
        page = request('GET', route, cookie=owner)[2]
        assert b'js-change-visibility' in page and b'data-pop="visibility"' in page and b'fa fa-lock' in page
        assert b'js-change-visibility' not in request('GET', route, cookie=worker)[2]
        visibility = lambda: board_db('SELECT permission FROM boards WHERE id=?', board_id)[0]
        assert request('POST', '/b/%s/visibility' % board_id, {'visibility': 'instance'}, cookie=worker)[0] == 403
        assert request('POST', '/b/%s/visibility' % board_id, {'visibility': 'everyone'}, cookie=owner)[0] == 400
        assert visibility() == 'private'
        outsider = 'meteor_login_token=' + cookie_value(request('POST', '/sign-in', {'username': 'html5_user', 'password': 'pw-h5-123'})[3], 'meteor_login_token')
        assert request('GET', route, cookie=outsider)[0] == 404
        status, headers, _, _ = request('POST', '/b/%s/visibility' % board_id, {'visibility': 'instance'}, cookie=owner)
        assert status == 303 and visibility() == 'instance' and b'fa fa-users' in request('GET', route, cookie=owner)[2]
        assert request('GET', route, cookie=outsider)[0] == 200, 'any signed-in user reads it'
        h5 = json.loads(request('POST', '/users/login', {'username': 'html5_user', 'password': 'pw-h5-123'})[2])
        assert request('POST', '/api/boards/%s/lists/%s/cards' % (board_id, list_id), {'title': 'Not a member', 'authorId': h5['id'],
                       'swimlaneId': lane}, headers={'Authorization': 'Bearer ' + h5['token']}, as_json=True)[0] != 200, 'only members edit it'
        assert request('GET', route)[0] in (302, 404), 'never signed out'
        assert request('POST', '/b/%s/visibility' % board_id, {'visibility': 'private'}, cookie=owner)[0] == 303
        assert visibility() == 'private' and request('GET', route, cookie=outsider)[0] == 404

        def check_method_sessions():
            methods = json.loads((ROOT / 'security/methods.json').read_text())
            for method_name in methods['session']:
                endpoint = '/_methods/' + quote(method_name, safe='')
                status, _, reply, _ = request('POST', endpoint, [], as_json=True)
                assert status == 401 and json.loads(reply)['error'] == 401, (method_name, status)
            assert request('POST', '/_methods/unknownFixture', [], cookie=owner, as_json=True)[0] == 404
        check_method_sessions()
        print(f'PASS: HTML5 method session requirements and unknown method refusal ({backend} SQLite)')

        # WeKan's password policy (passwordPolicy.js): getPasswordPolicy answers
        # signed out; an enforced minimum refuses a shorter password at sign-up.
        status, _, body, _ = request('POST', '/_methods/getPasswordPolicy', [], as_json=True)
        assert status == 200 and json.loads(body)['result'] == {'minLength': 9, 'enforce': True}, body
        assert b'minlength="9"' in request('GET', '/sign-up')[2]
        status, _, page, _ = request('POST', '/sign-up', {'username': 'short_pw', 'email': 'short@example.invalid',
                                                        'password': 'Eight-88', 'confirm': 'Eight-88'})
        assert status == 400 and b'js-signup-error' in page and card_db("SELECT count(*) FROM users WHERE username='short_pw'")[0] == 0
        status, _, page, _ = request('POST', '/sign-up', {'username': 'short_pw', 'password': 'Eight-88', 'confirm': 'Eight-88'}, agent='Welite-test')
        assert card_db("SELECT count(*) FROM users WHERE username='short_pw'")[0] == 0, 'the HTML4 view refuses it too'
        status, headers, _, _ = request('POST', '/sign-up', {'username': 'nine_pw', 'email': 'nine@example.invalid',
                                                           'password': 'Nine-9999', 'confirm': 'Nine-9999'})
        assert status == 302 and card_db("SELECT count(*) FROM users WHERE username='nine_pw'")[0] == 1, 'exactly long enough'
        assert request('POST', '/sign-up', {'username': 'long_pw', 'email': 'long@example.invalid', 'password': 'x' * 513,
                                            'confirm': 'x' * 513})[0] == 400

        # #5462/#5997: a list's order by WeKan's updateListSort and by the
        # collection's own update - write access only, and it persists.
        list_sort = lambda: card_db('SELECT sort FROM lists WHERE id=?', sort_list)[0]
        before = list_sort()
        status, _, body, _ = call('updateListSort', [sort_list, board_id, {'sort': -999}], commenter)
        assert status == 403 and json.loads(body)['error'] == 'permission-denied'
        status, _, body, _ = call('/lists/update', [{'_id': sort_list}, {'$set': {'sort': -999}}], commenter)
        assert status == 403 and json.loads(body) == {'error': 403, 'reason': 'Access denied'}
        assert list_sort() == before, 'the order is unchanged after refused attempts'
        assert call('updateListSort', [sort_list, board_id, {'sort': -3}])[0] == 200 and list_sort() == -3
        # Negative: no other field, no swimlane of another board, no list of another board.
        status, _, body, _ = call('updateListSort', [sort_list, board_id, {'title': 'x'}])
        assert status == 400 and json.loads(body)['error'] == 'invalid-field'
        assert call('updateListSort', [sort_list, board_id, {'swimlaneId': 'elsewhere'}])[0] == 400
        assert call('updateListSort', [other_list, board_id, {'sort': 1}])[0] == 403
        assert call('updateListSort', [sort_list, board_id, {'sort': before}])[0] == 200

        # #1426 Accounts.verifyEmail: the link verifies the address and signs
        # the account in; a used, unknown or too old token does nothing.
        made_id = card_db("SELECT id FROM users WHERE username='made_user'")[0]
        set_tokens = lambda tokens: card_db("UPDATE users SET services_json=json_set(services_json,'$.email',json(?)) WHERE id=?",
                                            json.dumps({'verificationTokens': tokens}), made_id)
        verified = lambda: card_db('SELECT verified FROM user_emails WHERE userId=?', made_id)[0]
        set_tokens([{'token': 'old-token', 'address': 'made@example.invalid', 'when': '2001-01-01T00:00:00.000Z'},
                    {'token': 'good-token', 'address': 'made@example.invalid', 'when': time.strftime('%Y-%m-%dT%H:%M:%S.000Z', time.gmtime())}])
        assert verified() == 0
        for bad in ('not-a-real-token', 'old-token'):
            status, headers, _, cookies = request('GET', '/verify-email/' + bad)
            assert status == 302 and headers['Location'] == '/sign-in' and cookie_value(cookies, 'meteor_login_token') is None, bad
        assert verified() == 0, 'neither an unknown nor a too old token verifies'
        status, headers, _, cookies = request('GET', '/verify-email/good-token')
        assert status == 302 and headers['Location'] == '/' and cookie_value(cookies, 'meteor_login_token')
        assert verified() == 1
        signed = 'meteor_login_token=' + cookie_value(cookies, 'meteor_login_token')
        home = request('GET', '/', cookie=signed)
        assert b'made_user' in home[2], ('signed in as the account', home[0], home[1].get('Location'))
        left = json.loads(card_db("SELECT json_extract(services_json,'$.email.verificationTokens') FROM users WHERE id=?", made_id)[0])
        assert [t['token'] for t in left] == ['old-token'], 'the used token is gone'
        assert request('GET', '/verify-email/good-token')[1]['Location'] == '/sign-in', 'and cannot be used again'

        # Board invitations (sidebar.jade): accepted or declined from the
        # sidebar; nobody forges one (InviteProfileBleed, #4730).
        invite = lambda uid: card_db("UPDATE users SET profile_json=json_set(profile_json,'$.invitedBoards',json(?)) WHERE id=?",
                                     json.dumps([board_id]), uid)
        invited = lambda uid: board_id in json.loads(card_db("SELECT COALESCE(json_extract(profile_json,'$.invitedBoards'),'[]') FROM users WHERE id=?", uid)[0])
        member_active = lambda uid: card_db('SELECT isActive FROM board_members WHERE boardId=? AND userId=?', board_id, uid)[0]
        invite(users['silent'])
        # Its password was changed in Admin Panel / People above.
        silent = 'meteor_login_token=' + cookie_value(request('POST', '/sign-in', {'username': 'silent', 'password': 'New-pass-99'})[3], 'meteor_login_token')
        assert b'js-member-invite-accept' in request('GET', route, cookie=silent)[2]
        assert b'js-member-invite-accept' not in request('GET', route, cookie=owner)[2]
        acc = call('acceptInvite', [board_id], silent)
        assert json.loads(acc[2]).get('result') is True, acc[:3:2]
        assert not invited(users['silent']) and member_active(users['silent']) == 1
        invite(users['silent'])
        assert json.loads(call('quitBoard', [board_id], silent)[2])['result'] is True
        assert not invited(users['silent']) and member_active(users['silent']) == 0, 'declined'
        # Negative: no invitation, no acceptance; the account is not written
        # by the client; a non-member quits nothing.
        status, _, body, _ = call('/users/update', [{'_id': users['silent']}, {'$addToSet': {'profile.invitedBoards': board_id}}], silent)
        assert status == 403 and json.loads(body) == {'error': 403, 'reason': 'Access denied'} and not invited(users['silent'])
        assert json.loads(call('acceptInvite', [board_id], silent)[2])['result'] is False
        assert member_active(users['silent']) == 0, 'a removed member does not reactivate'
        assert call('quitBoard', [board_id], silent)[0] == 403
        card_db('UPDATE board_members SET isActive=1 WHERE boardId=? AND userId=?', board_id, users['silent'])

        # Notifications (boardNotificationRecipients.js): a comment notifies the
        # board's watchers and those it mentions, active members who watch or
        # track the board, each once; never its author, nobody muted (#6658).
        notes = lambda uid: json.loads(card_db("SELECT COALESCE(json_extract(profile_json,'$.notifications'),'[]') FROM users WHERE id=?", uid)[0])
        comment_on = lambda text, who=owner: request('POST', '/b/%s/cards/%s/comments' % (board_id, card_id), {'comment': text}, cookie=who)
        for uid in (users['worker'], login['id']):
            card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notifications',json('[]')) WHERE id=?", uid)
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'watching'}]), board_id)
        assert comment_on('Plain words')[0] == 200
        got = notes(users['worker'])
        assert len(got) == 1 and got[0]['read'] is None
        act = card_db('SELECT activityType,json_extract(data_json,\'$.commentId\') FROM activities WHERE id=?', got[0]['activity'])
        assert act[0] == 'addComment' and act[1], 'the addComment activity it points to'
        assert notes(login['id']) == [], 'never the author'
        # A mention reaches a member who tracks the board; a muted one gets nothing.
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': login['id'], 'level': 'tracking'}]), board_id)
        assert comment_on('@owner look', worker)[0] == 200
        assert len(notes(login['id'])) == 1, 'mentioned and tracking'
        assert len(notes(users['worker'])) == 1, 'the author of the mention, muted now, gets no more'
        # Watching the card itself notifies, the board muted or not.
        assert card_watchers() == [users['worker']]
        assert comment_on('@worker on a card you watch')[0] == 200
        assert len(notes(users['worker'])) == 2
        card_db("UPDATE cards SET extra_json=json_set(extra_json,'$.watchers',json('[]')) WHERE id=?", card_id)
        assert comment_on('@worker and nobody else')[0] == 200
        assert len(notes(users['worker'])) == 2, 'a mention does not opt a muted member back in'
        assert comment_on('@owner personal reminder')[0] == 200
        assert len(notes(login['id'])) == 2, 'a direct self-mention still reaches a tracking author'
        # The card's other activities notify the same way (activities.js):
        # moved, put on the card - the member it is about takes part (#5833) -
        # and archived; a muted member is told nothing.
        kinds = lambda uid: [card_db('SELECT activityType FROM activities WHERE id=?', n['activity'])[0] for n in notes(uid)]
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notifications',json('[]')) WHERE id=?", users['worker'])
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'watching'}]), board_id)
        assert request('POST', card_path + '/move-to', {'listId': second_list, 'swimlaneId': lane}, cookie=owner)[0] == 200
        assert request('POST', card_path + '/move-to', {'listId': list_id, 'swimlaneId': lane}, cookie=owner)[0] == 200
        assert kinds(users['worker']) == ['moveCard', 'moveCard'], kinds(users['worker'])
        assert notes(login['id']) == [] or 'moveCard' not in kinds(login['id']), 'never the one who moved it'
        card_db('DELETE FROM card_members WHERE cardId=? AND userId=?', card_id, users['worker'])
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'tracking'}]), board_id)
        assert request('POST', '%s/members/%s' % (card_path, users['worker']), {}, cookie=owner)[0] == 200
        assert kinds(users['worker'])[-1] == 'joinMember', kinds(users['worker'])
        assert request('POST', '%s/members/%s' % (card_path, users['worker']), {}, cookie=owner)[0] == 200
        assert kinds(users['worker'])[-1] == 'unjoinMember', kinds(users['worker'])
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.watchers') WHERE id=?", board_id)
        before = len(notes(users['worker']))
        assert request('POST', '%s/members/%s' % (card_path, users['worker']), {}, cookie=owner)[0] == 200
        assert request('POST', '%s/members/%s' % (card_path, users['worker']), {}, cookie=owner)[0] == 200
        assert len(notes(users['worker'])) == before, 'muted: put on the card and off it, told nothing'
        # Negative: a change that writes no activity notifies nobody.
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'watching'}]), board_id)
        before = len(notes(users['worker']))
        assert request('POST', card_path + '/move-to', {'listId': list_id, 'swimlaneId': lane}, cookie=owner)[0] == 200
        assert len(notes(users['worker'])) == before, 'a move to where it is is no move'
        api = (ROOT / 'src/wlapi.pas').read_text()
        at = api.index('function NotificationsSql(')
        guard = api[at:api.index('function AddViewComment(', at)]
        assert "SharedSettingOn(Db,'disableNotifications')" in guard and 'EXISTS(SELECT 1 FROM activities WHERE id=' in guard
        assert b'"notifications":[' in request('GET', '/api/user', cookie=owner)[2]
        board_db("UPDATE boards SET settings_json=json_remove(settings_json,'$.watchers') WHERE id=?", board_id)

        # #6704: the comment editor's @ mention menu is drawn from the board's
        # active members, carried as JSON on the textarea - escaped, so a full
        # name cannot end the attribute; an inactive member is not offered.
        def mentions():
            page = request('GET', '%s/%s' % (route, card_id), cookie=owner)[2].decode()
            found = re.search(r'<textarea class="editor js-new-comment-input"[^>]* data-mentions="([^"]*)"', page)
            assert found, 'the comment editor carries the members'
            return {m['u']: m['f'] for m in json.loads(html.unescape(found.group(1)))}
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.fullname',?) WHERE id=?", 'Wor"ker <b>&amp;', users['worker'])
        got = mentions()
        assert got['worker'] == 'Wor"ker <b>&amp;' and 'owner' in got, got
        card_db('UPDATE board_members SET isActive=0 WHERE boardId=? AND userId=?', board_id, users['silent'])
        assert 'silent' not in mentions(), 'an inactive member is not offered'
        card_db('UPDATE board_members SET isActive=1 WHERE boardId=? AND userId=?', board_id, users['silent'])
        card_db("UPDATE users SET profile_json=json_remove(profile_json,'$.fullname') WHERE id=?", users['worker'])
        # Negative: the menu writes names as text, never as markup.
        js = (ROOT / 'public/static/welite.js').read_text()
        menu = js[js.index('function mentionUpdate'):js.index("document.addEventListener('input'")]
        assert 'textContent' in menu and 'innerHTML' not in menu and 'insertAdjacentHTML' not in menu

        # The notifications drawer (notificationsDrawer, Weddy's
        # notifications_drawer.go): newest first, the act-* sentence with the
        # board, the actor and the names in bold, the card a link to it.
        title = card_db('SELECT title FROM cards WHERE id=?', card_id)[0]
        for aid, kind, board, at in (('drawer-a1', 'createCard', board_id, '2026-11-26T01:00:00.000Z'),
                                     ('drawer-a2', 'addComment', board_id, '2026-11-26T02:00:00.000Z'),
                                     ('drawer-a3', 'createCard', 'no-such-board', '2026-11-26T03:00:00.000Z'),
                                     ('drawer-a4', 'createBoard', board_id, '2026-11-26T04:00:00.000Z'),
                                     ('drawer-a5', 'noSentenceOfItsOwn<b>', board_id, '2026-11-26T05:00:00.000Z')):
            card_db('INSERT INTO activities(id,activityType,userId,boardId,cardId,createdAt,data_json) VALUES(?,?,?,?,?,?,?)',
                    aid, kind, users['worker'], board, card_id if kind != 'createBoard' else None, at,
                    json.dumps({'cardTitle': 'Shown <i>title</i>'}) if aid == 'drawer-a2' else '{}')
        later = int(time.time() * 1000) + 24 * 3600000
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notifications',json(?)) WHERE id=?", json.dumps([
            {'activity': 'drawer-a1', 'read': None}, {'activity': 'drawer-a2', 'read': '2026-11-26T02:30:00.000Z'},
            {'activity': 'drawer-a3', 'read': None}, {'activity': 'drawer-a4', 'read': None, 'showAt': later},
            {'activity': 'drawer-a5', 'read': None}, {'activity': 'drawer-missing', 'read': None}]), login['id'])
        def drawer():
            page = request('GET', route, cookie=owner)[2].decode()
            body = page[page.index('<section id="notifications-drawer"'):page.index('</section>', page.index('<section id="notifications-drawer"'))]
            return body, re.findall(r'<li class="notification([^"]*)" data-activity="([^"]*)"', body)
        body, rows = drawer()
        assert [r[1] for r in rows] == ['drawer-a5', 'drawer-a2', 'drawer-a1'], rows
        assert [r[0] for r in rows] == ['', ' is-read', ''], 'the read one is marked'
        link = '<b><a href="/b/%s/' % board_id
        assert link in body and ('/%s">&quot;%s&quot;</a></b>' % (card_id, title)) in body, body
        assert '&quot;Shown &lt;i&gt;title&lt;/i&gt;&quot;' in body and '<i>title' not in body, 'the activity\'s title, escaped'
        assert 'noSentenceOfItsOwn&lt;b&gt;' in body and 'OfItsOwn<b>' not in body, 'an unknown type shows itself, as text'
        assert '__card__' not in body and '__list__' not in body
        assert 'class="menu-item mark-all-read"' in body and 'class="menu-item delete-all" href="#" data-confirm="' in body
        # #5171: the board's entries in one row when the member groups by board.
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notificationDelivery',json(?)) WHERE id=?",
                json.dumps({'tray': {'grouping': 'board'}}), login['id'])
        body, rows = drawer()
        assert '<li class="notification-group" data-key="board:%s">' % board_id in body and '>&#9656; 3 ' in body, body
        assert [r[0] for r in rows] == ['', ' is-read is-group-rest', ' is-group-rest'], rows
        # Pin the ungrouped display for the read-state assertion even when
        # this backend inherits a board or site delivery default.
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notificationDelivery.tray.grouping','none') WHERE id=?",
                login['id'])
        # The menu: all read, then none; nobody signed in changes nothing.
        assert request('POST', '/notifications/read-all', {})[0] in (302, 303, 401, 403, 404)
        assert notes(login['id'])[0]['read'] is None, 'nobody signed in marks nothing read'
        assert request('POST', '/notifications/read-all', {}, cookie=owner)[0] == 200
        assert card_db("SELECT json_type(profile_json,'$.notifications') FROM users WHERE id=?", login['id']) == ('array',)
        assert all(n['read'] for n in notes(login['id'])), notes(login['id'])
        _, read_rows = drawer()
        assert read_rows == [(' is-read', activity) for activity in ('drawer-a5', 'drawer-a2', 'drawer-a1')], read_rows
        assert request('POST', '/notifications/delete-all', {}, cookie=worker)[0] == 200
        assert len(notes(login['id'])) == 6, "one user's menu leaves another's notifications"
        assert request('POST', '/notifications/delete-all', {}, cookie=owner)[0] == 200
        assert notes(login['id']) == [] and drawer()[1] == []
        card_db("DELETE FROM activities WHERE id LIKE 'drawer-a%'")
        # TrayBleed: the tray's own writes of the user's own entries pass -
        # read at a date, unread, removed - and nothing else does.
        tray = lambda mod, who=owner, uid=None: call('/users/update', [{'_id': uid or login['id']}, mod], who)[0]
        card_db("UPDATE users SET profile_json=json_set(profile_json,'$.notifications',json(?)) WHERE id=?",
                json.dumps([{'activity': 'own-1', 'read': None}, {'activity': 'own-2', 'read': None}]), login['id'])
        assert tray({'$set': {'profile.notifications.0.read': '2026-11-26T10:00:00.000Z'}}) == 200
        assert notes(login['id'])[0]['read'] == '2026-11-26T10:00:00.000Z' and notes(login['id'])[1]['read'] is None
        assert tray({'$set': {'profile.notifications.1.read': {'$date': 1764151200000}}}) == 200
        assert notes(login['id'])[1]['read'].startswith('2025-11-26T10:00:00'), notes(login['id'])
        assert tray({'$set': {'profile.notifications.0.read': None}}) == 200 and notes(login['id'])[0]['read'] is None
        assert tray({'$unset': {'profile.notifications.1.read': 1}}) == 200 and 'read' not in notes(login['id'])[1]
        assert tray({'$pull': {'profile.notifications': {'activity': 'own-1'}}}) == 200
        assert [n['activity'] for n in notes(login['id'])] == ['own-2']
        assert card_db("SELECT json_type(profile_json,'$.notifications') FROM users WHERE id=?", login['id']) == ('array',)
        # Negative: no entry added, rewritten or given another activity, no
        # text as a date, no other user's tray, nothing beside it.
        for mod in ({'$push': {'profile.notifications': {'activity': 'foreign'}}},
                    {'$set': {'profile.notifications': [{'activity': 'foreign'}]}},
                    {'$set': {'profile.notifications.0.activity': 'foreign'}},
                    {'$set': {'profile.notifications.0.read': 'yesterday'}},
                    {'$set': {'profile.notifications.0': {'activity': 'foreign'}}},
                    {'$addToSet': {'profile.notifications': {'activity': 'foreign'}}},
                    {'$set': {'profile.notifications.0.read': None, 'profile.fullname': 'x'}},
                    {'$set': {'profile.notifications.0.read': None}, '$push': {'profile.notifications': {'activity': 'x'}}}):
            assert tray(mod) == 403, mod
        assert tray({'$set': {'profile.notifications.0.read': None}}, uid=users['worker']) == 403
        assert tray({'$set': {'profile.notifications.0.read': None}}, who=None) in (401, 403)
        assert [n['activity'] for n in notes(login['id'])] == ['own-2'], notes(login['id'])
        api = (ROOT / 'src/wlapi.pas').read_text()
        at = api.index('function ViewUsersUpdate(')
        assert "'TrayBleed','ddp:user-notifications'" in api[at:api.index('finally Args.Free;end;', at)], 'an attempt is recorded'

        # WeKan's header: Home, the collapse toggle and the title, then the
        # mobile/desktop toggle; setMobileMode keeps the choice, a boolean.
        page = request('GET', route, cookie=owner)[2]
        at = [page.find(x) for x in (b'class="header-home-link"', b'js-toggle-header-icons-collapsed',
                                     b'class="header-page-title', b'class="mobile-mode-toggle js-header-collapsible-icon"')]
        assert -1 not in at and at == sorted(at), at
        assert b'data-profile=""' in page
        mobile = lambda: card_db("SELECT json_type(profile_json,'$.mobileMode') FROM users WHERE id=?", login['id'])[0]
        assert request('POST', '/_methods/setMobileMode', [True], cookie=owner, as_json=True)[0] == 200 and mobile() == 'true'
        assert b'data-profile="true"' in request('GET', route, cookie=owner)[2]
        assert request('POST', '/_methods/setMobileMode', [False], cookie=owner, as_json=True)[0] == 200 and mobile() == 'false'
        assert b'data-profile="false"' in request('GET', route, cookie=owner)[2]
        # Negative: only a boolean, only signed in, and only one's own.
        for args in (['true'], [1], [None], [], [True, True], [{'$set': 1}]):
            assert request('POST', '/_methods/setMobileMode', args, cookie=owner, as_json=True)[0] == 400, args
        assert request('POST', '/_methods/setMobileMode', [True], as_json=True)[0] == 401
        assert mobile() == 'false'
        assert b'data-profile=""' in request('GET', route, cookie=worker)[2], "another user's choice is theirs"

        # ?ui=html4 switches a modern browser to HTML4, and the cookie keeps it;
        # the login cookie's session is the HTML4 view's session then.
        status, _, page, cookies = request('GET', '/?ui=html4', cookie=owner)
        assert status == 200 and b'HTML 3.2' in page and cookie_value(cookies, 'welite-ui') == 'html4'
        assert b'View Board' in page and ('name="sessionId" value="%s"' % token).encode() in page
        status, _, page, _ = request('GET', '/', cookie=owner + '; welite-ui=html4')
        assert b'HTML 3.2' in page
        # The HTML4 toggle: a POST with the session, into the HTML5 view's cookie.
        # The same browser, now in the HTML4 view (a session belongs to its browser).
        status, headers, _, cookies = request('POST', route + '?ui=html5',
                                              {'nav_view': '1', 'sessionId': token}, cookie='welite-ui=html4')
        assert status == 303 and headers['Location'] == route, (status, headers)
        assert cookie_value(cookies, 'meteor_login_token') == token and cookie_value(cookies, 'welite-ui') == 'html5'
        # Negative: another browser presenting the session gets no login cookie from it.
        status, headers, _, cookies = request('POST', route + '?ui=html5',
                                              {'nav_view': '1', 'sessionId': token}, agent=IBROWSE)
        assert status == 303 and cookie_value(cookies, 'meteor_login_token') is None
        # Negative: a toggle with no valid session sets no login cookie.
        status, headers, _, cookies = request('POST', '/?ui=html5', {'nav_view': '1', 'sessionId': 'f' * 64}, agent=IBROWSE)
        assert status == 303 and cookie_value(cookies, 'meteor_login_token') is None

        # WeKan's mobile view (isMiniScreen): every list of a swimlane a
        # compact row, the current one (welite-list) opened in its own lane.
        page = request('GET', route, cookie=owner + '; welite-mobile=1')[2].decode()
        rows = re.findall(r'<a class="mini-list js-select-list js-list mobile-view" id="js-list-([^"]+)"', page)
        assert list_id in rows and 'class="list-body' not in page, rows
        lane_of = re.search(r'data-list="%s" data-swimlane="([^"]+)"' % re.escape(list_id), page).group(1)
        page = request('GET', route, cookie=owner + '; welite-mobile=1; welite-list=' + quote(list_id + ':' + lane_of))[2].decode()
        assert ('class="list js-list mobile-view" id="js-list-%s"' % list_id) in page and 'class="list-body' in page
        lane = page[page.index('id="swimlane-%s"' % lane_of):]
        lane = lane[:lane.find('class="swimlane ', 10) if lane.find('class="swimlane ', 10) > 0 else len(lane)]
        assert 'mini-list' not in lane, 'only the current list in its lane'
        # Negative: desktop by default, and a current list of no lane is none.
        assert 'mini-list' not in request('GET', route, cookie=owner)[2].decode()
        assert 'class="list-body' not in request('GET', route, cookie=owner + '; welite-mobile=1; welite-list=nope')[2].decode()

        # WeKan's preferredLanguage: no language chosen, the browser's own
        # list (the welite-languages cookie welite.js keeps), with WeKan's
        # aliases (vep is ve-PP); a chosen one wins, and nothing is saved.
        lang = lambda page: re.search(rb'<html lang="([^"]+)"', page).group(1).decode()
        card_db("UPDATE users SET profile_json=json_remove(profile_json,'$.language') WHERE id=?", users['worker'])
        page = request('GET', route, cookie=worker)[2]
        assert b'data-language-source="browser"' in page
        assert lang(request('GET', route, cookie=worker + '; welite-languages=zz-ZZ%2Cvep')[2]) == 've-PP'
        assert lang(request('GET', route, cookie=worker + '; welite-languages=zz-ZZ%2Cfi-FI')[2]) == 'fi'
        assert lang(request('GET', route, cookie=worker, headers={'Accept-Language': 'vep'})[2]) == 've-PP'
        assert card_db("SELECT json_extract(profile_json,'$.language') FROM users WHERE id=?", users['worker'])[0] is None
        # Negative: nothing it does not have, no path, and a chosen language wins.
        assert lang(request('GET', route, cookie=worker + '; welite-languages=..%2F..%2Fetc%2Cxx')[2]) == 'en'
        assert request('POST', '/_methods/setLanguage', ['de'], cookie=worker, as_json=True)[0] == 200
        page = request('GET', route, cookie=worker + '; welite-languages=fi')[2]
        assert lang(page) == 'de' and b'data-language-source' not in page
        assert request('POST', '/_methods/setLanguage', ['en'], cookie=worker, as_json=True)[0] == 200

        # Member Settings' Change Language (changeLanguagePopup): fetched when
        # opened, every installed language, the one now checked.
        assert b'class="js-change-language" href="/language/popup"' in request('GET', '/', cookie=owner)[2]
        popup = request('GET', '/language/popup', cookie=owner)[2].decode()
        tags = re.findall(r'class="js-set-language" href="#" dir="ltr" data-language="([^"]+)"', popup)
        installed = len([f for f in (ROOT / 'i18n/data').glob('*.jsn') if not f.is_symlink()])
        assert len(tags) > 200 and len(tags) == len(set(tags)) and len(tags) <= installed + 5, (len(tags), installed)
        assert popup.startswith('<template class="js-pop-over-template" data-pop="change-language" data-popup="changeLanguagePopup"')
        assert '<li class="active"><a class="js-set-language" href="#" dir="ltr" data-language="en">' in popup
        assert popup.count('fa-check') == 1 and popup.count('(RTL)') >= 5
        assert '<bdi class="language-name" lang="en" dir="ltr">English</bdi>' in popup and '&nbsp;<bdi>Brazil</bdi>' in popup
        assert request('GET', '/language/popup')[1].get('Location') == '/sign-in', 'signed-in only'

        # Member Settings' Change Password (changePasswordPopup): the password
        # now and the new one twice; then every session is signed out, this
        # one too (passwordChangeRequired.js), and only the new one signs in.
        assert b'class="js-change-password" href="/profile/password"' in request('GET', '/', cookie=stranger)[2]
        page = request('GET', '/profile/password', cookie=stranger)[2]
        assert b'id="at-field-current_password"' in page and b'name="newPassword2"' in page and b'minlength="9"' in page
        assert request('GET', '/profile/password')[1].get('Location') == '/sign-in'
        stranger2 = cookie_of('stranger')
        change = lambda old, new, again=None, who=stranger: request('POST', '/profile/password',
            {'oldPassword': old, 'newPassword': new, 'newPassword2': new if again is None else again}, cookie=who)[:2]
        # Start this scenario with fresh counters in the test database.
        card_db("DELETE FROM _wl_attempt")
        # Negative: the wrong password now, two that differ, one too short.
        for args, key in ((('wrong-password', 'Changed-pass-1'), 'login-refused-bad-password'),
                          (('test-password', 'Changed-pass-1', 'Changed-pass-2'), 'password-mismatch'),
                          (('test-password', 'short1'), 'error-password-policy')):
            status, headers = change(*args)
            assert status == 303 and headers['Location'] == '/profile/password?error=' + key, (status, headers)
        assert b'at least 9 characters' in request('GET', '/profile/password?error=error-password-policy', cookie=stranger)[2]
        assert request('GET', '/', cookie=stranger)[0] == 200 and request('GET', '/', cookie=stranger2)[0] == 200, 'nothing changed'
        # Negative: the form is held to the sign-in limit, five a while.
        api = (ROOT / 'src/wlh5.pas').read_text()
        at = api.index("if Path = '/profile/password' then\n  begin\n    if not (ResolveTenant")
        form = api[at:api.index('ViewSetPassword(', at)]
        assert form.index('ReserveLoginAttempt(') < form.index('AuthenticateAccount('), 'checked within the limit'
        card_db("DELETE FROM _wl_attempt WHERE bucket LIKE 'account:%'")
        for _ in range(5):
            assert change('guess', 'Changed-pass-1')[1]['Location'].endswith('error=login-refused-braked') is False
        assert change('test-password', 'Changed-pass-1')[1]['Location'] == '/profile/password?error=login-refused-braked', \
            'even the right password, once the guesses are spent'
        assert request('GET', '/', cookie=stranger)[0] == 200
        card_db("DELETE FROM _wl_attempt WHERE bucket LIKE 'account:%'")
        status, headers = change('test-password', 'Changed-pass-1')
        assert status == 303 and headers['Location'] == '/sign-in'
        for who in (stranger, stranger2):
            assert request('GET', '/', cookie=who)[1].get('Location') == '/sign-in', 'every session signed out'
        assert 'token' not in json.loads(request('POST', '/users/login', {'username': 'stranger', 'password': 'test-password'})[2])
        card_db("DELETE FROM _wl_attempt WHERE bucket LIKE 'account:%'")
        stranger = 'meteor_login_token=' + json.loads(request('POST', '/users/login',
            {'username': 'stranger', 'password': 'Changed-pass-1'})[2])['token']
        assert request('GET', '/', cookie=stranger)[0] == 200
        # Member Settings / Change Avatar (changeAvatarPopup): an upload of
        # one raster picture of at most 72 KB, by its content, made the
        # profile's avatar; served to a signed-in user, to anybody only while
        # its owner is on a public board; chosen, put back to the initials,
        # deleted. Negative: a page, an SVG, a too-large file, a choice or a
        # delete of somebody else's avatar, an anonymous download.
        def avatar_upload(name, mime, content, cookie, field='avatar'):
            boundary = 'welitetestboundary'
            body = ('--%s\r\nContent-Disposition: form-data; name="%s"; filename="%s"\r\nContent-Type: %s\r\n\r\n'
                    % (boundary, field, name, mime)).encode() + content + ('\r\n--%s--\r\n' % boundary).encode()
            return request('POST', '/profile/avatar', body, cookie=cookie,
                           headers={'Content-Type': 'multipart/form-data; boundary=' + boundary, 'Referer': 'http://localhost/'})
        avatar_url = lambda: card_db("SELECT COALESCE(json_extract(profile_json,'$.avatarUrl'),'') FROM users WHERE id=?",
                                     users['owner'])[0]
        page = request('GET', '/', cookie=owner)[2]
        assert b'js-change-avatar' in page and b'data-popup="changeAvatarPopup"' in page and b'js-avatar-upload-form' in page
        status, headers, _, _ = avatar_upload('me.png', 'image/png', png, owner)
        assert status == 303 and headers['Location'] == '/', headers
        url = avatar_url()
        assert url.startswith('/cdn/storage/avatars/'), url
        avatar_id = url.rsplit('/', 1)[1]
        status, headers, body, _ = request('GET', url, cookie=stranger)
        assert status == 200 and body == png and headers.get('Content-Type') == 'image/png', headers
        assert headers.get('X-Content-Type-Options') == 'nosniff' and 'sandbox' in headers.get('Content-Security-Policy', '')
        assert request('GET', url + '/original/me.png', cookie=stranger)[2] == png
        page = request('GET', '/', cookie=owner)[2]
        assert ('src="%s"' % url).encode() in page and b'avatar-list-item selected' in page
        # Negative: a page or an SVG named a PNG, and a picture too large.
        for name, mime, content in (('page.png', 'image/png', b'<html><script>alert(1)</script></html>'),
                                    ('evil.svg', 'image/svg+xml', evil),
                                    ('big.png', 'image/png', png + b'\0' * 72001),
                                    ('me.png', 'image/png', b'')):
            status, headers, _, _ = avatar_upload(name, mime, content, owner)
            assert status == 303 and 'avatarError=avatar-too-big' in headers['Location'], (name, headers)
            assert avatar_url() == url, 'the avatar stays: ' + name
        status, headers, _, _ = avatar_upload('me.png', 'image/png', png, owner, field='file')
        assert 'avatarError=' in headers['Location'], 'only the avatar field'
        page = request('GET', '/?avatarError=avatar-too-big', cookie=owner)[2]
        assert b'72 KB' in page and b'js-open-pop-on-load" data-pop="change-avatar"' in page
        assert card_db('SELECT COUNT(*) FROM _wl_avatars WHERE userId=?', users['owner'])[0] == 1, 'nothing refused is kept'
        # Anonymous: refused while the owner is on no public board, recorded.
        status, _, body, _ = request('GET', url)
        assert status == 401 and body != png, 'negative: an anonymous download'
        status, _, body, _ = request('GET', '/cdn/storage/avatars/nosuchavatar')
        assert status == 401, 'negative: an anonymous guess'
        assert request('GET', '/cdn/storage/avatars/nosuchavatar', cookie=owner)[0] == 404
        assert request('GET', '/cdn/storage/avatars/..%2f..%2fwekan.db', cookie=owner)[0] == 404
        card_db("UPDATE boards SET permission='public' WHERE id=?", board_id)
        assert request('GET', url)[0] == 401
        status, _, body, _ = request('GET', url+'?boardId='+board_id)
        assert status == 200 and body == png, 'the owner is on the named public board'
        card_db("UPDATE boards SET permission='private' WHERE id=?", board_id)
        assert request('GET', url)[0] == 401
        # Somebody else's avatar is neither chosen nor deleted.
        status, headers, _, _ = request('POST', '/profile/avatar/select', {'avatarId': avatar_id}, cookie=stranger,
                                        headers={'Referer': 'http://localhost/'})
        assert 'avatarError=' in headers['Location']
        assert card_db("SELECT COALESCE(json_extract(profile_json,'$.avatarUrl'),'') FROM users WHERE id=?", users['stranger'])[0] == ''
        status, headers, _, _ = request('POST', '/profile/avatar/delete', {'avatarId': avatar_id}, cookie=stranger,
                                        headers={'Referer': 'http://localhost/'})
        assert 'avatarError=' in headers['Location'] and request('GET', url, cookie=owner)[0] == 200
        assert request('POST', '/profile/avatar/select', {'avatarId': ''})[0] in (302, 303, 401, 404) and avatar_url() == url
        # The initials, the avatar again, and its delete.
        assert request('POST', '/profile/avatar/select', {'avatarId': ''}, cookie=owner)[0] == 303 and avatar_url() == ''
        assert request('POST', '/profile/avatar/select', {'avatarId': avatar_id}, cookie=owner)[0] == 303 and avatar_url() == url
        assert request('POST', '/profile/avatar/delete', {'avatarId': avatar_id}, cookie=owner)[0] == 303
        assert avatar_url() == '' and request('GET', url, cookie=owner)[0] == 404, 'deleted, and the profile back to the initials'
        assert card_db('SELECT COUNT(*) FROM _wl_avatars WHERE userId=?', users['owner'])[0] == 0

        def import_nullboard(collapsed):
            payload = {'format': 20190412, 'title': 'Recovery test',
                       'lists': [{'title': 'List', 'notes': [{'text': 'Note', 'min': collapsed}]}]}
            status, _, body, _ = request('POST', '/_methods/importBoard',
                                         [payload, {}, 'nullboard'], cookie=owner, as_json=True)
            assert status == 200, body
            return json.loads(body)['result']

        def recovery_report(board, cookie):
            status, _, body, _ = request('POST', '/_methods/importReportForBoard',
                                         [board['_id']], cookie=cookie, as_json=True)
            assert status == 200, body
            return json.loads(body)['result']

        incomplete_import = import_nullboard(True)
        complete_import = import_nullboard(False)
        assert [row['detail'] for row in recovery_report(incomplete_import, owner)] == incomplete_import['importLosses']
        assert recovery_report(complete_import, owner) == []
        assert recovery_report(incomplete_import, stranger) == []
        assert b'import-completed-with-warnings' not in request('GET', '/admin/problems/recovery',
                                                                cookie=stranger)[2]
        assert b'import-completed-with-warnings' in request('GET', '/admin/problems/recovery',
                                                            cookie=owner)[2]
        print('PASS: import Recovery is saved and scoped to its importer (%s SQLite)' % backend)



        # WeKan's setPassword: a site admin's, and it signs that user out too.
        status, _, body, _ = request('POST', '/_methods/setPassword', ['Admin-set-pass-1', users['stranger']], cookie=worker, as_json=True)
        assert status == 403, body
        assert request('POST', '/_methods/setPassword', ['Admin-set-pass-1'], cookie=owner, as_json=True)[0] == 400
        assert request('POST', '/_methods/setPassword', ['short', users['stranger']], cookie=owner, as_json=True)[0] == 400
        assert request('GET', '/', cookie=stranger)[0] == 200, 'a refused setPassword signs nobody out'
        assert request('POST', '/_methods/setPassword', ['Admin-set-pass-1', users['stranger']], cookie=owner, as_json=True)[0] == 200
        assert request('GET', '/', cookie=stranger)[1].get('Location') == '/sign-in'
        card_db("DELETE FROM _wl_attempt WHERE bucket LIKE 'account:%'")
        got = request('POST', '/users/login', {'username': 'stranger', 'password': 'Admin-set-pass-1'})
        assert json.loads(got[2]).get('token'), got[:3]

        azure_endpoint = '/api/boards/import?source=azuredevops'
        azure_tree = ('ID,Title 2,Title 1,Board Column,State,Board Lane,Description,'
                      'Acceptance Criteria,Tags,Work Item Type,Completed Work,Story Points,Board Column Done\r\n'
                      '10,,Parent,Doing,New,Expedite,<p>Parent &amp; notes</p>,,roadmap,Epic,0,0,2\r\n'
                      '11,Child,,,Active,Expedite,,<p>Ready</p>,urgent,Task,1.5,3,1\r\n')
        def verify_import_routes():
            import_routes = json.loads((ROOT / 'security/imports.json').read_text())
            for route in import_routes['Html5ExternalImport']['routes']:
                method, path = route.split()
                assert request(method, path)[0] == 401, path
                status, _, page, _ = request(method, path, cookie=owner)
                assert status == 200 and ('data-source="' + path.split('/')[-1] + '"').encode() in page, path
            for route in import_routes['ApiImportBoard']['routes']:
                method, path = route.split()
                assert request(method, path, {}, as_json=True)[0] == 401, path
            print(f'PASS: import forms require a session and anonymous board imports are refused ({backend} SQLite)')
        verify_import_routes()
        status, _, import_page, _ = request('GET', '/import/azuredevops', cookie=owner)
        assert status == 200 and b'data-source="azuredevops"' in import_page and b'accept=".csv,text/csv"' in import_page
        status, _, body, _ = request('POST', '/_methods/importBoard', [azure_tree, {}, 'azuredevops'],
                                     cookie=owner, as_json=True)
        result = json.loads(body)
        assert status == 200, result
        azure_id = result['result']['_id']
        assert 'Board Column Done' in result['result']['importLosses'][0]
        parent = card_db("SELECT id,description,swimlaneId,listId FROM cards WHERE boardId=? AND title='Parent'", azure_id)
        child = card_db("SELECT parentId,description,swimlaneId,listId,spentTime FROM cards WHERE boardId=? AND title='Child'", azure_id)
        assert parent[1] == 'Parent & notes' and child[1] == 'Acceptance Criteria:\nReady'
        assert (child[0], child[2], child[4]) == (parent[0], parent[2], 1.5)
        assert parent[3] != child[3]
        field = card_db("SELECT f.type,v.value FROM custom_fields f JOIN card_custom_field_values v "
                        "ON v.customFieldId=f.id JOIN cards c ON c.id=v.cardId "
                        "WHERE c.boardId=? AND c.title='Parent' AND f.name='Story Points'", azure_id)
        assert field and field[0] == 'number' and float(field[1]) == 0, field
        flat = 'ID,Title,Parent\n1,Flat parent,\n2,Flat child,1\n'
        status, _, body, _ = request('POST', azure_endpoint, flat, headers=auth, as_json=True)
        assert status == 200, body
        flat_id = json.loads(body)['_id']
        parent = card_db("SELECT id FROM cards WHERE boardId=? AND title='Flat parent'", flat_id)
        child = card_db("SELECT parentId FROM cards WHERE boardId=? AND title='Flat child'", flat_id)
        assert parent == child and parent[0]
        assert request('POST', azure_endpoint, 'ID,State\n1,New\n', headers=auth, as_json=True)[0] == 400
        status, _, body, _ = request('POST', '/_methods/importBoard',
                                     ['Title,Retention Label Applied\nRow,Ignored\n', {}, 'mslists'],
                                     cookie=owner, as_json=True)
        result = json.loads(body)
        assert status == 200 and 'retention label applied' in result['result']['importLosses'][0], result
        print('PASS: Azure DevOps flat and tree CSV imports preserve work-item hierarchy (%s SQLite)' % backend)

        # Archive and restore the lane and its live cards in either SQLite backend.
        status, _, body, _ = request('POST', '/_methods/importBoard', [{
            'title': 'Archive transaction test',
            'swimlanes': [{'_id': 'lane', 'title': 'Lane'}],
            'lists': [{'_id': 'list', 'title': 'List'}],
            'cards': [
                {'_id': 'live', 'title': 'Archive with lane', 'listId': 'list', 'swimlaneId': 'lane'},
                {'_id': 'old', 'title': 'Already archived', 'listId': 'list', 'swimlaneId': 'lane', 'archived': True},
            ],
        }, {}, 'wekan'], cookie=owner, as_json=True)
        assert status == 200, body
        archive_board = json.loads(body)['result']
        assert isinstance(archive_board, str) and archive_board, body
        archive_lane = card_db('SELECT id FROM swimlanes WHERE boardId=?', archive_board)[0]
        assert request('POST', '/b/%s/swimlanes/archive' % archive_board,
                       {'lane': archive_lane}, cookie=owner)[0] == 200
        assert card_db('SELECT archived FROM swimlanes WHERE id=?', archive_lane)[0] == 1
        assert card_db("SELECT archived FROM cards WHERE boardId=? AND title='Archive with lane'", archive_board)[0] == 1
        assert request('POST', '/b/%s/archive/restore' % archive_board,
                       {'kind': 'swimlanes', 'id': archive_lane}, cookie=owner)[0] == 200
        assert card_db('SELECT archived FROM swimlanes WHERE id=?', archive_lane)[0] == 0
        assert card_db("SELECT archived FROM cards WHERE boardId=? AND title='Archive with lane'", archive_board)[0] == 0
        assert card_db("SELECT archived FROM cards WHERE boardId=? AND title='Already archived'", archive_board)[0] == 1
        print('PASS: swimlane archive and restore are atomic (%s SQLite)' % backend)

        moved_card, = card_db("SELECT id FROM cards WHERE boardId=? AND title='Archive with lane'", archive_board)
        cross_move = '/b/%s/cards/%s/move-to' % (archive_board, moved_card)
        destination_lane, = card_db('SELECT swimlaneId FROM lists WHERE id=?', list_id)
        if not destination_lane:
            destination_lane, = card_db('SELECT swimlaneId FROM cards WHERE id=?', card_id)
        target = {'boardId': board_id, 'swimlaneId': destination_lane, 'listId': list_id, 'reason': ' Cross-board move '}
        status, headers, _, _ = request('POST', cross_move, target, cookie=owner)
        assert status == 303 and headers['Location'].startswith('/b/%s/' % archive_board)
        assert card_db("SELECT boardId,swimlaneId,listId,json_extract(extra_json,'$.lastMoveReason') FROM cards WHERE id=?",
                       moved_card) == (board_id, destination_lane, list_id, 'Cross-board move')
        print('PASS: card menu move across boards (%s SQLite)' % backend)

        # Board-level creation notifies board watchers on both entry points.
        card_db('INSERT INTO board_members(boardId,userId,isActive) VALUES(?,?,1)', archive_board, users['worker'])
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'watching'}, {'userId': login['id'], 'level': 'watching'}]), archive_board)
        before_worker, before_owner = len(notes(users['worker'])), len(notes(login['id']))
        for base, credentials, expected in [
            ('/b/', {'cookie': owner}, 200),
            ('/api/boards/', {'headers': auth, 'as_json': True}, 200),
        ]:
            for path in ('lists', 'swimlanes'):
                title = 'Notify ' + base + path
                status, _, body, _ = request('POST', base + archive_board + '/' + path, {'title': title}, **credentials)
                assert status == expected, (status, body[-300:])
        activity_ids = [n['activity'] for n in notes(users['worker'])[before_worker:]]
        assert len(activity_ids) == 4 and len(notes(login['id'])) == before_owner
        for i, activity_id in enumerate(activity_ids):
            kind, list_ref, lane_ref = card_db('SELECT activityType,listId,swimlaneId FROM activities WHERE id=? AND boardId=?',
                                               activity_id, archive_board)
            assert kind == ('createList' if i % 2 == 0 else 'createSwimlane')
            assert lane_ref and bool(list_ref) == (i % 2 == 0)
        print('PASS: board watchers notified about list and swimlane creation (%s SQLite)' % backend)

        before_worker = len(notes(users['worker']))
        assert request('POST', '/b/%s/swimlanes/archive' % archive_board,
                       {'lane': archive_lane}, cookie=owner)[0] == 200
        assert request('POST', '/b/%s/archive/restore' % archive_board,
                       {'kind': 'swimlanes', 'id': archive_lane}, cookie=owner)[0] == 200
        activity_ids = [n['activity'] for n in notes(users['worker'])[before_worker:]]
        assert [card_db('SELECT activityType,swimlaneId FROM activities WHERE id=?', aid) for aid in activity_ids] == [
            ('archivedSwimlane', archive_lane), ('restoredSwimlane', archive_lane)]
        assert len(notes(login['id'])) == before_owner
        print('PASS: board watchers notified about swimlane archive and restore (%s SQLite)' % backend)

        # The native store removes the attachment row, so the drawer must use
        # the filename saved in the activity.
        board_db("UPDATE boards SET settings_json=json_set(settings_json,'$.watchers',json(?)) WHERE id=?",
                 json.dumps([{'userId': users['worker'], 'level': 'watching'},
                             {'userId': login['id'], 'level': 'watching'}]), board_id)
        before_worker, before_owner = len(notes(users['worker'])), len(notes(login['id']))
        filename = 'native-watcher-attachment.txt'
        assert upload(filename, 'text/plain', b'attachment', owner)[0] == 200
        attachment_id, = card_db('SELECT id FROM attachments WHERE cardId=? AND name=?', card_id, filename)
        assert request('DELETE', '/api/attachment/delete/' + attachment_id, headers=auth)[0] == 200
        ids = [note['activity'] for note in notes(users['worker'])[before_worker:]]
        assert len(ids) == 2 and len(notes(login['id'])) == before_owner
        assert [card_db("SELECT activityType,json_extract(data_json,'$.attachmentName') FROM activities WHERE id=?", aid)
                for aid in ids] == [('addAttachment', filename), ('deleteAttachment', filename)]
        assert filename.encode() in request('GET', route, cookie=worker)[2]
        print('PASS: card attachment upload and deletion notify watchers (%s SQLite)' % backend)

        # Log Out revokes the cookie's session.
        status, headers, _, cookies = request('POST', '/logout', {}, cookie=owner)
        assert status == 302 and headers['Location'] == '/sign-in'
        assert cookie_value(cookies, 'meteor_login_token') == ''
        status, headers, _, _ = request('GET', '/', cookie=owner)
        assert status == 302 and headers['Location'] == '/sign-in', 'the session is revoked'
        print('PASS: HTML4 and HTML5 views over HTTP (%s SQLite)' % backend)
    finally:
        proc.terminate()
        proc.wait(10)
        log.close()


def recovery_checksum_check(tmp):
    db_path = tmp / 'recovery.db'
    out = tmp / 'recovery-build'
    out.mkdir()
    program = tmp / 'recoverycheck.lpr'
    program.write_text('''
program recoverycheck;
{$mode objfpc}{$H+}
uses fpjson, wldb, wlprob;
var db: TWLDb; args: TJSONObject; answer: string; code: Integer;
begin
  db := WLDbOpen(ParamStr(1));
  args := TJSONObject.Create(['search', 'recovery-plan-checksum', 'page', 1]);
  try
    if (ParamCount=2) and (ParamStr(2)='bulk-denied') then
    begin
      code:=RetryAllActivityRecovery(db,'ordinary-user',answer);
      WriteLn(code,' ',answer);
    end
    else if ParamCount=3 then
    begin
      args.Free;
      args := TJSONObject.Create(['intentId',ParamStr(2)]);
      code:=RetryActivityRecovery(db,ParamStr(3),args,answer);
      WriteLn(code,' ',answer);
    end
    else if ParamCount=2 then
    begin
      args.Free;
      args := TJSONObject.Create(['intentId',ParamStr(2),'expectedRevision',1,
        'paused',True,'requestId','recovery-test-command']);
      code:=ControlActivityRecovery(db,'test-admin',args,False,answer);
      WriteLn(code,' ',answer);
    end
    else WriteLn(ReadNotificationRecoveryRequest(db, False, args));
  finally
    args.Free;
    db.Free;
  end;
end.
''')
    result = subprocess.run([FPC, '-Fu' + str(ROOT / 'src'), '-FU' + str(out), '-FE' + str(out), str(program)],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    assert result.returncode == 0, result.stdout
    def recovery_digest(value):
        canonical = json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(',', ':'))
        return hashlib.sha256(canonical.encode()).hexdigest()

    activity = dict(_id='recovery-plan-checksum', activityType='createCard')
    activity_hash = recovery_digest(activity)
    intent = dict(_id=recovery_digest(['activity-notification-intent', activity['_id']]),
                  version=1, state='pending', activity=activity, activityHash=activity_hash,
                  dispatchUserId=None, writerId='test-writer')
    plan = dict(version=1, activityId=activity['_id'], activityHash=activity_hash,
                dispatchUserId=None, recipients=[])
    plan_id = recovery_digest(['activity-notification-plan', activity['_id']])
    with sqlite3.connect(db_path) as conn:
        conn.execute('CREATE TABLE IF NOT EXISTS _ferretdb_collections('
                     'name TEXT NOT NULL UNIQUE, table_name TEXT NOT NULL UNIQUE, settings TEXT NOT NULL)')
        for collection, document in (
            ('activities', activity),
            ('activityNotificationIntents', intent),
            ('activityNotificationPlans', dict(_id=plan_id, checksum=recovery_digest(plan), plan=plan)),
        ):
            table, = conn.execute('SELECT table_name FROM _ferretdb_collections WHERE name=?', (collection,)).fetchone() or (None,)
            if table is None:
                table = 'test_recovery_' + collection
                conn.execute(f'CREATE TABLE "{table}" (_ferretdb_sjson TEXT NOT NULL)')
                conn.execute('INSERT INTO _ferretdb_collections(name,table_name,settings) VALUES(?,?,?)',
                             (collection, table, '{}'))
            document = dict(document, **{'$s': schema(document)['$s']})
            conn.execute(f'INSERT INTO "{table}" (_ferretdb_sjson) VALUES(?)', (json.dumps(document),))
    def report():
        return subprocess.check_output([str(out / ('recoverycheck.exe' if sys.platform == 'win32' else 'recoverycheck')), str(db_path)], text=True)

    assert json.loads(report())['rows'][0]['status'] == 'pending'
    with sqlite3.connect(db_path) as conn:
        conn.execute('CREATE TABLE test_recovery_controls (_ferretdb_sjson TEXT NOT NULL)')
        conn.execute('INSERT INTO _ferretdb_collections VALUES(?,?,?)',
                     ('activityNotificationControls', 'test_recovery_controls', '{}'))
        conn.execute('CREATE TABLE test_recovery_users (_ferretdb_sjson TEXT NOT NULL)')
        conn.execute('INSERT INTO _ferretdb_collections VALUES(?,?,?)', ('users', 'test_recovery_users', '{}'))
        conn.execute('INSERT INTO test_recovery_users VALUES(?)', (json.dumps(dict(_id='test-admin', isAdmin=True)),))
        for control in (dict(revision='1', paused=False), dict(revision=1, paused='false'),
                        dict(revision=1, paused=False, cancelled=True)):
            control['_id'] = intent['_id']
            conn.execute('DELETE FROM test_recovery_controls')
            conn.execute('INSERT INTO test_recovery_controls VALUES(?)', (json.dumps(control),))
            conn.commit()
            row = json.loads(report())['rows'][0]
            assert row['status'] == 'invalid' and row['canControl'] is False
            exe = out / ('recoverycheck.exe' if sys.platform == 'win32' else 'recoverycheck')
            reply = subprocess.check_output([str(exe), str(db_path), intent['_id']], text=True)
            assert reply.strip() == '409 {"error":"activity-recovery-control-conflict"}', reply
            saved, = conn.execute('SELECT _ferretdb_sjson FROM test_recovery_controls').fetchone()
            assert json.loads(saved) == control

        conn.execute('DELETE FROM test_recovery_controls')
        conn.execute('INSERT INTO test_recovery_controls VALUES(?)',
                     (json.dumps(dict(_id=intent['_id'], revision=1.0, paused=True)),))
        conn.commit()
        row = json.loads(report())['rows'][0]
        assert row['status'] == 'pending' and row['paused'] is True and row['controlRevision'] == 1
        conn.execute('INSERT INTO test_recovery_controls VALUES(?)',
                     (json.dumps(dict(_id=intent['_id'], revision=2, paused=False)),))
        conn.commit()
        duplicate_report = json.loads(report())
        assert duplicate_report['total'] == 1
        assert len(duplicate_report['rows']) == 1
        row = duplicate_report['rows'][0]
        assert row['status'] == 'invalid' and row['canControl'] is False
        assert row['controlRevision'] is None
        conn.execute('DELETE FROM test_recovery_controls')
    print('PASS: Activity Recovery rejects malformed control state')

    with sqlite3.connect(db_path) as conn:
        conn.execute('CREATE TABLE test_recovery_leases (_ferretdb_sjson TEXT NOT NULL)')
        conn.execute('INSERT INTO _ferretdb_collections VALUES(?,?,?)',
                     ('activityNotificationLeases', 'test_recovery_leases', '{}'))
        for expires_at in (0, int((time.time() + 60) * 1000)):
            conn.execute('INSERT INTO test_recovery_leases VALUES(?)',
                         (json.dumps(dict(_id=intent['_id'], expiresAt=expires_at)),))
        conn.commit()
        snapshot = json.loads(report())
        assert snapshot['total'] == len(snapshot['rows']) == 1
        assert snapshot['rows'][0]['status'] == 'processing'
        assert snapshot['rows'][0]['canControl'] is False
        conn.execute("DELETE FROM test_recovery_leases WHERE json_extract(_ferretdb_sjson,'$.expiresAt')>0")
        conn.commit()
        row = json.loads(report())['rows'][0]
        assert row['status'] == 'pending' and row['canControl'] is True
    print('PASS: Activity Recovery counts an intent once with overlapping leases')

    with sqlite3.connect(db_path) as conn:
        conn.execute(f"""UPDATE "{table}" SET _ferretdb_sjson=json_set(_ferretdb_sjson,'$.checksum',?)
                         WHERE json_extract(_ferretdb_sjson,'$._id')=?""", ('0' * 64, plan_id))
    assert json.loads(report())['rows'][0]['status'] == 'inconsistent'
    print('PASS: Activity Recovery detects a changed plan checksum')
    for field, value in (('version', '1'), ('dispatchUserId', '')):
        invalid_plan = dict(plan, **{field: value})
        document = dict(_id=plan_id, checksum=recovery_digest(invalid_plan), plan=invalid_plan)
        document['$s'] = schema(document)['$s']
        with sqlite3.connect(db_path) as conn:
            conn.execute(f'UPDATE "{table}" SET _ferretdb_sjson=?', (json.dumps(document),))
        assert json.loads(report())['rows'][0]['status'] == 'inconsistent', field
    print('PASS: Activity Recovery rejects incorrectly typed plan metadata')
    del plan['recipients']
    malformed = dict(_id=plan_id, checksum=recovery_digest(plan), plan=plan)
    malformed['$s'] = schema(malformed)['$s']
    with sqlite3.connect(db_path) as conn:
        conn.execute(f'UPDATE "{table}" SET _ferretdb_sjson=?', (json.dumps(malformed),))
    assert json.loads(report())['rows'][0]['status'] == 'inconsistent'
    print('PASS: Activity Recovery detects a missing recipient list')

    with sqlite3.connect(db_path) as conn:
        conn.execute("""UPDATE test_recovery_activityNotificationIntents
                        SET _ferretdb_sjson=json_set(_ferretdb_sjson,'$.activity.activityType','moveCard')""")
    row = json.loads(report())['rows'][0]
    assert row['status'] == 'invalid' and row['canControl'] is False
    print('PASS: Activity Recovery detects a changed activity snapshot')

    def retry(actor='test-admin'):
        exe = out / ('recoverycheck.exe' if sys.platform == 'win32' else 'recoverycheck')
        return subprocess.check_output([str(exe), str(db_path), intent['_id'], actor], text=True).strip()

    plan['recipients'] = []
    saved_plan = dict(_id=plan_id, checksum=recovery_digest(plan), plan=plan)
    saved_plan['$s'] = schema(saved_plan)['$s']
    saved_intent = dict(intent, **{'$s': schema(intent)['$s']})
    with sqlite3.connect(db_path) as conn:
        conn.execute(f'UPDATE "{table}" SET _ferretdb_sjson=?', (json.dumps(saved_plan),))
        conn.execute('UPDATE test_recovery_activityNotificationIntents SET _ferretdb_sjson=?',
                     (json.dumps(saved_intent),))
    assert retry('ordinary-user').startswith('403 ')
    with sqlite3.connect(db_path) as conn:
        conn.execute('INSERT INTO test_recovery_controls VALUES(?)',
                     (json.dumps(dict(_id=intent['_id'], revision=1, paused=True)),))
        conn.commit()
        assert retry() == '409 {"error":"activity-recovery-paused"}'
        conn.execute('DELETE FROM test_recovery_controls')
        conn.execute('INSERT INTO test_recovery_leases VALUES(?)',
                     (json.dumps(dict(_id=intent['_id'], expiresAt=int((time.time() + 60) * 1000))),))
        conn.commit()
        assert retry() == '409 {"error":"activity-recovery-busy"}'
        conn.execute('DELETE FROM test_recovery_leases')
    assert retry() == '200 {"result":{"status":"completed"}}'
    assert retry() == '200 {"result":{"status":"skipped"}}'
    with sqlite3.connect(db_path) as conn:
        receipt = json.loads(conn.execute('SELECT _ferretdb_sjson FROM test_recovery_activityNotificationIntents').fetchone()[0])
        assert receipt['state'] == 'completed' and 'activity' not in receipt
        receipt = json.loads(conn.execute(f'SELECT _ferretdb_sjson FROM "{table}"').fetchone()[0])
        assert receipt['compactReceiptVersion'] == 1 and 'plan' not in receipt
    print('PASS: Activity Recovery completes an empty plan exactly once')
    exe = out / ('recoverycheck.exe' if sys.platform == 'win32' else 'recoverycheck')
    reply = subprocess.check_output([str(exe), str(db_path), 'bulk-denied'], text=True).strip()
    assert reply == '403 {"error":"not-authorized"}'
    print('PASS: Activity Recovery requires administrator access even with an empty queue')





def main(suite=None):
    backends = {'linked': [], 'cli': ['-dWLDB_CLI']}
    selected = os.environ.get('WELITE_VIEW_BACKEND')
    if selected is not None:
        if selected not in backends:
            raise SystemExit('WELITE_VIEW_BACKEND must be linked or cli')
        backends = {selected: backends[selected]}
    base = Path(os.environ.get('TMPDIR') or tempfile.gettempdir())
    with tempfile.TemporaryDirectory(prefix='view.', dir=base) as name:
        tmp = Path(name)
        if suite is None:
            pure_checks(tmp)
            recovery_checksum_check(tmp)
        for backend, flags in backends.items():
            out = tmp / ('build-' + backend)
            out.mkdir(parents=True, exist_ok=True)
            result = subprocess.run([FPC, *flags, '-B', '-FU' + str(out), '-FE' + str(out), str(ROOT / 'src/wlhttp.lpr')],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            assert result.returncode == 0, result.stdout
            server = out / ('wlhttp.exe' if sys.platform == 'win32' else 'wlhttp')
            if sys.platform == 'win32' and os.environ.get('WELITE_TEST_WEBP_DLL'):
                shutil.copyfile(os.environ['WELITE_TEST_WEBP_DLL'], server.with_name('libwebp.dll'))
            http_checks(server, tmp, backend, suite)


if __name__ == '__main__':
    sys.exit(main())
