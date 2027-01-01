"""Run after ./build.sh current. Exercise the HTML4 calendar without JavaScript."""
import http.client
import os
from pathlib import Path
import socket
import sqlite3
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(dir=os.environ['TMPDIR']) as tmp:
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    env = dict(os.environ, WELITE_PORT=str(port), WELITE_SHARED='0',
               WELITE_DATA=tmp+'/data', WELITE_I18N=str(root/'i18n'),
               WELITE_SCHEMA=str(root/'src/schema.sql'), WELITE_DESIGNER=str(root/'src/designer.sql'))
    server = subprocess.Popen([root/'build/bin/wcurrent.exe'], cwd=tmp, env=env)
    def get(query, status=200):
        con = http.client.HTTPConnection('127.0.0.1', port, timeout=5)
        con.request('GET', '/board/calendar?'+query, headers={'Host':'localhost'})
        response = con.getresponse()
        text = response.read().decode()
        con.close()
        assert response.status == status, (response.status, text[:300])
        return text
    try:
        for i in range(100):
            try:
                get('id=absent&range=year', 404)
                break
            except OSError:
                time.sleep(.05)
        with sqlite3.connect(tmp+'/data/local/files/db/wekan.db') as db:
            db.execute("INSERT INTO boards(id,title,slug,permission,createdAt) VALUES('cal','Calendar','cal','public','now')")
            db.execute("INSERT INTO swimlanes(id,boardId,title,createdAt) VALUES('s','cal','Lane','now')")
            db.execute("INSERT INTO lists(id,boardId,swimlaneId,title,createdAt) VALUES('l','cal','s','List','now')")
            db.execute("""INSERT INTO cards(id,boardId,listId,swimlaneId,title,userId,dueAt,createdAt,modifiedAt,dateLastActivity)
                       VALUES('c','cal','l','s','Leap card','u','2028-02-29T12:00:00Z','now','now','now')""")
        year = get('id=cal&month=2028-02&range=year')
        assert 'value="Year"' in year and 'value="Month"' in year
        assert year.count('scope="row"') == 12 and '<caption>2028</caption>' in year
        assert '<br><b>1</b>' in year and '2029-01' in year
        assert '<br><b>' not in get('id=cal&month=2029-02&range=year')
        assert 'Leap card' in get('id=cal&month=2028-02')
        print('HTML4 calendar navigation and due cards passed')
    finally:
        server.terminate()
        server.wait(timeout=10)
