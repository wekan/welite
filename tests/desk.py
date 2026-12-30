"""Check the staged Desktop bundle without reading data or assets from the checkout."""
import argparse
import json
from urllib.parse import urlencode
from http.client import HTTPConnection
from http.server import BaseHTTPRequestHandler, HTTPServer
import os
from pathlib import Path
import socket
import sqlite3
import subprocess
import tempfile
import threading
import time
import uuid


class OtherServer(BaseHTTPRequestHandler):
    def do_HEAD(self):
        self.send_response(200)
        self.send_header('X-WeLite-Instance', '{'+str(uuid.uuid4())+'}')
        self.end_headers()

    def log_message(self, *args):
        pass


def test(args, work):
    bundle = args.bundle.resolve()
    if (bundle / 'WeLite.app').is_dir():
        bundle /= 'WeLite.app/Contents/MacOS'
    data = work / 'SQLite data'
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    env = {k: v for k, v in os.environ.items() if not k.startswith('WELITE_')}
    env.update(WELITE_DATA=str(data), WELITE_PORT=str(port), WELITE_SHARED='0')
    controller = bundle / 'deskctrl.exe'
    with HTTPServer(('127.0.0.1', 0), OtherServer) as other:
        thread = threading.Thread(target=other.serve_forever)
        thread.start()
        try:
            subprocess.run([controller, '--occupied'], timeout=15, cwd=work, check=True,
                           env=dict(env, WELITE_PORT=str(other.server_port)))
        finally:
            other.shutdown()
            thread.join()

    def run(command):
        result = subprocess.run(command, cwd=work, timeout=40, env=env, check=True,
                                stdout=subprocess.PIPE, text=True)
        if os.name != 'nt' or command[0] == controller:
            assert result.stdout.count('WeKan-Lite stopped') == 2, result.stdout

    run([controller])
    path = data / 'local/files/db/wekan.db'
    assert path.is_file()
    with sqlite3.connect(path) as db:
        db.execute('CREATE TABLE desktop_test (value INTEGER)')
        db.execute('INSERT INTO desktop_test VALUES (42)')
    db.close()
    instance = '{'+str(uuid.uuid4()).upper()+'}'
    child = subprocess.Popen([bundle / 'wcurrent.exe', '--desktop-child'], cwd=work,
                             stdin=subprocess.PIPE, env=dict(env, WELITE_DESKTOP_ID=instance))
    try:
        for attempt in range(100):
            try:
                con = HTTPConnection('127.0.0.1', port, timeout=3)
                con.request('GET', '/healthz')
                reply = con.getresponse()
                assert reply.status == 200 and reply.getheader('X-WeLite-Instance') == instance
                con.close()
                break
            except ConnectionRefusedError:
                time.sleep(.05)
        else:
            raise AssertionError('No health response')
        for url in ['/achr192.png', '/i18n/data/fi.jsn', '/sign-in']:
            con = HTTPConnection('127.0.0.1', port, timeout=5)
            con.request('GET', url)
            reply = con.getresponse()
            assert reply.status == 200 and reply.read(), url
            con.close()
        if args.ui:
            def post(url, values, token=None):
                con = HTTPConnection('127.0.0.1', port, timeout=8)
                headers = {'User-Agent':'Welite-test'}
                if token:
                    headers.update({'Content-Type':'application/json','Authorization':'Bearer '+token})
                    content = json.dumps(values)
                else:
                    headers['Content-Type'] = 'application/x-www-form-urlencoded'
                    content = urlencode(values)
                con.request('POST', url, content, headers)
                reply = con.getresponse()
                body = reply.read()
                con.close()
                assert reply.status == 200, (url, reply.status, body[:100])
                if url != '/sign-up':
                    return json.loads(body)
            account = dict(username='viewer', password='desktop-test')
            post('/sign-up', dict(account, confirm=account['password']))
            login = post('/users/login', account)
            board = post('/api/boards',dict(title='Test board',owner=login['id']),login['token'])
            lists = '/api/boards/'+board['_id']+'/lists'
            todo = post(lists,dict(title='Test list'),login['token'])
            post(lists+'/'+todo['_id']+'/cards',dict(title='Test card',swimlaneId=board['defaultSwimlaneId'],
                authorId=login['id']),login['token'])
            env['WELITE_SMOKE_BOARD']='1'
    finally:
        child.stdin.close()
        try:
            assert child.wait(10) == 0
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()
            raise
    if args.ui:
        with socket.socket() as sock:
            sock.bind(('127.0.0.1', 0))
            env['WELITE_SMOKE_PORT'] = str(sock.getsockname()[1])
        run([bundle / 'wdesk.exe', '--smoke-stack'])
    with sqlite3.connect(path) as db:
        assert db.execute('SELECT value FROM desktop_test').fetchall() == [(42,)]
        assert db.execute('PRAGMA integrity_check').fetchone() == ('ok',)
    db.close()
    print('Desktop OK', 'with tray and UI' if args.ui else 'without UI')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path)
    parser.add_argument('--ui', action='store_true')
    with tempfile.TemporaryDirectory(dir=os.environ['TMPDIR']) as work:
        test(parser.parse_args(), Path(work))
