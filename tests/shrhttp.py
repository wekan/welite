"""Opt-in HTTP on the same canonical live FerretDB file, no filename aliases."""
import base64
import datetime
import hashlib
import http.client
import io
import zipfile
import json
import os
import re
from pathlib import Path
import socket
import shutil
import sqlite3
import subprocess
import tempfile
import time
from urllib.parse import urlencode,urlsplit,parse_qs
from wire import Client,DateMs,Long,Regex,encode
from layout import Forms
from signin import signed_in
from hofgroup import SHARED_CASES
from custapi import run_shared as check_custom_api, shared_card_request
from chkshare import run as check_shared_checklists
from listsoft import run as check_list_soft_delete
from cfexpt import run_shared as check_export_policy
from cfclon import run_shared as check_clone_policy
from selrels import run_shared as check_relation_scope
from graphsnp import configure as snapshot_proxy,run_shared as check_graph_snapshot
root=Path(__file__).resolve().parents[1]
ferret=Path(os.environ['FERRETDB'])
backends = {'linked': [], 'cli': ['-dWLDB_CLI']}
upstream = os.environ.get('WELITE_WEKAN_PLAYWRIGHT')
upstream_specs = os.environ.get('WELITE_WEKAN_API_SPECS','17-rest-api.e2e.js 23-rest-api-more.e2e.js').split()
if upstream:
    upstream = Path(upstream).resolve()
    playwright = upstream / 'node_modules/playwright/cli.js'
    if not playwright.is_file():
        raise SystemExit('WELITE_WEKAN_PLAYWRIGHT must point to WeKan tests/playwright with dependencies installed')
    if upstream_specs == ['all']:
        upstream_specs = [
            '17-rest-api.e2e.js', '23-rest-api-more.e2e.js', '28-dependencies-rest.e2e.js',
            *sorted(spec.name for spec in (upstream / 'specs').glob('rest-*.e2e.js')),
        ]
    if not upstream_specs or any(
        Path(name).name != name or name.startswith('-') or not name.endswith('.e2e.js')
        or not (upstream / 'specs' / name).is_file() for name in upstream_specs
    ):
        raise SystemExit('WELITE_WEKAN_API_SPECS must be all or name existing spec files in WeKan tests/playwright/specs')
upstream_filter = os.environ.get('WELITE_WEKAN_API_GREP')
selected_backend = os.environ.get('WELITE_SHARED_BACKEND')
if selected_backend is not None:
    if selected_backend not in backends:
        raise SystemExit('WELITE_SHARED_BACKEND must be linked or cli')
    backends = {selected_backend: backends[selected_backend]}
if 'cli' in backends:
    sqlite_cli = shutil.which('sqlite3')
    if sqlite_cli is None:
        raise SystemExit('The shared CLI suite requires sqlite3 on PATH')
    check = subprocess.run(
        [sqlite_cli, '-batch', '-noheader', ':memory:',
         "SELECT sqlite_compileoption_used('OMIT_LOAD_EXTENSION');"],
        capture_output=True, text=True, check=True)
    if check.stdout.strip() == '1':
        raise SystemExit(f'{sqlite_cli} omits SQLite extension loading. '
                         'Put a sqlite3 with extension support on PATH.')
strict_shared = os.environ.get('WELITE_SHARED_SHORT_TEST') == '1'
# Run null clearing and definition deletion on either or both SQLite backends.
custom_field_lifecycle = os.environ.get('WELITE_SHARED_CUSTOM_FIELD_LIFECYCLE') == '1'
graph_snapshot_only = os.environ.get('WELITE_SHARED_GRAPH_SNAPSHOT') == '1'
relation_scope_only = os.environ.get('WELITE_SHARED_RELATION_SCOPE') == '1'
definition_roundtrip = os.environ.get('WELITE_SHARED_DEFINITION_ROUNDTRIP') == '1'
dropdown_editor_only = os.environ.get('WELITE_SHARED_DROPDOWN_EDITOR') == '1'
field_policy_only = os.environ.get('WELITE_SHARED_FIELD_POLICY') == '1'
group_grants_only = os.environ.get('WELITE_SHARED_GROUP_GRANTS') == '1'
templates_only = os.environ.get('WELITE_SHARED_TEMPLATES') == '1'
security_cases = [name for name, enabled in [
    ('GroupGrantBleed', group_grants_only), ('TemplatePointerBleed', templates_only),
    ('PositionHistoryBleed', os.environ.get('WELITE_SHARED_POSITION_HISTORY') == '1'),
    ('RuleBleed', os.environ.get('WELITE_SHARED_RULE_DESTINATIONS') == '1'),
    ('RuleButtonBleed', os.environ.get('WELITE_SHARED_RULE_BUTTONS') == '1'),
    ('RuleLinkBleed', os.environ.get('WELITE_SHARED_RULE_LINKS') == '1'),
    ('ListLockBleed', os.environ.get('WELITE_SHARED_LIST_LOCKS') == '1')] if enabled]
if security_cases and (len(security_cases) > 1 or upstream or strict_shared or custom_field_lifecycle or graph_snapshot_only or
                          relation_scope_only or definition_roundtrip or dropdown_editor_only or field_policy_only):
    raise SystemExit('Run each shared security fixture on its own')
if field_policy_only and (upstream or strict_shared or custom_field_lifecycle or graph_snapshot_only or relation_scope_only or definition_roundtrip or dropdown_editor_only):
    raise SystemExit('Run the field policy fixture on its own')
if dropdown_editor_only and (upstream or strict_shared or custom_field_lifecycle or graph_snapshot_only or relation_scope_only or definition_roundtrip):
    raise SystemExit('Run the dropdown editor fixture on its own')
if definition_roundtrip and (upstream or strict_shared or custom_field_lifecycle or graph_snapshot_only or relation_scope_only):
    raise SystemExit('Run the definition round-trip fixture on its own')
if relation_scope_only and (upstream or strict_shared or custom_field_lifecycle or graph_snapshot_only):
    raise SystemExit('Run the embedded selection relation fixture on its own')
if graph_snapshot_only and (selected_backend != 'cli' or upstream or strict_shared or custom_field_lifecycle):
    raise SystemExit('Run the graph snapshot fixture with WELITE_SHARED_BACKEND=cli on its own')
if custom_field_lifecycle and (upstream or strict_shared):
    raise SystemExit('Run the custom-field lifecycle fixture separately from upstream or short-name tests')
if strict_shared and upstream:
    raise SystemExit('Run upstream API tests separately from WELITE_SHARED_SHORT_TEST')
with sqlite3.connect(':memory:') as con:
    compiled_short = bool(con.execute("SELECT sqlite_compileoption_used('ENABLE_8_3_NAMES=2')").fetchone()[0])
    assert compiled_short == strict_shared, 'Python SQLite must use the selected sidecar mode'
def check_dropdown_editor(request, client, database, token):
    options = [
        dict(_id='z', name='Mapped', openProjectHref='/api/v3/users/9', extra=Long(9007199254740993)),
        dict(_id='a', name='Second'),
    ]
    doc = dict(_id='ordered-options', name='Ordered', type='dropdown', boardIds=['b'],
               settings=dict(dropdownItems=options, future=dict(value=Long(9007199254740993))))
    assert client.command({'insert': 'customFields', 'documents': [doc]})['n'] == 1
    card = dict(_id='ordered-card', boardId='b', listId='l', title='Ordered card',
                customFields=[dict(_id=doc['_id'], value='z')])
    assert client.command({'insert': 'cards', 'documents': [card]})['n'] == 1
    old = [dict(id=item['_id'], name=item['name']) for item in options]
    def edit(previous, items, field_id=doc['_id']):
        return request('POST', '/_methods//customFields/update',
                       json.dumps([{'_id': field_id}, {'$set': {'settings.dropdownItems':
                                   dict(previous=previous, items=items)}}]).encode(),
                       cookie='meteor_login_token='+token)
    status, _, body = edit(old, old[::-1])
    assert status == 200, (status, body)
    saved = client.find('customFields', doc['_id'])[0]['settings']['dropdownItems']
    assert [encode(item) for item in saved] == [encode(item) for item in options[::-1]], saved
    assert edit(old, old)[0] == 400
    status, _, body = edit(old[::-1], [dict(id='', name='New'), dict(id='z', name='Renamed')])
    assert status == 200, (status, body)
    saved = client.find('customFields', doc['_id'])[0]['settings']['dropdownItems']
    assert len(saved) == 2 and saved[0]['name'] == 'New', saved
    assert saved[0]['_id'] not in {item['_id'] for item in options}, saved
    assert encode(saved[1]) == encode(dict(options[0], name='Renamed')), saved
    status, _, body = request('GET', '/api/boards/b/export?attachments=false', token=token)
    assert status == 200, (status, body)
    exported_board = json.loads(body)
    exported = next(field for field in exported_board['customFields'] if field['_id'] == doc['_id'])
    assert exported['settings']['dropdownItems'] == saved, exported
    # Board JSON carries the OpenProject metadata; arbitrary BSON types
    # are verified separately against the original shared definition.
    imported_options = [{key: value for key, value in item.items() if key != 'extra'}
                        for item in exported['settings']['dropdownItems']]
    transfer = dict(exported, settings=dict(dropdownItems=imported_options))
    exported_card = next(item for item in exported_board['cards'] if item['_id'] == card['_id'])
    assert exported_card['customFields'] == card['customFields'], exported_card
    board_transfer = dict(title='Edited dropdown round trip', customFields=[transfer],
                          cards=[exported_card], lists=exported_board['lists'],
                          swimlanes=exported_board['swimlanes'])
    status, _, body = request('POST', '/api/boards/import', {'board': board_transfer}, token=token)
    assert status == 200, (status, body)
    imported_board = json.loads(body)['_id']
    imported, = client.command({'find': 'customFields', 'filter': {'boardIds': imported_board}})['cursor']['firstBatch']
    assert imported['_id'] != doc['_id'] and imported['settings']['dropdownItems'] == imported_options, imported
    imported_card, = client.command({'find': 'cards', 'filter': {'boardId': imported_board}})['cursor']['firstBatch']
    assert imported_card['_id'] != card['_id'], imported_card
    assert imported_card['customFields'] == [dict(_id=imported['_id'], value='z')], imported_card
    print('PASS: shared board export and reimport preserve the edited dropdown order and OpenProject metadata')
    current = [dict(id=item['_id'], name=item['name']) for item in saved]
    with sqlite3.connect(database) as con:
        physical = con.execute("SELECT table_name FROM _ferretdb_collections WHERE name='customFields'").fetchone()[0]
        table = '"' + physical.replace('"', '""') + '"'
        con.execute(f'''CREATE TRIGGER test_dropdown_reorder BEFORE UPDATE ON {table}
            WHEN json_extract(NEW._ferretdb_sjson,'$._id')='ordered-options'
             AND json_extract(NEW._ferretdb_sjson,'$.settings.dropdownItems[0]._id')='z'
            BEGIN SELECT RAISE(FAIL,'test reorder write failure'); END''')
    try:
        assert edit(current, [dict(current[1], name='Rollback rename'), current[0]])[0] == 500
        unchanged = client.find('customFields', doc['_id'])[0]['settings']['dropdownItems']
        assert [encode(item) for item in unchanged] == [encode(item) for item in saved], unchanged
    finally:
        with sqlite3.connect(database) as con:
            con.execute('DROP TRIGGER test_dropdown_reorder')
    status, _, body = edit(current, [])
    assert status == 200, (status, body)
    cleared = client.find('customFields', doc['_id'])[0]
    assert encode(cleared['settings']) == encode(dict(dropdownItems=[], future=doc['settings']['future'])), cleared
    assert edit([], [dict(id='', name='After clear')])[0] == 200
    rebuilt = client.find('customFields', doc['_id'])[0]['settings']
    assert [item['name'] for item in rebuilt['dropdownItems']] == ['After clear'], rebuilt
    assert encode(rebuilt['future']) == encode(doc['settings']['future'])
    print('PASS: shared card dropdown clear retains explicit emptiness and typed sibling settings')
    legacy = dict(_id='legacy-options', name='Legacy', type='dropdown', boardIds=['b'],
                  extra=Long(9007199254740993))
    assert client.command({'insert': 'customFields', 'documents': [legacy]})['n'] == 1
    status, _, body = edit([], [dict(id='', name='First')], legacy['_id'])
    assert status == 200, (status, body)
    initialized = client.find('customFields', legacy['_id'])[0]
    first, = initialized['settings']['dropdownItems']
    assert first['name'] == 'First' and first['_id']
    assert encode(dict(extra=initialized['extra'])) == encode(dict(extra=legacy['extra']))
    print('PASS: shared card dropdown editor initializes legacy fields with absent settings')
    print('PASS: shared card dropdown reorder and mixed edit preserve BSON, reject stale order and roll back')

def port():
    with socket.socket() as sock:sock.bind(('127.0.0.1',0));return sock.getsockname()[1]
with tempfile.TemporaryDirectory(prefix='wshared-',dir=os.environ['TMPDIR']) as directory:
    tmp=Path(os.path.abspath(directory))
    def build(source,dest,flags=(),name=None):
        dest.mkdir(parents=True,exist_ok=True)
        result=subprocess.run([os.environ.get('FPC','fpc'),'-B',*flags,'-Fu'+str(root/'src'),'-FU'+str(dest),'-FE'+str(dest),*(['-o'+str(dest/name)] if name else []),str(source)],capture_output=True,text=True)
        assert result.returncode==0,result.stdout+result.stderr
    build(root/'tests/dbfile.lpr',tmp/'select')
    def selected(path,shared=False,extra=None,fresh=False):
        return subprocess.check_output([str(tmp/'select/dbfile'),str(path),'fresh-shared' if fresh else 'shared' if shared else 'native'],env=dict(os.environ,WELITE_SHARED='0',**(extra or {})),text=True).strip()
    cases=tmp/'paths';cases.mkdir()
    assert selected(cases)==str(cases/'wekan.db') and selected(cases,True)=='refused'
    assert selected(cases,fresh=True)==str(cases/'wekan.sqlite')
    assert selected(cases,extra={'WELITE_SHORT_NAMES':'1'},fresh=True)==str(cases/'wekan.db')
    strict_auto=subprocess.check_output([str(tmp/'select/dbfile'),str(cases),'auto-fresh'],
        env=dict(os.environ,WELITE_SHARED='',WELITE_SHORT_NAMES='1'),text=True).strip()
    assert strict_auto==str(cases/'wekan.db')
    assert list(cases.iterdir())==[]
    for orphan in ['wekan.sqlite-wal','wekan.db-shm','wekan.wal','other.sqlite']:
        (cases/orphan).touch()
        assert selected(cases)=='refused' and selected(cases,fresh=True)=='refused'
        (cases/orphan).unlink()
    (cases/'wekan.sqlite').touch()
    assert selected(cases)=='refused' and selected(cases,True)==str(cases/'wekan.sqlite')
    assert selected(cases,True,dict(WELITE_SHORT_NAMES='1'))=='refused'
    (cases/'wekan.db').touch();assert selected(cases,True)=='refused' and selected(cases)=='refused'
    (cases/'wekan.sqlite').unlink()
    for sidecar in ('wekan.wal','wekan.shm','wekan.nal','wekan.db-wal','wekan.db-shm','wekan.db-journal'):
        (cases/sidecar).touch()
        settings={'WELITE_SHORT_NAMES':'1'} if sidecar.startswith('wekan.db-') else {}
        assert selected(cases,True,settings)=='refused'
        (cases/sidecar).unlink()
    for backend,flags in backends.items():
        print(f'RUN: shared HTTP with {backend} SQLite', flush=True)
        out=tmp/backend;out.mkdir();build(root/'src/wlhttp.lpr',out/'build',flags)
        env=dict(os.environ,WELITE_DATA=str(out/'data'),WELITE_SCHEMA=str(root/'src/schema.sql'),WELITE_DESIGNER=str(root/'src/designer.sql'),WELITE_PUBLIC=str(root/'public'),WELITE_I18N=str(root/'i18n'),WELITE_SHARED='1')
        # REST-only fixture groups can take longer than the default browser idle timeout on CLI SQLite.
        # tests/session.py exercises expiration with a short timeout.
        env['WELITE_SESSION_IDLE']='14400'
        for key in ['WELITE_SHORT_NAMES','WELITE_SQLITE_EXT','WELITE_ENTROPY_FILE','WELITE_ARGON_SECRET_FILE','REQUIRE_2FA','LDAP_ENABLE','LDAP_LOGIN_FALLBACK','LDAP_MIGRATION_ALLOW_PASSWORD_LOGIN','PASSWORD_LOGIN_ENABLED','ACCOUNTS_COMMON_LOGIN_EXPIRATION_IN_DAYS']:env.pop(key,None)
        if backend=='cli':
            build(root/'src/wlfunc.lpr',out/'ext',['-Cg','-dWLSQLEXT'],'wlfunc.so');env['WELITE_SQLITE_EXT']=str(out/'ext/wlfunc.so')
        snapshot_control=snapshot_proxy(env,out) if backend=='cli' and not (upstream or custom_field_lifecycle or field_policy_only) else None
        data=out/'data/local/files/db';data.mkdir(parents=True);state=out/'state';state.mkdir()
        mongo_port=port();http_port=port();env['WELITE_PORT']=str(http_port)
        database=data/'wekan.sqlite';shadow=data/'wekan.db';app=None
        with (out/'ferret.log').open('w+') as mongo_log,(out/'http.log').open('w+') as app_log:
            mongo_command=[str(ferret),'--handler=sqlite','--sqlite-url='+data.as_uri()+'/','--state-dir='+str(state),'--listen-addr=127.0.0.1:'+str(mongo_port),'--debug-addr=127.0.0.1:'+str(port()),'--log-level=ERROR','--telemetry=disable']
            client=Client(mongo_port)
            server=subprocess.Popen(mongo_command,env=env,stdout=mongo_log,stderr=mongo_log)
            def wait_for_ferret():
                for _ in range(100):
                    try:
                        client.command({'ping':1})
                        return
                    except OSError:
                        if server.poll() is not None:
                            mongo_log.seek(0)
                            raise AssertionError(f'FerretDB exited with status {server.returncode}:\n{mongo_log.read()}')
                        time.sleep(.05)
                mongo_log.seek(0)
                raise AssertionError(f'FerretDB startup timed out:\n{mongo_log.read()}')
            # CLI queries start a SQLite process for each call.
            request_timeout = 60 if backend == 'cli' else 10
            def request(method,path,body=None,token=None,timeout=request_timeout,content_type=None,cookie=None,revision=None):
                con=http.client.HTTPConnection('127.0.0.1',http_port,timeout=timeout)
                headers={'Host':'localhost','User-Agent':'shared-http-test'}
                if token:headers['Authorization']='Bearer '+token
                if cookie:headers['Cookie']=cookie
                if revision:headers['If-Match']=revision
                if body is not None:headers['Content-Type']='application/json' if isinstance(body,(dict,bytes)) else 'application/x-www-form-urlencoded'
                if content_type:headers['Content-Type']=content_type
                con.request(method,path,json.dumps(body) if isinstance(body,dict) else body,headers)
                response=con.getresponse();result=response.status,dict(response.getheaders()),response.read();con.close();return result
            def update_resource(path, fields, token):
                status, headers, body = request('GET', path, token=token)
                assert status == 200 and 'ETag' in headers, (backend, status, body)
                return request('PUT', path, fields, token, revision=headers['ETag'])
            def stop():
                if app is not None and app.poll() is None:app.terminate();app.wait(timeout=10)
            def start(mode,store=None,**settings):
                proc=subprocess.Popen([str(out/'build/wlhttp')],env={**env,'WELITE_SHARED':mode,'WELITE_DATA':str(store or out/'data'),**settings},cwd=out,stdout=app_log,stderr=app_log)
                for _ in range(100):
                    try:
                        request('GET','/sign-in');return proc
                    except OSError:
                        if proc.poll() is not None:
                            app_log.seek(0)
                            raise AssertionError(f'WeLite exited with status {proc.returncode}:\n{app_log.read()}')
                        time.sleep(.05)
                proc.kill()
                proc.wait()
                app_log.seek(0)
                raise AssertionError(f'WeLite HTTP startup timed out:\n{app_log.read()}')
            try:
                wait_for_ferret()
                if not strict_shared:
                    for collection in ['boards','swimlanes','lists','cards','card_comments','checklists','checklistItems','customFields','users','activities','attachments']:
                        client.command({'create':collection})
                if security_cases:
                    name, = security_cases
                    checks = SHARED_CASES[name]
                    if not isinstance(checks, dict):
                        checks = {'': checks}
                    for suffix, check in checks.items():
                        check(client, database, start, request)
                        print('PASS:', name + ('.'+suffix if suffix else ''), backend)
                    continue
                if graph_snapshot_only or relation_scope_only:
                    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
                    client.command({'insert': 'users', 'documents': [
                        dict(_id='u', username='user', services=dict(password=password))]})
                    app=start('1')
                    try:
                        if relation_scope_only:
                            check_relation_scope(request, client, database)
                        else:
                            check_graph_snapshot(request,client,database,snapshot_control)
                    except AssertionError:
                        app_log.seek(0)
                        print(app_log.read())
                        raise
                    continue
                if upstream:
                    for collection in ['rules','triggers','actions','integrations','eventlog','savedCardFilters','scrumSnapshotRows','org','team']:
                        client.command({'create':collection})
                    app=start('1')
                    subprocess.run([
                        os.environ.get('NODE','node'),str(playwright),'test',
                        *upstream_specs,
                        '--reporter=list','--output',str(out/'playwright-results'),
                        *(['--grep', upstream_filter] if upstream_filter else []),
                    ],cwd=upstream,env=dict(env,
                        WEKAN_BASE_URL=f'http://127.0.0.1:{http_port}',
                        WEKAN_MONGO_URL=f'mongodb://127.0.0.1:{mongo_port}/wekan',
                        WEKAN_PLAYWRIGHT_PROJECT='chromium',WEKAN_PLAYWRIGHT_PROBE='0',
                        WEKAN_PLAYWRIGHT_TARGET='welite',
                        WELITE_TEST_DB=str(database),
                        WEKAN_PLAYWRIGHT_ALL='0',WEKAN_PLAYWRIGHT_WORKERS='1'),
                        check=True)
                    continue
                if custom_field_lifecycle or definition_roundtrip or dropdown_editor_only or field_policy_only:
                    password = {'bcrypt': '$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
                    client.command({'insert': 'users', 'documents': [
                        dict(_id='u', username='user', services=dict(password=password))]})
                    client.command({'insert': 'boards', 'documents': [
                        dict(_id='b', title='Shared board', slug='shared-board', permission='private',
                             members=[dict(userId='u', isAdmin=True, isActive=True, isReadOnly=False)])]})
                    client.command({'insert': 'swimlanes', 'documents': [dict(_id='s', boardId='b', title='Lane')]})
                    client.command({'insert': 'lists', 'documents': [dict(_id='l', boardId='b', title='List')]})
                    app = start('')
                    status, _, body = request('POST', '/users/login', dict(username='user', password='test-password'))
                    assert status == 200, (backend, status, body)
                    token = json.loads(body)['token']
                    if field_policy_only:
                        from cfpolicy import run_shared as check_field_policy
                        check_field_policy(shared_card_request(request, token),
                                           client, database, 'u', 'b', 'l')
                    elif dropdown_editor_only:
                        check_dropdown_editor(request, client, database, token)
                    elif definition_roundtrip:
                        client.command({'insert': 'cards', 'documents': [
                            dict(_id='definition-card', boardId='b', listId='l', title='Definition fixture')]})
                        from defapi import run_shared as check_definitions
                        check_definitions(lambda method, path, data: request(method, path, data, token),
                                          client, database, 'b', 'u', roundtrip=True)
                        check_dropdown_editor(request, client, database, token)

                    else:
                        check_custom_api(request, client, database, token, lifecycle_only=True)
                    continue
                for extension in (('db',) if strict_shared else ('sqlite','db')):
                    fresh=out/('fresh-'+extension)
                    fresh_data=fresh/'local/files/db'
                    fresh_data.mkdir(parents=True)
                    fresh_file=fresh_data/('wekan.'+extension)
                    alternate=fresh_data/('wekan.sqlite' if extension=='db' else 'wekan.db')
                    fresh_port=port()
                    fresh_client=Client(fresh_port)
                    fresh_url=fresh_data.as_uri()+'/?dbext='+extension
                    if strict_shared:
                        fresh_url+='&shortnames=1'
                    fresh_command=[str(ferret),'--handler=sqlite','--sqlite-url='+fresh_url,
                        '--state-dir='+str(out/('fresh-state-'+extension)),'--listen-addr=127.0.0.1:'+str(fresh_port),
                        '--debug-addr=127.0.0.1:'+str(port()),'--log-level=ERROR','--telemetry=disable']
                    fresh_server=subprocess.Popen(fresh_command,env=env,stdout=mongo_log,stderr=mongo_log)
                    try:
                        for _ in range(100):
                            try:
                                fresh_client.command({'ping':1})
                                break
                            except OSError:
                                assert fresh_server.poll() is None
                                time.sleep(.05)
                        else:
                            raise AssertionError('FerretDB did not start')
                        assert fresh_client.command({'find':'users'})['cursor']['firstBatch']==[]
                        assert not fresh_file.exists()
                        databases=fresh_client.command({'listDatabases':1,'nameOnly':True},database='admin')
                        assert 'wekan' not in {row['name'] for row in databases['databases']}
                        if extension=='db' and not strict_shared:
                            fresh_client.command({'create':'users'})
                        app=start('1' if extension=='db' else '',fresh,WELITE_SHORT_NAMES='1' if strict_shared else '')
                        assert request('GET','/sign-in')[0]==200
                        assert fresh_file.is_file() and not alternate.exists()
                        with sqlite3.connect(fresh_file) as con:
                            names={row[0] for row in con.execute('SELECT name FROM _ferretdb_collections')}
                            assert {'users','boards','swimlanes','lists','cards'} <= names
                            assert con.execute("SELECT type FROM sqlite_master WHERE name='users'").fetchone()==('view',)
                        assert fresh_client.command({'find':'users'})['cursor']['firstBatch']==[]
                        databases=fresh_client.command({'listDatabases':1,'nameOnly':True},database='admin')
                        assert 'wekan' in {row['name'] for row in databases['databases']}
                        assert {'users','boards'} <= {row['name'] for row in
                            fresh_client.command({'listCollections':1})['cursor']['firstBatch']}
                        fresh_password={'bcrypt':'$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
                        assert fresh_client.command({'insert':'users','documents':[
                            dict(_id='first-user',username='first-user',services=dict(password=fresh_password))]})['n']==1
                        status,_,body=request('POST','/users/login',dict(username='first-user',password='test-password'))
                        assert status==200 and json.loads(body)['id']=='first-user',(status,body)
                        login=request('POST','/sign-in',urlencode(
                            dict(username='first-user',password='test-password')))
                        assert 'Set-Cookie' not in login[1]
                        assert signed_in(login)
                        published=fresh_client.find('users','first-user')[0]['services']['resume']['loginTokens']
                        assert len(published)==1,published
                        if strict_shared:
                            assert (fresh_data/'wekan.wal').is_file()
                            assert (fresh_data/'wekan.shm').is_file()
                            assert not (fresh_data/'wekan.db-wal').exists()
                            assert not (fresh_data/'wekan.db-shm').exists()
                            token=json.loads(body)['token']
                            stop()
                            app=start('1',fresh,WELITE_SHORT_NAMES='1')
                            assert request('GET','/api/user',token=token)[0]==200
                    finally:
                        fresh_server.terminate()
                        fresh_server.wait(timeout=10)
                        stop()
                    if strict_shared:
                        print('PASS: running FerretDB discovers fresh strict shared storage and retains API login across HTTP restart')
                    elif extension=='db':
                        print('PASS: FerretDB and WeLite share one wekan.db with standard sidecars')
                    else:
                        print('PASS: running FerretDB discovers the fresh database provisioned through HTTP')

                occupied=out/'occupied'
                occupied_data=occupied/'local/files/db'
                occupied_data.mkdir(parents=True)
                occupied_file=occupied_data/('wekan.db' if strict_shared else 'wekan.sqlite')
                with sqlite3.connect(occupied_file) as con:
                    con.execute('CREATE TABLE users (id TEXT PRIMARY KEY)')
                    con.execute("INSERT INTO users VALUES ('retained')")
                for mode in (('1',) if strict_shared else ('','1')):
                    app=start(mode,occupied,WELITE_SHORT_NAMES='1' if strict_shared else '')
                    assert request('GET','/sign-in')[0]==404
                    stop()
                with sqlite3.connect(occupied_file) as con:
                    assert con.execute('SELECT id FROM users').fetchall()==[('retained',)]
                    assert con.execute("SELECT name FROM sqlite_master WHERE name='_ferretdb_collections'").fetchone() is None
                assert not (occupied_data/('wekan.sqlite' if strict_shared else 'wekan.db')).exists()
                if strict_shared:
                    print('PASS: strict shared provisioning preserves an existing native database')
                    continue

                native_fresh=out/'native-fresh'
                app=start('0',native_fresh)
                assert request('GET','/sign-in')[0]==200
                stop()
                native_data=native_fresh/'local/files/db'
                assert (native_data/'wekan.db').is_file() and not (native_data/'wekan.sqlite').exists()
                native_file=native_data/'wekan.db'
                with sqlite3.connect(native_file) as con:
                    assert con.execute("SELECT type FROM sqlite_master WHERE name='integrations'").fetchone()==('table',)
                    con.execute('DROP TABLE integrations')
                app=start('',native_fresh)
                assert request('GET','/sign-in')[0]==200
                with sqlite3.connect(native_file) as con:
                    assert con.execute("SELECT type FROM sqlite_master WHERE name='integrations'").fetchone()==('table',)
                form=urlencode(dict(username='native-user',password='test-password',confirm='test-password'))
                registration=request('POST','/register',form)
                assert 'Set-Cookie' not in registration[1]
                native_session=signed_in(registration)
                native_navigation=urlencode(dict(nav_view='1',sessionId=native_session))
                status,_,body=request('POST','/users/login',dict(username='native-user',password='test-password'))
                assert status==200,(status,body)
                native_token=json.loads(body)['token']
                native_boards=[]
                for title in ('Integration board','Other board'):
                    status,_,body=request('POST','/api/boards',dict(title=title,permission='private'),native_token)
                    assert status==200,(status,body)
                    native_boards.append(json.loads(body)['_id'])
                native_board_path='/api/boards/'+native_boards[0]
                native_lanes=json.loads(request('GET',native_board_path+'/swimlanes',token=native_token)[2])
                status,_,body=request('POST',native_board_path+'/lists',dict(title='Checklist list'),native_token)
                assert status==200,(status,body)
                native_list=json.loads(body)['_id']
                status,_,body=request('POST',native_board_path+'/lists/'+native_list+'/cards',
                    dict(title='Native checklist card',swimlaneId=native_lanes[0]['_id']),native_token)
                assert status==200,(status,body)
                native_card=json.loads(body)['_id']
                checks_path=native_board_path+'/cards/'+native_card+'/checklists'
                status,_,body=request('POST',checks_path,dict(title='Native <steps>'),native_token)
                assert status==200,(status,body)
                check_id=json.loads(body)['_id']
                assert request('POST',checks_path+'/'+check_id+'/items',dict(title='Native & item'),native_token)[0]==200
                details_path='/board/card?id='+native_boards[0]+'&card='+native_card
                status,head,body=request('POST',details_path,native_navigation)
                assert status==200 and 'Set-Cookie' not in head,(status,head)
                assert b'Native &lt;steps&gt;' in body and b'Native &amp; item' in body
                assert request('GET',details_path)[0]==404
                print('PASS: native HTML card details show escaped checklist content without cookies')
                integration_base='/api/boards/'+native_boards[0]+'/integrations'
                assert request('POST',integration_base,dict(url='https://1.1.1.1/hook'))[0]==401
                assert request('POST',integration_base,dict(url='https://127.0.0.1/hook'),native_token)[0]==400
                status,_,body=request('POST',integration_base,dict(url='https://1.1.1.1/hook'),native_token)
                assert status==200,(status,body)
                integration_id=json.loads(body)['_id']
                integration=integration_base+'/'+integration_id
                status,_,body=request('GET',integration,token=native_token)
                assert status==200,(status,body)
                document=json.loads(body)
                assert document['activities']==['all'] and document['boardId']==native_boards[0]
                assert document['enabled'] is True and document['createdAt'].endswith('Z')
                wrong='/api/boards/'+native_boards[1]+'/integrations/'+integration_id
                assert request('DELETE',wrong,token=native_token)[0]==404
                assert request('PUT',integration,dict(url='https://[::1]/',title='invalid'),native_token)[0]==400
                assert json.loads(request('GET',integration,token=native_token)[2])==document
                changes=dict(url='https://1.0.0.1/updated',title='Updated',enabled=False,activities=[])
                assert request('PUT',integration,changes,native_token)[0]==200
                assert json.loads(request('GET',integration_base,token=native_token)[2])==[dict(document,**changes)]
                native_page='/board/webhooks?id='+native_boards[0]
                status,headers,body=request('POST',native_page,native_navigation)
                assert status==200 and 'Set-Cookie' not in headers and b'Updated' in body
                assert request('DELETE',integration,token=native_token)[0]==200
                assert request('GET',integration,token=native_token)[0]==404
                assert request('POST',integration_base,dict(url='https://1.1.1.1/cleanup'),native_token)[0]==200
                assert request('DELETE','/api/boards/'+native_boards[0],token=native_token)[0]==200
                with sqlite3.connect(native_file) as con:
                    assert con.execute('SELECT count(*) FROM integrations').fetchone()==(0,)
                print('PASS: native REST integrations support legacy upgrade, scoped CRUD and board cascade')
                stop()
                assert not (native_data/'wekan.sqlite').exists()

                if backend=='cli':
                    fallback=out/'no-extension'
                    app=start('',fallback,WELITE_SQLITE_EXT='')
                    assert request('GET','/sign-in')[0]==200
                    stop()
                    fallback_data=fallback/'local/files/db'
                    assert (fallback_data/'wekan.db').is_file()
                    assert not (fallback_data/'wekan.sqlite').exists()
                print('PASS: native provisioning and reuse preserve the native store')

                now=DateMs(int(time.time()*1000))
                password={'bcrypt':'$2b$04$......................b8CYpLYfgS/XMWDCU3/.oCRJREnOf3y'}
                client.command({'insert':'users','documents':[dict(_id='u',username='user',services=dict(password=password),profile=dict(language='ar',retained=Long(9007199254740993)),extra=Long(9007199254740993))]})
                client.command({'insert':'boards','documents':[dict(_id='b',title='Shared board',slug='shared-board',permission='private',createdAt=now,members=[dict(userId='u',isAdmin=True,isActive=True,isReadOnly=False)])]})
                client.command({'insert':'swimlanes','documents':[dict(_id='s',boardId='b',title='Lane',createdAt=now)]})
                client.command({'insert':'lists','documents':[dict(_id='l',boardId='b',title='List',createdAt=now)]})
                app=start('0')
                refused=request('GET','/')
                assert refused[0]==404 and not shadow.exists(),(backend,refused[0],shadow.exists(),refused[2])
                stop()
                app=start('')
                assert request('GET','/sign-in')[0]==200 and not shadow.exists()
                client.command({'create':'settings'})
                client.command({'insert':'settings','documents':[
                    dict(_id='registration-policy',loginOptions=dict(passwordLoginEnabled=False))]})
                try:
                    status,headers,body=request('POST','/register?lang=ar',
                        'username=policy-refused&password=test-password&confirm=test-password')
                    assert status==200 and headers['Content-Language']=='ar'
                    assert '<p>التسجيل باستخدام كلمة مرور غير متاح.</p>'.encode() in body
                    assert 'Location' not in headers and 'Set-Cookie' not in headers
                    assert not client.command({'find':'users','filter':{'username':'policy-refused'}})['cursor']['firstBatch']
                finally:
                    client.command({'delete':'settings','deletes':[dict(q={'_id':'registration-policy'},limit=1)]})
                print('PASS: disabled password registration returns localized policy denial without creating an account')

                with sqlite3.connect(database) as con:
                    assert con.execute("SELECT type FROM sqlite_master WHERE name='users'").fetchone()==('view',)
                status,_,body=request('POST','/users/login',dict(username='user',password='test-password'))
                assert status==200,(backend,status,body)
                login=json.loads(body);token=login['token']
                assert login['id']=='u' and request('GET','/api/boards/b',token=token)[0]==200
                policy_collection='tableVisibilityModeSettings'
                client.command({'create':policy_collection})
                def board_setting(route, field, enabled, expected):
                    status,_,body=request('POST','/admin/settings/'+route,
                        urlencode({field:'on' if enabled else 'off'}),cookie='meteor_login_token='+token)
                    assert status==expected,(status,body[:160])
                def site_role(enabled):
                    update={'$set':{'isAdmin':True}} if enabled else {'$unset':{'isAdmin':''}}
                    client.command({'update':'users','updates':[dict(q=dict(_id='u'),u=update)]})
                board_setting('board-creation','adminOnly',True,404)
                site_role(True)
                try:
                    board_setting('board-creation','adminOnly',True,303)
                    board_setting('private-boards','privateOnly',True,303)
                finally:
                    site_role(False)
                board_body=dict(title='Created board',permission='public',owner='foreign-user')
                assert request('POST','/api/boards',board_body,token)[0]==403
                site_role(True)
                try:
                    board_setting('board-creation','adminOnly',False,303)
                finally:
                    site_role(False)
                for key, enabled in [('boardCreationAdminOnly',False),('allowPrivateOnly',True)]:
                    saved,=client.find(policy_collection,'tableVisibilityMode-'+key)
                    assert saved['booleanValue'] is enabled
                status,_,body=request('POST','/api/boards',board_body,token)
                assert status==200,(status,body)
                created_board=json.loads(body)
                saved_board,=client.find('boards',created_board['_id'])
                owner,=saved_board['members']
                assert owner['userId']=='u' and owner['isAdmin'] is True and owner['isActive'] is True
                assert saved_board['permission']=='private'
                default_lane,=client.find('swimlanes',created_board['defaultSwimlaneId'])
                assert default_lane['boardId']==created_board['_id']
                assert request('DELETE','/api/boards/'+created_board['_id'],token=token)[0]==200
                print('PASS: REST board creation obeys shared settings and creates the caller owner and default swimlane')
                user=client.find('users','u')[0];assert user['extra']==Long(9007199254740993)
                shared=user['services']['resume']['loginTokens'];assert len(shared)==1 and isinstance(shared[0]['when'],DateMs)
                assert shared[0]['hashedToken']==base64.b64encode(hashlib.sha256(token.encode()).digest()).decode()
                client.command({'update':'boards','updates':[dict(q=dict(_id='b'),u={'$set':{'title':'Mongo changed'}})]})
                assert b'Mongo changed' in request('GET','/api/boards/b',token=token)[2]
                status,_,body=request('POST','/api/boards/b/lists/l/cards',dict(title='HTTP card',swimlaneId='s'),token)
                assert status==200,(backend,status,body)
                card=client.find('cards',json.loads(body)['_id'])[0]
                assert card['title']=='HTTP card' and isinstance(card['createdAt'],DateMs)
                card_path='/api/boards/b/lists/l/cards/'+card['_id']
                assert card['members']==[] and card['assignees']==[]
                client.command({'update':'cards','updates':[
                    dict(q=dict(_id=card['_id']),u={'$set':{'members':None},'$unset':{'assignees':''}})]})
                status,_,body=update_resource(card_path, dict(members=None,assignees=''), token)
                assert status==200,(backend,status,body)
                assignments=client.find('cards',card['_id'])[0]
                assert assignments['members']==[] and assignments['assignees']==[]
                print('PASS: shared REST card assignments normalize missing and null BSON arrays')
                dates=dict(receivedAt=0,startAt='-1',dueAt='2026-06-07T14:00:00.000+02:00',endAt='2026-06-08')
                assert update_resource(card_path, dates, token)[0]==200
                stored=client.find('cards',card['_id'])[0]
                assert [stored[field] for field in dates]==[
                    DateMs(0),DateMs(-1),DateMs(1780833600000),DateMs(1780876800000)]
                assert update_resource(card_path, dict(members=['u']), token)[0]==200
                def my_cards(query=''):
                    status,_,body=request('GET','/api/user/cards'+query,token=token)
                    assert status==200,(status,body)
                    return {item['_id']:item for item in json.loads(body)}
                assert my_cards('?due=yes&from=2026-06-07&to=2026-06-08')[card['_id']]['members']==['u']
                assert card['_id'] not in my_cards('?to=2026-06-06')
                board_members=client.find('boards','b')[0]['members']
                def set_card_membership(members):
                    result=client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'members':members}})]})
                    assert result['n']==1 and not result.get('writeErrors'),result
                    assert client.find('boards','b')[0]['members']==members,(result,client.find('boards','b')[0]['members'],members)
                private=dict(authenticationMethod='hidden-provider',lastConnectionDate=DateMs(1780876800000))
                preview=dict(_id='profile-preview',username='preview-user',profile=dict(fullname=private,
                    initials=[private],avatarUrl=private),**private)
                assert client.command({'insert':'users','documents':[preview]})['n']==1
                try:
                    status,_,body=request('POST','/_methods/searchUsers',json.dumps(['preview-user','b']).encode(),
                        cookie='meteor_login_token='+token)
                    assert status==200 and json.loads(body)['result']==[
                        dict(_id=preview['_id'],username='preview-user',fullname='')],(status,body)
                    set_card_membership(board_members+[dict(userId=preview['_id'],isActive=True,isAdmin=False)])
                    status,_,body=request('GET','/api/boards/b/members',token=token)
                    assert status==200 and b'hidden-provider' not in body,(status,body)
                    member,=[row for row in json.loads(body) if row['userId']==preview['_id']]
                    assert member==dict(userId=preview['_id'],username='preview-user',fullname=None,initials=None,
                                        isActive=True,role='normal'),member
                    assert client.find('users',preview['_id'])[0]==preview
                finally:
                    set_card_membership(board_members)
                    client.command({'delete':'users','deletes':[dict(q={'_id':preview['_id']},limit=1)]})
                print('PASS: LoginMetadataBleed keeps BSON login fields out of member search and board profiles')
                try:
                    set_card_membership([dict(board_members[0],isReadAssignedOnly=True)])
                    assert card['_id'] not in my_cards()
                    set_card_membership([])
                    assert card['_id'] not in my_cards()
                finally:
                    set_card_membership(board_members)
                assert update_resource(card_path, dict(members=[]), token)[0]==200
                stored=client.find('cards',card['_id'])[0]
                def discovered_boards():
                    status,headers,body=request('GET','/api/user?include=boards',token=token)
                    assert status==200 and 'no-store' in headers['Cache-Control'],(status,body)
                    return {row['boardId'] for row in json.loads(body)['boards']}
                try:
                    assert 'b' in discovered_boards()
                    set_card_membership([dict(board_members[0],isActive=False)])
                    assert 'b' not in discovered_boards()
                    status,_,body=request('GET','/api/users/u/boards',token=token)
                    assert status==200 and all(row['_id']!='b' for row in json.loads(body))
                finally:
                    set_card_membership(board_members)
                assert 'b' in discovered_boards()
                print('PASS: shared tracker discovery follows membership removal and reactivation')
                print('PASS: shared My Cards requires active board membership and applies due date bounds')
                dep_source='dep-source';dep_target='dep-target'
                client.command({'insert':'cards','documents':[dict(_id=card_id,boardId='b',
                    swimlaneId='s',listId='l',title='Dependency fixture',archived=False)
                    for card_id in (dep_source,dep_target)]})
                dep_path=f"/api/boards/b/cards/{dep_source}/dependencies"
                dep_item=dep_path+'/'+dep_target
                dep_input=dict(cardId=dep_target,type='blocks')
                try:
                    set_card_membership([dict(userId='u',isActive=True,isReadOnly=True,isNormalAssignedOnly=False,isWorker=False)])
                    assert request('POST',dep_path,dep_input,token)[0]==403
                    set_card_membership([dict(userId='u',isActive=True,isReadOnly=False,isNormalAssignedOnly=True,isWorker=False)])
                    assert request('POST',dep_path,dep_input,token)[0]==403
                    set_card_membership([dict(userId='u',isActive=True,isReadOnly=False,isNormalAssignedOnly=False,isWorker=True)])
                    dependency_response=request('POST',dep_path,dep_input,token)
                    assert dependency_response[0]==200,dependency_response
                    assert request('PUT',dep_item,dict(type='fixes'),token)[0]==200
                    before=client.find('cards',dep_source)[0]['cardDependencies']
                    with sqlite3.connect(database) as con:
                        con.execute("CREATE TRIGGER dependency_revoke INSTEAD OF UPDATE ON card_dependencies "
                                    "BEGIN DELETE FROM board_members WHERE boardId='b' AND userId='u'; END")
                    try:
                        assert request('PUT',dep_item,dict(type='blocks'),token)[0]==409
                        assert client.find('cards',dep_source)[0]['cardDependencies']==before
                        assert client.find('boards','b')[0]['members'][0]['isWorker'] is True
                    finally:
                        with sqlite3.connect(database) as con:
                            con.execute('DROP TRIGGER dependency_revoke')
                    assert request('DELETE',dep_item,token=token)[0]==200
                    status,_,body=request('DELETE',dep_item,token=token)
                    assert status==404 and json.loads(body)=={'error':'Dependency not found'}
                    def set_dependencies(entries):
                        result=client.command({'update':'cards','updates':[dict(q={'_id':dep_source},
                            u={'$set':{'cardDependencies':entries}})]})
                        assert result['n']==1 and not result.get('writeErrors'),result
                    set_card_membership(board_members)
                    set_dependencies([dict(cardId=dep_target,type='blocks',color='red',icon='unknown-icon')])
                    assert request('PUT',dep_item,dict(type='fixes'),token)[0]==200
                    assert client.find('cards',dep_source)[0]['cardDependencies']==[
                        dict(cardId=dep_target,type='fixes',color='#eb144c',icon='link')]
                    set_dependencies([dep_target,'retained-legacy'])
                    status,_,body=request('GET',dep_path,token=token)
                    assert status==200 and json.loads(body)[0]==dict(cardId=dep_target,
                        type='related-to',color='#eb144c',icon='link'),(status,body)
                    assert request('PUT',dep_item,dict(type='fixes'),token)[0]==200
                    assert client.find('cards',dep_source)[0]['cardDependencies']==[
                        dict(cardId=dep_target,type='fixes',color='#eb144c',icon='link'),'retained-legacy']
                    set_dependencies([dep_target,'retained-legacy'])
                    assert request('DELETE',dep_item,token=token)[0]==200
                    assert client.find('cards',dep_source)[0]['cardDependencies']==['retained-legacy']
                    set_dependencies([dep_target,dict(cardId=dep_target,type='related-to')])
                    assert request('DELETE',dep_item,token=token)[0]==409
                    assert client.find('cards',dep_source)[0]['cardDependencies']==[
                        dep_target,dict(cardId=dep_target,type='related-to')]
                    set_dependencies([Regex(dep_target,'')])
                    status,_,body=request('GET',dep_path,token=token)
                    assert status==200 and json.loads(body)==[]
                    assert request('POST',dep_path,dep_input,token)[0]==409
                    retained,=client.find('cards',dep_source)[0]['cardDependencies']
                    assert isinstance(retained,Regex) and (retained.pattern,retained.options)==(dep_target,'')
                    set_dependencies(None)
                    assert request('POST',dep_path,dep_input,token)[0]==200
                    client.command({'insert':'customBoardRoles','documents':[dict(_id='dep-role',
                        name='Dependency role',capabilities=dict(moveCard=True))]})
                    assigned_role=dict(userId='u',isActive=True,isReadOnly=True,customRoleId='dep-role')
                    set_card_membership([assigned_role])
                    assert request('PUT',dep_item,dict(type='fixes'),token)[0]==200
                    client.command({'update':'customBoardRoles','updates':[dict(q={'_id':'dep-role'},
                        u={'$set':{'capabilities.moveCard':False}})]})
                    set_card_membership([dict(assigned_role,isReadOnly=False)])
                    assert request('DELETE',dep_item,token=token)[0]==403
                    client.command({'delete':'customBoardRoles','deletes':[dict(q={'_id':'dep-role'},limit=1)]})
                    assert request('DELETE',dep_item,token=token)[0]==200


                finally:
                    set_card_membership(board_members)
                    client.command({'delete':'cards','deletes':[dict(q={'_id':card_id},limit=1)
                        for card_id in (dep_source,dep_target)]})
                print('PASS: REST dependencies enforce role and assignment scope and roll back permission changes')
                domain_path='/api/boards/b/domains'
                assert request('GET',domain_path,token=token)[0]==403
                assert request('POST',domain_path,dict(domain='user@example.com'),token)[0]==400
                for domain in ('  PARTNER.EXAMPLE  ', 'partner.example'):
                    status,_,body=request('POST',domain_path,dict(domain=domain),token)
                    assert status==200 and json.loads(body)==[dict(domain='partner.example',isActive=True)]
                status,_,body=request('POST',domain_path,dict(domain='second.example'),token)
                assert status==200 and len(json.loads(body))==2
                domain_members=client.find('boards','b')[0]['members']
                set_card_membership([dict(m,isAdmin=False) if m['userId']=='u' else m for m in domain_members])
                try:
                    assert request('POST',domain_path,dict(domain='third.example'),token)[0]==403
                    assert request('DELETE',domain_path+'/partner.example',token=token)[0]==403
                finally:
                    set_card_membership(domain_members)
                normalized_delete=domain_path+'/%20PARTNER.EXAMPLE%20'
                status,_,body=request('DELETE',normalized_delete,token=token)
                assert status==200 and json.loads(body)==[dict(domain='second.example',isActive=True)],(status,body)
                assert client.find('boards','b')[0]['domains']==[dict(domain='second.example',isActive=True)]
                status,_,body=request('DELETE',normalized_delete,token=token)
                assert status==404 and json.loads(body)=={'error':'Domain not found'}
                assert request('DELETE',domain_path+'/second.example',token=token)[0]==200
                client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$unset':{'domains':''}})]})
                print('PASS: board domain writes normalize names and preserve siblings on deletion')
                status, _, body = update_resource(card_path, dict(dueAt='invalid'), token)
                assert status==400 and json.loads(body)['reason']=='Invalid dueAt', (status,body)
                assert client.find('cards',card['_id'])[0]==stored
                assert update_resource(card_path, dict(receivedAt=None,startAt='null',dueAt='',endAt=''), token)[0]==200
                cleared=client.find('cards',card['_id'])[0]
                assert all(field not in cleared for field in dates)
                print('PASS: shared REST card dates set as BSON Date and clear by field removal')

                update=dict(dueComplete=True,stickers=[dict(icon='star',highlight='round')],
                            locations=[dict(name='HQ',latitude='60.17',longitude=24.94)])
                assert update_resource(card_path, update, token)[0]==200
                decorated,=client.find('cards',card['_id'])
                assert decorated['dueComplete'] is True and decorated['stickers']==update['stickers']
                location,=decorated['locations']
                assert location['_id'] and location['name']=='HQ' and location['latitude']==60.17 and location['longitude']==24.94
                assert update_resource(card_path, dict(dueComplete=False,locations=[dict(latitude='bad')]), token)[0]==400
                assert client.find('cards',card['_id'])[0]==decorated
                assert update_resource(card_path, dict(dueComplete=False,stickers=[],locations=[]), token)[0]==200
                undecorated,=client.find('cards',card['_id'])
                assert undecorated['dueComplete'] is False and undecorated['stickers']==[] and undecorated['locations']==[]
                print('PASS: REST card decorations normalize coordinates and reject invalid updates atomically')

                for payload,overtime in [(dict(isOverTime=True),True),('isOverTime=false',False)]:
                    status,_,body=update_resource(card_path, payload, token)
                    assert status==200 and json.loads(body)==dict(_id=card['_id'])
                    stored=client.find('cards',card['_id'])[0]
                    assert stored['isOvertime'] is overtime and 'isOverTime' not in stored
                    status,_,body=request('GET',card_path,token=token)
                    assert status==200 and json.loads(body)['isOvertime'] is overtime
                status,_,body=update_resource(card_path, dict(isOverTime=None,title='Do not write'), token)
                assert status==400 and json.loads(body)==dict(error='Invalid isOverTime')
                assert client.find('cards',card['_id'])[0]==stored
                print('PASS: REST overtime uses the canonical boolean and rejects invalid edits atomically')

                for payload,sort in [(dict(sort=0),0),(dict(sort=-1.25),-1.25),('sort=0',0)]:
                    status,_,body=update_resource(card_path, payload, token)
                    assert status==200 and json.loads(body)==dict(_id=card['_id'])
                    stored=client.find('cards',card['_id'])[0]
                    assert stored['sort']==sort
                    status,_,body=request('GET',card_path,token=token)
                    assert status==200 and json.loads(body)['sort']==sort
                status,_,body=update_resource(card_path, dict(sort=' ',title='Do not write'), token)
                assert status==400 and json.loads(body)==dict(error='Invalid sort')
                assert client.find('cards',card['_id'])[0]==stored
                print('PASS: REST card sort persists zero and fractional values and rejects invalid edits atomically')

                for relation,noun,key in [('members','Member','memberId'),('assignees','Assignee','assigneeId')]:
                    endpoint=card_path+'/'+relation+'/u'
                    for method,prefix,assigned in [('POST','join',['u']),('DELETE','unjoin',[])]:
                        for _ in range(2):
                            status,_,body=request(method,endpoint,token=token)
                            assert status==200 and json.loads(body)[relation]==assigned,(status,body)
                        events=client.command({'find':'activities','filter':{
                            'cardId':card['_id'],'activityType':prefix+noun,key:'u'}})['cursor']['firstBatch']
                        event,=events
                        assert (event['username'],event['boardId'],event['listId'])==('user','b','l')
                print('PASS: dedicated REST assignments record one activity for each actual addition or removal')

                for payload,description in [(dict(description="O'Brien"),"O'Brien"),
                                            (dict(description=None),''),('description=From+form','From form'),
                                            ('description=','')]:
                    status,_,body=update_resource(card_path, payload, token)
                    assert status==200 and json.loads(body)['description']==description,(status,body)
                    stored=client.find('cards',card['_id'])[0]
                    assert stored['description']==description
                for invalid in [0,False,[],{}]:
                    status,_,body=update_resource(card_path, dict(description=invalid,title='Do not write'), token)
                    assert status==400 and json.loads(body)==dict(error='Invalid description')
                    assert client.find('cards',card['_id'])[0]==stored
                print('PASS: REST card description clears with null or empty form values and rejects invalid edits atomically')

                status,_,body=request('POST','/api/boards/b/lists/l/cards',
                    dict(title='Single subtask',swimlaneId='s',parentId=card['_id']),token)
                assert status==200,(status,body)
                subtask_id=json.loads(body)['_id']
                assert client.find('cards',subtask_id)[0]['parentId']==card['_id']
                assert request('DELETE','/api/boards/b/lists/l/cards/'+subtask_id,token=token)[0]==200
                print('PASS: single REST card creation persists its visible parent')

                jira = dict(
                    issues=[dict(key='EST-1', fields=dict(summary='Estimate zero', customfield_10016=0,
                        customfield_10020='0|abc:', customfield_10022=[dict(id=7, name='Sprint', state='future')],
                        fixVersions=[dict(id='10050', name='Release', released=True, releaseDate='2026-10-10')]))],
                    names={'customfield_10020': 'Rank'},
                    schema={'customfield_10016': dict(type='number'),
                            'customfield_10022': dict(custom='com.pyxis.greenhopper.jira:gh-sprint')},
                    wekanScrumMapping=dict(estimateFieldId='customfield_10016', estimateUnit='hours'),
                )
                status, _, body = request('POST', '/api/boards/import?source=jira', jira, token)
                assert status == 200, (status, body)
                jira_id = json.loads(body)['_id']
                jira_board, = client.command({'find':'boards','filter':{'_id':jira_id}})['cursor']['firstBatch']
                jira_card, = client.command({'find':'cards','filter':{'boardId':jira_id}})['cursor']['firstBatch']
                assert jira_card['scrum']['backlogRank'] == 1
                jira_sprint, = client.command({'find':'scrumSprints','filter':{'boardId':jira_id}})['cursor']['firstBatch']
                assert jira_sprint['state'] == 'planned' and jira_sprint['provenance'] == dict(system='jira', recordId='7')
                assert jira_card['scrum']['sprintId'] == jira_sprint['_id']
                jira_field, = client.command({'find':'customFields','filter':{'boardIds':jira_id,'settings.jiraEstimateFieldId':'customfield_10016'}})['cursor']['firstBatch']
                assert jira_board['scrum'] == dict(enabled=True, estimateSource='customField',
                    estimateCustomFieldId=jira_field['_id'], estimateUnit='hours')
                jira_export = '/api/boards/' + jira_id + '/export'
                status, _, body = request('GET', jira_export + '/jira?fields=scrum,custom-fields', token=token)
                assert status == 200, (status, body)
                jira_dump = json.loads(body)
                assert jira_dump['wekanScrumMapping'] == jira['wekanScrumMapping']
                assert jira_dump['issues'][0]['fields']['customfield_10016'] == 0
                assert jira_dump['issues'][0]['fields']['fixVersions'] == [
                    dict(id='10050', name='Release', released=True, releaseDate='2026-10-10')]
                jira_release, = client.command({'find':'scrumReleases','filter':{'boardId':jira_id}})['cursor']['firstBatch']
                assert jira_release['provenance'] == dict(system='jira', recordId='10050')
                assert isinstance(jira_release['releasedAt'], DateMs)
                status, _, body = request('GET', jira_export + '?fields=description', token=token)
                assert status == 200 and 'scrum' not in json.loads(body), (status, body)
                print('PASS: Jira estimates survive shared import and export with remapped Scrum settings')
                reactions = [dict(emoji='❤️', authors=['Finn', 'Maya']),
                             dict(name=':heart:', authors=['Finn']),
                             dict(emoji='👍', authors=['Maya']),
                             dict(emoji='🇫🇮', authors=['Ignored'])]
                note = dict(body='Review', wekanCommentId='note', wekanReactions=reactions)
                issue = dict(key='CHECK-1', fields=dict(summary='Review', comment=dict(comments=[note])))
                payload = dict(board=dict(wekanTextFormat='markdown', issues=[issue]), membersMode='placeholder')
                status, _, body = request('POST', '/api/boards/import/jira', payload, token)
                assert status == 200, (status, body[:300])
                reaction_board = json.loads(body)['_id']
                record, = client.command({'find':'card_comment_reactions',
                    'filter':{'boardId':reaction_board}})['cursor']['firstBatch']
                codes = {entry['reactionCodepoint']:entry['userIds'] for entry in record['reactions']}
                assert set(codes) == {'&#10084;', '&#128077;'}, codes
                first, second = codes['&#10084;']
                assert first != second and 'u' not in (first, second) and codes['&#128077;'] == [second]
                for identity, username in [(first, 'Finn'), (second, 'Maya')]:
                    imported = client.find('users', identity)[0]
                    assert imported['username'] == username and imported['loginDisabled']
                # Other cards and BSON lookalikes must never supply a reaction to this comment.
                for k, other in enumerate(['foreign', Regex(record['cardId'], '')]):
                    wrong = dict(record, _id='reaction-mismatch-'+str(k), cardId=other,
                                 reactions=[dict(reactionCodepoint='&#128640;',userIds=['u'])])
                    assert client.command({'insert':'card_comment_reactions','documents':[wrong]})['n'] == 1
                extra = dict(record, _id='reaction-extra', reactions=[
                    dict(reactionCodepoint='&#128640;',userIds=[Regex('u','')]),
                    dict(reactionCodepoint=Regex('&#128640;',''),userIds=['u']),
                    dict(reactionCodepoint='&#55296;',userIds=['u']),
                    dict(reactionCodepoint='&#10084;',userIds=[second])])
                assert client.command({'insert':'card_comment_reactions','documents':[extra]})['n'] == 1
                path = '/api/boards/'+reaction_board+'/export/jira'
                status, _, body = request('GET', path, token=token)
                assert status == 200, (status, body[:300])
                exported_note, = json.loads(body)['issues'][0]['fields']['comment']['comments']
                assert exported_note['wekanReactions'] == [dict(emoji='❤', authors=['Finn','Maya']),
                                                            dict(emoji='👍', authors=['Maya'])], exported_note
                status, _, body = request('GET', path+'?fields=comments', token=token)
                assert status == 200 and b'wekanReactions' not in body, (status, body[:300])
                print('PASS: Jira reactions preserve mapped people, merge aliases and require the stored card')


                export_path='/api/boards/b/export'
                status, _, body = request('GET', export_path + '?listId=l', token=token)
                assert status == 200, (status, body)
                scoped = json.loads(body)
                assert [row['_id'] for row in scoped['lists']] == ['l']
                assert card['_id'] in {row['_id'] for row in scoped['cards']}
                assert all(row['listId'] == 'l' for row in scoped['cards'])
                status, _, body = request('GET', export_path + '?listId=missing-list', token=token)
                assert status == 200, (status, body)
                scoped = json.loads(body)
                assert scoped['lists'] == scoped['cards'] == []
                print('PASS: REST board export scopes lists and cards to the selected list')
                for collection in ['rules','triggers','actions']:
                    client.command({'create':collection})
                client.command({'insert':'rules','documents':[
                    dict(_id='rule-b',boardId='b',triggerId='trigger-b',actionId='action-b',
                         extraTriggerIds=['trigger-extra','trigger-extra'],extraActionIds=['action-extra']),
                    dict(_id='rule-other',boardId='other',triggerId='trigger-other',actionId='action-other')]})
                client.command({'insert':'triggers','documents':[
                    dict(_id=key,boardId='other' if key=='trigger-other' else 'b',activityType='createCard') for key in ['trigger-b','trigger-extra','trigger-other']]})
                client.command({'insert':'actions','documents':[
                    dict(_id=key,boardId='other' if key=='action-other' else 'b',actionType='moveCardToTop') for key in ['action-b','action-extra','action-other']]})
                status,_,body=request('GET',export_path+'?attachments=false',token=token)
                assert status==200,(status,body)
                exported=json.loads(body)
                assert exported['_format']=='wekan-board-1.0.0' and exported['cards'][0]['_id']==card['_id']
                assert [r['_id'] for r in exported['rules']]==['rule-b']
                assert [r['_id'] for r in exported['triggers']]==['trigger-b','trigger-extra']
                assert [r['_id'] for r in exported['actions']]==['action-b','action-extra']
                import_path='/api/boards/import'
                invalid_export=dict(exported,rules=[dict(exported['rules'][0],triggerId='missing')])
                assert request('POST',import_path,dict(board=invalid_export),token)[0]==400
                for key, part in [('extraTriggerIds', 'trigger-extra'), ('extraActionIds', 'action-extra')]:
                    oversized = dict(exported['rules'][0], **{key: [part]*11})
                    invalid = dict(exported, rules=[oversized])
                    assert request('POST', import_path, dict(board=invalid), token)[0] == 400
                print('PASS: shared workflow import rejects more than ten extra triggers or actions')
                input_card=exported['cards'][0]['_id']
                imported_payload=dict(exported,comments=[dict(_id='import-comment',cardId=input_card,text='Imported comment')],
                    checklists=[dict(_id='import-checklist',cardId=input_card,title='Imported checklist',
                                     dueAt='2026-06-07T12:00:00.000Z')],
                    checklistItems=[dict(_id='import-item',checklistId='import-checklist',cardId=input_card,
                                         title='Imported item',isFinished=True)])
                client.command({'insert':'users','documents':[dict(_id='import-local-author',username='import-local-author')]})
                mapping={'external-author':'import-local-author','external-alias':'import-local-author'}
                imported_payload['cards']=[dict(exported['cards'][0],members=['external-author','external-alias','unmapped'],
                    assignees=['external-alias'],requesters=['external-author'],assigners=['unmapped'])]
                imported_payload['customFields']=[
                    dict(_id='import-field',name='Imported field',type='dropdownMultiSelect',alwaysOnCard=True,
                         settings=dict(dropdownItems=[dict(_id='keep-option',name='Choice')])),
                    dict(_id='import-empty',name='Empty field',type='text')]
                imported_payload['cards'][0]['customFields']=[
                    dict(_id='import-field',value=['keep-option']),dict(_id='import-empty',value=None)]
                unknown_field=dict(imported_payload,cards=[dict(imported_payload['cards'][0],
                    customFields=[dict(_id='missing',value='unknown')])])
                assert request('POST',import_path,dict(board=unknown_field),token)[0]==400
                imported_payload['cards'][0].update(createdAt='2026-01-02T03:04:05.000Z',
                    receivedAt='2026-02-01T00:00:00.000Z',startAt='2026-02-02T00:00:00.000Z',
                    dueAt='2026-02-03T00:00:00.000Z',endAt='2026-02-04T00:00:00.000Z',
                    spentTime=1.25,isOvertime=True,requestedBy="O'Brien",assignedBy='Scheduler',archived=True)
                created_in_history='2025-01-02T03:04:05.000Z'
                imported_payload['activities']=[
                    dict(activityType='createCard',cardId=input_card,createdAt=created_in_history,userId='external-author'),
                    dict(activityType='createCard',cardId='unrelated',createdAt='invalid',userId='unknown')]
                broken_dates=dict(imported_payload,cards=[dict(imported_payload['cards'][0],startAt='invalid')])
                assert request('POST',import_path,dict(board=broken_dates),token)[0]==400
                imported_payload['labels']=[dict(_id='source-label',name='Imported label',color='green')]
                imported_payload['cards'][0]['labelIds']=['source-label','source-label']
                for collection in ['triggers','actions']:
                    imported_payload[collection]=[dict(row,labelId='source-label') for row in exported[collection]]
                unknown_label=dict(imported_payload,cards=[dict(imported_payload['cards'][0],labelIds=['missing'])])
                assert request('POST',import_path,dict(board=unknown_label),token)[0]==400
                imported_payload['members']=[dict(userId='external-author',isActive=True,isAdmin=True)]
                imported_payload['comments'][0]['userId']='external-author'
                assert request('POST',import_path,dict(board=imported_payload,
                    membersMapping={'external-author':'unknown-user'}),token)[0]==400
                attachment_contents=b'Board import binary fixture\x00'
                imported_payload['attachments']=[dict(_id='import-attachment',cardId=input_card,name='Imported file.bin',
                    type='application/octet-stream',file=base64.b64encode(attachment_contents).decode())]
                imported_payload['cards'][0]['coverId']='import-attachment'
                bad_payload=dict(imported_payload,rules=invalid_export['rules'])
                stored_before=set(data.parent.glob('attachme/**/*.bin'))
                assert request('POST',import_path,dict(board=bad_payload),token)[0]==400
                assert set(data.parent.glob('attachme/**/*.bin'))==stored_before
                status,_,body=request('POST',import_path,dict(board=imported_payload,membersMapping=mapping),token)
                assert status==200,(status,body)
                imported_id=json.loads(body)['_id']
                assert imported_id!='b'
                def imported_rows(collection):
                    return client.command({'find':collection,'filter':dict(boardId=imported_id)})['cursor']['firstBatch']
                imported_rule,=imported_rows('rules')
                assert imported_rule['triggerId']!='trigger-b' and imported_rule['actionId']!='action-b'
                assert set(imported_rule['extraTriggerIds'])<={r['_id'] for r in imported_rows('triggers')}
                imported_card,=imported_rows('cards')
                assert imported_card['listId'] in {r['_id'] for r in imported_rows('lists')}
                assert imported_card['swimlaneId'] in {r['_id'] for r in imported_rows('swimlanes')}
                assert imported_card['members']==imported_card['assignees']==imported_card['requesters']==['import-local-author']
                assert imported_card['assigners']==[]
                for field in ['createdAt','receivedAt','startAt','dueAt','endAt']:
                    original=created_in_history if field=='createdAt' else imported_payload['cards'][0][field]
                    instant=datetime.datetime.fromisoformat(original.replace('Z','+00:00'))
                    assert imported_card[field]==DateMs(int(instant.timestamp()*1000)),(field,imported_card[field])
                for field in ['spentTime','isOvertime','requestedBy','assignedBy','archived']:
                    assert imported_card[field]==imported_payload['cards'][0][field],(field,imported_card[field])
                assert imported_card['userId']=='import-local-author'
                print('PASS: matching card creation activity supplies the original date and mapped author')
                print('PASS: board import preserves card scheduling dates, elapsed time, bylines and archive status')
                imported_label,=client.find('boards',imported_id)[0]['labels']
                assert imported_label['_id']!='source-label'
                assert imported_label['name']=='Imported label' and imported_label['color']=='green'
                assert imported_card['labelIds']==[imported_label['_id']]
                for collection in ['triggers','actions']:
                    assert {row['labelId'] for row in imported_rows(collection)}=={imported_label['_id']}
                print('PASS: board import remaps label references on cards and workflow actions and triggers')
                imported_fields=client.command({'find':'customFields','filter':{'boardIds':imported_id}})['cursor']['firstBatch']
                by_name={field['name']:field for field in imported_fields}
                dropdown=by_name['Imported field']
                assert dropdown['_id']!='import-field' and dropdown['alwaysOnCard'] is True
                assert dropdown['settings']['dropdownItems']==[dict(_id='keep-option',name='Choice')]
                assert imported_card['customFields']==[
                    dict(_id=dropdown['_id'],value=['keep-option']),
                    dict(_id=by_name['Empty field']['_id'],value=None)],imported_card['customFields']
                print('PASS: board import remaps field definitions, preserves dropdown choices and stores mapped card values')
                print('PASS: board import remaps and deduplicates card participant arrays')
                imported_comment,=imported_rows('card_comments')
                imported_check,=imported_rows('checklists')
                imported_item,=imported_rows('checklistItems')
                assert imported_comment['cardId']==imported_check['cardId']==imported_item['cardId']==imported_card['_id']
                assert imported_item['checklistId']==imported_check['_id'] and imported_item['isFinished'] is True
                assert isinstance(imported_check['dueAt'],DateMs)
                assert imported_comment['text']=='Imported comment' and imported_comment['userId']=='import-local-author'
                imported_members={row['userId']:row for row in client.find('boards',imported_id)[0]['members']}
                assert imported_members['u']['isAdmin'] is True
                assert imported_members['import-local-author']['isActive'] is False
                assert imported_members['import-local-author']['isAdmin'] is False
                print('PASS: board import maps authors to existing local users without granting board access')
                imported_attachment,=client.command({'find':'attachments','filter':{'meta.boardId':imported_id}})['cursor']['firstBatch']
                assert imported_attachment['meta']['cardId']==imported_card['_id']
                assert imported_card['coverId']==imported_attachment['_id']
                status,_,raw_bytes=request('GET','/api/attachment/download/'+imported_attachment['_id']+'?raw=1',token=token)
                assert status==200 and raw_bytes==attachment_contents,(status,raw_bytes)
                status,_,body=request('GET','/api/attachment/download/'+imported_attachment['_id'],token=token)
                assert status==200 and base64.b64decode(json.loads(body)['base64Data'])==attachment_contents
                print('PASS: shared board import preserves attachment bytes and rolls back staged files on failure')
                assert request('DELETE','/api/boards/'+imported_id,token=token)[0]==200
                print('PASS: shared board import remaps structure and workflows and rejects dangling workflow references')
                for lists,lanes in [
                    ([dict(_id='first',title='First',swimlaneId='second-lane')],
                     [dict(_id='first-lane',title='First lane'),dict(_id='second-lane',title='Second lane')]),
                    ([],[]),
                ]:
                    legacy=dict(title='Legacy placements',lists=lists,swimlanes=lanes,
                        cards=[dict(_id='old-card',title='Recover me',listId='dangling-list',swimlaneId='dangling-lane',coverId='missing-file')],
                        attachments=[dict(_id='old-file',cardId='old-card',name='Legacy file',
                                          file=base64.b64encode(attachment_contents).decode())])
                    status,_,body=request('POST',import_path,dict(board=legacy),token)
                    assert status==200,(status,body)
                    imported_id=json.loads(body)['_id']
                    restored,=imported_rows('cards')
                    restored_list,=imported_rows('lists')
                    restored_lane=client.find('swimlanes',restored['swimlaneId'])[0]
                    assert not restored.get('coverId')
                    assert restored['listId']==restored_list['_id']
                    assert restored_list['title']==('First' if lists else 'Default')
                    assert restored_lane['title']==('Second lane' if lanes else 'Default')
                    restored_file,=client.command({'find':'attachments','filter':{'meta.boardId':imported_id}})['cursor']['firstBatch']
                    for key in ['listId','swimlaneId']:
                        assert restored_file['meta'][key]==restored[key]
                    assert request('DELETE','/api/boards/'+imported_id,token=token)[0]==200
                print('PASS: legacy board import assigns cards and attachments to usable fallback lists and swimlanes')
                presentation=dict(title='List and swimlane display',lists=[
                    dict(_id='valid-list',title='Wide list',color='#336699',width=486,archived=True,collapsed=True),
                    dict(_id='invalid-list',title='Default width',color='invalid color',width=2000,collapsed=False),
                    dict(_id='legacy-list',title='Legacy collapse'),
                ],swimlanes=[
                    dict(_id='valid-lane',title='Colored lane',color='green',archived=True),
                    dict(_id='invalid-lane',title='Default color',color=['green']),
                ])
                presentation['cards']=[
                    dict(_id='palette-card',title='Green card',sort=100,cardNumber=47,listId='invalid-list',swimlaneId='invalid-lane',color='green'),
                    dict(_id='hex-card',title='Hex card',sort=200,cardNumber=47,listId='invalid-list',swimlaneId='invalid-lane',color='#123abc'),
                    dict(_id='unknown-card',title='Uncolored card',parentId='palette-card',listId='invalid-list',swimlaneId='invalid-lane',color='unknown'),
                ]
                presentation['cards'][0]['cardDependencies']=[
                    dict(cardId='hex-card',type='blocks',color='#123ABC',icon='code-fork'),
                    'unknown-card','unknown-card','foreign-card',
                ]
                presentation['cards'][0]['attachedCardIds']=[
                    'hex-card','foreign-card','hex-card','palette-card','unknown-card']
                presentation['cards'][1]['cardDependencies']=[dict(cardId='palette-card',color='red',icon='unlisted-icon')]
                status,_,body=request('POST',import_path,dict(board=presentation),token)
                assert status==200,(status,body)
                imported_id=json.loads(body)['_id']
                restored_lists={row['title']:row for row in imported_rows('lists')}
                restored_lanes={row['title']:row for row in imported_rows('swimlanes')}
                wide=restored_lists['Wide list']
                assert wide['width']==486 and wide['color']=='#336699' and wide['archived'] is True
                assert restored_lists['Default width']['width']==272 and not restored_lists['Default width'].get('color')
                assert wide['collapsed'] is True
                assert restored_lists['Default width']['collapsed'] is False
                assert restored_lists['Legacy collapse'].get('collapsed') is None
                colored=restored_lanes['Colored lane']
                assert colored['color']=='green' and colored['archived'] is True
                assert not restored_lanes['Default color'].get('color')
                restored_cards={row['title']:row for row in imported_rows('cards')}
                assert restored_cards['Green card']['color']=='green'
                assert restored_cards['Hex card']['color']=='#123abc'
                assert not restored_cards['Uncolored card'].get('color')
                green,hexa,uncolored=[restored_cards[title] for title in ['Green card','Hex card','Uncolored card']]
                assert green['attachedCardIds']==[hexa['_id'],uncolored['_id']]
                assert not hexa.get('attachedCardIds')
                print('PASS: card attachments retain remapped order and discard duplicate, self and foreign targets')
                assert green['cardDependencies']==[
                    dict(cardId=hexa['_id'],type='blocks',color='#123abc',icon='code-fork'),
                    dict(cardId=uncolored['_id'],type='related-to',color='#eb144c',icon='link'),
                ]
                assert hexa['cardDependencies']==[dict(cardId=green['_id'],type='related-to',color='#eb144c',icon='link')]
                print('PASS: imported card dependencies remap typed and legacy links and omit foreign targets')
                assert [restored_cards[title]['cardNumber'] for title in
                        ['Green card','Hex card','Uncolored card']]==[47,1,2]
                status,_,body=request('POST','/api/boards/'+imported_id+'/lists/'+restored_lists['Default width']['_id']+'/cards',
                    dict(title='Created after import',swimlaneId=restored_lanes['Default color']['_id']),token)
                assert status==200,(status,body)
                created_after=client.find('cards',json.loads(body)['_id'])[0]
                assert created_after['cardNumber']==48
                print('PASS: board import preserves unique card numbers and normal creation continues the sequence')
                client.command({'update':'boards','updates':[
                    {'q':{'_id':imported_id},'u':{'$set':{'permission':'public'}}}]})
                status,headers,body=request('GET','/board?id='+imported_id+'&view=all')
                assert status==200 and 'Set-Cookie' not in headers
                assert re.search(rb'bgcolor="#3cb500"><form [^<]+(?:<input [^>]+>)*<input type="submit" value="Green card"></form></p>',body)
                assert re.search(rb'bgcolor="#123abc"><form [^<]+(?:<input [^>]+>)*<input type="submit" value="Hex card"></form></p>',body)
                assert b'value="Uncolored card"></form></p>' in body
                assert b'<li>Uncolored card</li>' not in body
                status,headers,body=request('GET','/board?id='+imported_id+'&view=all&subtasks='+green['_id'])
                assert status==200 and 'Set-Cookie' not in headers and b'<li>Uncolored card</li>' in body
                print('PASS: cookie-free board HTML reveals a card’s same-board subtasks on request')
                assert body.index(b'value="Green card"')<body.index(b'value="Hex card"')
                hex_path='/api/boards/'+imported_id+'/lists/'+hexa['listId']+'/cards/'+hexa['_id']
                assert update_resource(hex_path, dict(sort=0), token)[0]==200
                for _ in range(2):
                    status,headers,body=request('GET','/board?id='+imported_id+'&view=all')
                    assert status==200 and 'Set-Cookie' not in headers
                    assert body.index(b'value="Hex card"')<body.index(b'value="Green card"')
                print('PASS: cookie-free board HTML renders REST sort zero ahead of the prior first card')
                assert request('DELETE','/api/boards/'+imported_id,token=token)[0]==200
                print('PASS: board import preserves list width, card/list/swimlane colors and archived state')
                integrations='/api/boards/b/integrations'
                assert request('POST',integrations,{'url':'https://1.1.1.1/hook'})[0]==401
                for invalid_url in ('file:///tmp/hook','https://localhost/','https://127.0.0.1/',
                                    'https://[::1]/','https://169.254.169.254/',
                                    'https://[::ffff:127.0.0.1]/','https://example.invalid/'):
                    status,_,body=request('POST',integrations,{'url':invalid_url},token)
                    assert status==400 and json.loads(body)['error']=='invalid-webhook-url',(status,body)
                status,_,body=request('POST',integrations,{'url':'https://1.1.1.1/hook'},token)
                assert status==200,(status,body)
                new_integration=json.loads(body)['_id']
                stored,=client.find('integrations',new_integration)
                assert stored['boardId']=='b' and stored['userId']=='u' and stored['enabled'] is True
                assert stored['activities']==['all'] and stored['type']=='outgoing-webhooks'
                assert isinstance(stored['createdAt'],DateMs) and isinstance(stored['modifiedAt'],DateMs)
                new_path=integrations+'/'+new_integration
                assert request('PUT',new_path,{'url':'https://[::1]/','title':'invalid'},token)[0]==400
                assert client.find('integrations',new_integration)==[stored]
                destination='https://[2606:4700:4700::1111]/new'
                assert request('PUT',new_path,{'url':destination},token)[0]==200
                assert client.find('integrations',new_integration)==[dict(stored,url=destination)]
                assert request('DELETE',new_path,token=token)[0]==200
                print('PASS: integration creation and destination edits validate public IPv4 and IPv6 and retain typed defaults')
                client.command({'insert':'integrations','documents':[dict(_id='fixture-webhook',boardId='b',
                    userId='u',url='https://example.invalid/hook',token='fixture-secret',enabled=True,createdAt=now)]})
                integration_path='/api/boards/b/integrations/fixture-webhook'
                status,_,body=request('GET',integration_path,token=token)
                assert status==200,(status,body)
                integration=json.loads(body)
                assert integration['_id']=='fixture-webhook' and 'token' not in integration
                assert json.loads(request('GET','/api/boards/b/integrations',token=token)[2])==[integration]
                before_integration=client.find('integrations','fixture-webhook')[0]
                settings=dict(title='Updated webhook',enabled=False,activities=[])
                status,_,body=request('PUT',integration_path,settings,token)
                assert status==200 and json.loads(body)==dict(_id='fixture-webhook')
                updated=client.find('integrations','fixture-webhook')[0]
                assert updated==dict(before_integration,**settings)
                status,_,body=request('PUT',integration_path,dict(title='Invalid',activities=[False]),token)
                assert status==400 and client.find('integrations','fixture-webhook')[0]==updated
                assert request('PUT',integration_path,{},token)[0]==200
                assert client.find('integrations','fixture-webhook')[0]==updated
                print('PASS: shared integration metadata updates preserve credentials and reject invalid edits atomically')
                assert request('DELETE',integration_path)[0]==401
                status,_,body=request('DELETE','/api/boards/b/integrations/missing',token=token)
                assert status==404 and json.loads(body)==dict(error='Integration not found')
                client.command({'insert':'integrations','documents':[dict(_id='remove-webhook',boardId='b')]})
                delete_integration='/api/boards/b/integrations/remove-webhook'
                status,_,body=request('DELETE',delete_integration,token=token)
                assert status==200 and json.loads(body)==dict(_id='remove-webhook')
                assert request('GET',delete_integration,token=token)[0]==404
                assert client.find('integrations','fixture-webhook') and not client.find('integrations','remove-webhook')
                print('PASS: shared REST integration reads redact tokens and scoped deletion leaves siblings intact')
                assert request('PUT',integration_path,dict(enabled=True),token)[0]==200
                status,_,body=request('POST','/api/boards/b/copy',dict(title='Rule copy'),token)
                assert status==200,(status,body)
                copy_id=json.loads(body)
                def copied_rows(collection):
                    return client.command({'find':collection,'filter':dict(boardId=copy_id)})['cursor']['firstBatch']
                copied_rule,=copied_rows('rules')
                copied_hook,=copied_rows('integrations')
                assert copied_hook['url']=='https://example.invalid/hook' and copied_hook['createdAt']==now
                assert {r['_id'] for r in copied_rows('triggers')}=={copied_rule['triggerId'],*copied_rule['extraTriggerIds']}
                assert {r['_id'] for r in copied_rows('actions')}=={copied_rule['actionId'],*copied_rule['extraActionIds']}
                assert copied_rule['triggerId']!='trigger-b' and copied_rule['actionId']!='action-b'
                assert request('DELETE','/api/boards/'+copy_id,token=token)[0]==200
                for collection in ['rules','triggers','actions','integrations']:
                    assert copied_rows(collection)==[], collection
                assert client.find('rules','rule-b') and client.find('integrations','fixture-webhook')
                print('PASS: shared board copy remaps workflow identities and preserves typed webhook fields')
                rules_path='/api/boards/b/rules'
                assert request('GET',rules_path)[0]==401
                status,_,body=request('GET',rules_path,token=token)
                assert status==200,(status,body)
                rule,=json.loads(body)
                assert rule['_id']=='rule-b' and rule['trigger']=={'activityType':'createCard'}
                assert rule['action']=={'actionType':'moveCardToTop'}
                assert len(rule['extraTriggers'])==2 and len(rule['extraActions'])==1
                status,_,body=request('GET',rules_path+'/rule-b',token=token)
                assert status==200 and json.loads(body)==rule
                assert request('GET',rules_path+'/rule-other',token=token)[0]==404
                invalid_rule=dict(title='Bad rule',trigger=dict(activityType='createCard'),action={})
                assert request('POST',rules_path,invalid_rule,token)[0]==400
                good_rule=dict(title='Created rule',trigger=dict(activityType='createCard',boardId='other'),
                               action=dict(actionType='moveCardToTop'))
                status,_,body=request('POST',rules_path,good_rule,token)
                assert status==200,(status,body)
                ids=json.loads(body)
                saved,=client.find('rules',ids['_id'])
                trigger,=client.find('triggers',ids['triggerId'])
                action,=client.find('actions',ids['actionId'])
                assert saved['title']=='Created rule' and saved['triggerId']==trigger['_id'] and saved['actionId']==action['_id']
                assert trigger['boardId']=='b' and action['boardId']=='b'
                assert trigger['listName']==trigger['userId']==trigger['swimlaneName']==trigger['cardTitle']=='*'
                print('PASS: shared REST rule creation saves typed linked parts and defaults missing trigger fields')
                client.command({'update':'rules','updates':[dict(q={'_id':'rule-other'},
                    u={'$set':{'extraActionIds':[ids['actionId']]}})]})
                edit_path=rules_path+'/'+ids['_id']
                assert request('PUT',edit_path,dict(title='Must not persist',action={}),token)[0]==400
                assert client.find('rules',ids['_id'])[0]==saved
                status,_,body=request('PUT',edit_path,dict(title='Changed rule',enabled=False,
                    action=dict(actionType='moveCardToBottom')),token)
                assert status==200,(status,body)
                changed,=client.find('rules',ids['_id'])
                assert changed['title']=='Changed rule' and changed['enabled'] is False
                assert changed['actionId']!=ids['actionId'] and changed['triggerId']==ids['triggerId']
                assert client.find('actions',changed['actionId'])[0]['actionType']=='moveCardToBottom'
                assert client.find('actions',ids['actionId'])[0]==action
                print('PASS: shared REST rule edit copies a reused part and preserves the original')
                client.command({'update':'rules','updates':[dict(q={'_id':ids['_id']},
                    u={'$set':{'extraActionIds':[ids['actionId']]}})]})
                assert request('DELETE',rules_path+'/rule-other',token=token)[0]==404
                assert request('DELETE',edit_path,token=token)[0]==200
                assert request('DELETE',edit_path,token=token)[0]==404
                assert not client.find('rules',ids['_id'])
                assert not client.find('triggers',ids['triggerId'])
                assert not client.find('actions',changed['actionId'])
                assert client.find('actions',ids['actionId'])[0]==action
                print('PASS: shared REST rule deletion removes unused parts and retains parts used by another rule')
                exported_user,=exported['users']
                assert exported_user=={'_id':'u','username':'user','profile':{}},exported_user
                assert all(key not in exported_user for key in ('services','emails','loginTokens'))

                client.command({'insert':'settings','documents':[dict(_id='export-settings',disableAllExport=True)]})
                status,_,body=request('GET',export_path,token=token)
                assert status==403 and 'users' not in json.loads(body),(status,body)
                client.command({'update':'settings','updates':[dict(q={'_id':'export-settings'},
                    u={'$set':{'anonymizeExportUsers':True}})]})
                status,_,body=request('GET',export_path,token=token)
                assert status==403 and 'users' not in json.loads(body),(status,body)
                status,_,body=request('GET',export_path+'Zip',token=token)
                assert status==403 and not zipfile.is_zipfile(io.BytesIO(body)),(status,body)
                for delimiter in (',','\t'):
                    status,_,body=request('GET',export_path+'/csv?'+urlencode(dict(delimiter=delimiter)),token=token)
                    assert status==403 and 'error' in json.loads(body),(status,body[:150])
                for chart in ('burnup','burndown'):
                    assert request('GET','/api/boards/b/charts/'+chart+'/exportExcel',token=token)[0]==403
                status,_,body=request('GET',export_path+'?download=1',token=token)
                assert status==403 and 'users' not in json.loads(body),(status,body)
                client.command({'delete':'settings','deletes':[dict(q={'_id':'export-settings'},limit=1)]})
                print('PASS: REST whole-board export uses typed data and honors the shared export guard')
                client.command({'insert':'settings','documents':[dict(_id='export-settings',anonymizeExportUsers=True)]})
                original_card=client.find('cards',card['_id'])[0]
                client.command({'update':'cards','updates':[dict(q={'_id':card['_id']},
                    u={'$set':{'title':'Scoped @user','dueAt':DateMs(1780876800000),'scrum':{'acceptanceCriteria':'Review @user','sprintId':'export-gitlab-sprint'}}})]})
                try:
                    client.command({'insert':'customFields','documents':[dict(_id='export-person-field',
                        name='Jira assignee',type='text',boardIds=['b'])]})
                    client.command({'insert':'cards','documents':[dict(_id='export-subtask',title='Child @user',
                        boardId='b',listId='l',swimlaneId='s',parentId=card['_id'],
                        customFields=[dict(_id='export-person-field',value='remote-person')])]})
                    client.command({'insert':'card_comments','documents':[dict(_id='export-subtask-comment',
                        boardId='b',cardId='export-subtask',userId='u',text='Child comment @user')]})
                    status,_,body=request('GET',export_path+'?attachments=false',token=token)
                    assert status==200,(status,body)
                    comment=next(row for row in json.loads(body)['comments'] if row['_id']=='export-subtask-comment')
                    assert comment['text']=='Child comment @user1' and comment['userId']=='u',comment
                    assert client.find('card_comments','export-subtask-comment')[0]['text']=='Child comment @user'
                    scoped_url=export_path+'?'+urlencode(dict(cardId=card['_id'],fields='title,people,scrum,subtasks,custom-fields',attachments='false'))
                    status,_,body=request('GET',scoped_url,token=token)
                    assert status==200,(status,body)
                    scoped=json.loads(body)
                    exported_card,=scoped['cards']
                    assert exported_card['_id']==card['_id'] and exported_card['title']=='Scoped @user1',scoped
                    assert exported_card['scrum']['acceptanceCriteria']=='Review @user1',scoped
                    subtask,=scoped['subtaskItems']
                    assert subtask['title']=='Child @user1' and subtask['parentId']==card['_id'],subtask
                    assert not subtask.get('customFields'),subtask
                    assert client.find('cards','export-subtask')[0]['customFields'][0]['value']=='remote-person'
                    assert {row['username'] for row in scoped['users']}=={'user1'},scoped
                    status,_,body=request('GET',scoped_url.replace('/export?', '/exportZip?'),token=token)
                    assert status==200,status
                    with zipfile.ZipFile(io.BytesIO(body)) as archive:
                        archived=json.loads(archive.read('wekan.json'))
                    assert archived['cards'][0]['title']=='Scoped @user1',archived
                    assert archived['cards'][0]['scrum']['acceptanceCriteria']=='Review @user1',archived
                    status,_,body=request('GET',export_path+'/trellozip?attachments=false',token=token)
                    assert status==200,status
                    with zipfile.ZipFile(io.BytesIO(body)) as archive:
                        trello=archive.read('board.json')
                    assert b'Scoped @user1' in trello and not re.search(rb'Scoped @user(?![0-9])',trello),trello
                    for delimiter,media_type in [(',', 'text/csv'), ('\t', 'text/tsv')]:
                        status,headers,body=request('GET',export_path+'/csv?'+urlencode(dict(delimiter=delimiter)),token=token)
                        assert status==200 and headers['Content-Type'].startswith(media_type),(status,headers)
                        assert b'Scoped @user1' in body and not re.search(rb'Scoped @user(?![0-9])',body),body
                    status,headers,body=request('GET',export_path+'/markdown',token=token)
                    assert status==200 and headers['Content-Type'].startswith('text/markdown'),(status,headers)
                    assert b'Scoped @user1' in body and not re.search(rb'Scoped @user(?![0-9])',body),body
                    status,headers,body=request('GET',export_path+'Excel',token=token)
                    assert status==200 and '.xlsx' in headers['Content-Disposition'],(status,headers)
                    with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                        workbook_xml=b''.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                    assert b'Scoped @user1' in workbook_xml and not re.search(rb'Scoped @user(?![0-9])',workbook_xml)
                    status,headers,body=request('GET',export_path+'/vikunja?download=1',token=token)
                    assert status==200 and 'vikunja.zip' in headers['Content-Disposition'],(status,headers)
                    with zipfile.ZipFile(io.BytesIO(body)) as archive:
                        projects=json.loads(archive.read('data.json'))
                    tasks=[task for project in projects for task in project['tasks']]
                    main=next(task for task in tasks if task['title']=='Scoped @user1')
                    child=next(task for task in tasks if task['title']=='Child @user1')
                    assert main['created_by']['username']=='user1',main
                    assert [person['username'] for person in main['assignees']]==['user1'],main
                    assert child['comments'][0]['author']['username']=='user1',child
                    assert 'Child comment @user1' in child['comments'][0]['comment'],child
                    for bulk_format, extension in [('wekan','json'),('csv','csv'),('jira','json'),
                                                   ('planner','xlsx'),('wrike','xlsx'),('vikunja','zip')]:
                        status,_,body=request('GET','/api/export-all-boards/'+bulk_format+'?boardIds=b&attachments=false',token=token)
                        assert status==200,(bulk_format,status,body[:200])
                        with zipfile.ZipFile(io.BytesIO(body)) as archive:
                            assert archive.namelist()==['board.'+extension],archive.namelist()
                            exported_data=archive.read('board.'+extension)
                        if extension in ('xlsx','zip'):
                            with zipfile.ZipFile(io.BytesIO(exported_data)) as archive:
                                exported_data=b' '.join(archive.read(name) for name in archive.namelist()
                                                        if name.endswith(('.xml','.json')))
                        assert b'Scoped @user1' in exported_data and not re.search(rb'Scoped @user(?![0-9])',exported_data),bulk_format
                    status,_,body=request('GET','/api/export-all-boards/excel?boardIds=b',token=token)
                    assert status==200,(status,body[:200])
                    with zipfile.ZipFile(io.BytesIO(body)) as archive:
                        exported_data=b' '.join(archive.read(name) for name in archive.namelist() if name.endswith('.xml'))
                    assert b'Scoped @user1' in exported_data and not re.search(rb'Scoped @user(?![0-9])',exported_data)
                    for chart in ('burnup','burndown'):
                        chart_path='/api/boards/b/charts/'+chart
                        status,headers,body=request('GET',chart_path+'/exportExcel',token=token)
                        assert status==200 and chart+'.xlsx' in headers['Content-Disposition'],(status,headers)
                        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                            xml=b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                        assert b'Scoped @user' not in xml
                        status,headers,body=request('GET',chart_path+'/exportPDF',token=token)
                        assert status==200 and chart+'.pdf' in headers['Content-Disposition'] and body.startswith(b'%PDF')
                    assert update_resource(card_path, dict(spentTime=2.5), token)[0]==200
                    client.command({'update':'cards','updates':[dict(q={'_id':card['_id']},
                        u={'$set':{'spentTime':2.5,'assignees':['u']}})]})
                    try:
                        time_path='/api/boards/b/charts/time'
                        status,headers,body=request('GET',time_path+'/exportExcel',token=token)
                        assert status==200 and 'time.xlsx' in headers['Content-Disposition'],(status,headers)
                        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                            xml=b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                        assert re.search(rb'Scoped @user[0-9]+',xml)
                        assert len(re.findall(rb'>user[0-9]+<',xml))>=2
                        assert any(float(value)==2.5 for value in re.findall(rb'<v>([-+0-9.Ee]+)</v>',xml))
                        assert not re.search(rb'Scoped @user(?![0-9])|>user<',xml)
                        status,headers,body=request('GET',time_path+'/exportPDF',token=token)
                        assert status==200 and 'time.pdf' in headers['Content-Disposition'] and body.startswith(b'%PDF')
                    finally:
                        update={'$set':{'spentTime':original_card['spentTime']}} if 'spentTime' in original_card else {'$unset':{'spentTime':''}}
                        if 'assignees' in original_card: update.setdefault('$set',{})['assignees']=original_card['assignees']
                        else: update.setdefault('$unset',{})['assignees']=''
                        client.command({'update':'cards','updates':[dict(q={'_id':card['_id']},u=update)]})
                    report_sprint='export-report-sprint'
                    report_day='export-report-daily'
                    snapshot=dict(at=DateMs(1780876800000),unit='points',cards=[])
                    client.command({'insert':'scrumSprints','documents':[dict(_id=report_sprint,boardId='b',
                        name='Report @user',state='closed',startSnapshot=snapshot,closeSnapshot=snapshot)]})
                    client.command({'insert':'scrumDailySnapshots','documents':[dict(_id=report_day,boardId='b',
                        sprintId=report_sprint,day='2026-06-08',startedAt=snapshot['at'],capturedAt=snapshot['at'],snapshot=snapshot)]})
                    try:
                        for chart in ('scrumSprint','scrumVelocity','scrumDaily'):
                            path='/api/boards/b/charts/'+chart
                            query='?sprintId='+report_sprint
                            status,_,body=request('GET',path+'/exportExcel'+query,token=token)
                            assert status==200,(chart,status,body[:300])
                            with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                                xml=b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                            assert re.search(rb'Report @user[0-9]+',xml) and not re.search(rb'Report @user(?![0-9])',xml),chart
                            status,_,body=request('GET',path+'/exportPDF'+query,token=token)
                            assert status==200 and body.startswith(b'%PDF'),(chart,status)
                    finally:
                        client.command({'delete':'scrumDailySnapshots','deletes':[dict(q={'_id':report_day},limit=1)]})
                        client.command({'delete':'scrumSprints','deletes':[dict(q={'_id':report_sprint},limit=1)]})
                    original_board=client.find('boards','b')[0]
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'title':'Workflow @user'}})]})
                    try:
                        status,_,body=request('GET',export_path+'/wrikeworkflow',token=token)
                        assert status==200 and json.loads(body)['data'][0]['name']=='Workflow @user1',(status,body)
                        status,headers,body=request('GET',export_path+'/wrike?download=1',token=token)
                        assert status==200 and 'wrike.xlsx' in headers['Content-Disposition'],(status,headers)
                        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                            xml=b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                        assert b'Scoped @user1' in xml and b'Workflow @user1' in xml and not re.search(rb'(?:Scoped|Workflow) @user(?![0-9])',xml)
                    finally:
                        client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'title':original_board['title']}})]})
                    for workbook_format in ('planner','teamwork','businessmap','monday'):
                        status,headers,body=request('GET',export_path+'/'+workbook_format+'?download=1',token=token)
                        assert status==200 and workbook_format+'.xlsx' in headers['Content-Disposition'],(status,headers)
                        with zipfile.ZipFile(io.BytesIO(body)) as workbook:
                            xml=b' '.join(workbook.read(name) for name in workbook.namelist() if name.endswith('.xml'))
                        assert b'Scoped @user1' in xml and not re.search(rb'Scoped @user(?![0-9])',xml),workbook_format
                    status,headers,body=request('GET',export_path+'PDF',token=token)
                    assert status==200 and headers['Content-Type']=='application/pdf',(status,headers)
                    assert body.startswith(b'%PDF-'),body[:300]
                    pdf_text=subprocess.check_output(['pdftotext','-','-'],input=body) if shutil.which('pdftotext') else None
                    if pdf_text is not None:
                        assert b'Scoped @user1' in pdf_text and not re.search(rb'Scoped @user(?![0-9])',pdf_text),pdf_text
                    client.command({'insert':'scrumSprints','documents':[dict(_id='export-gitlab-sprint',boardId='b',
                        name='Sprint @user',goal='Plan @user',state='planned',
                        plannedStart=DateMs(1780876800000),plannedEnd=DateMs(1781481600000))]})
                    status,_,body=request('GET',export_path+'/gitlab',token=token)
                    assert status==200 and b'Scoped @user1' in body and b'Plan @user1' in body,(status,body)
                    for planning_format, expected in [('jira', b'Plan @user1'), ('taiga', b'Sprint @user1')]:
                        status,_,body=request('GET',export_path+'/'+planning_format,token=token)
                        assert status==200 and b'Scoped @user1' in body and expected in body,(planning_format,status,body)
                        assert not re.search(rb'(?:Sprint|Plan|Scoped) @user(?![0-9])',body),body
                        status,_,body=request('GET',export_path+'/'+planning_format+'?fields=title',token=token)
                        assert status==200 and b'Sprint @user' not in body and b'Plan @user' not in body,(planning_format,status,body)
                    for format_name,extension in [('opml','opml'),('leo','leo'),('orgmode','org'),('obsidian','md'),
                                                  ('todotxt','txt'),('taskwarrior','json'),('todoist','csv'),
                                                  ('nullboard','nbx'),('kanri','json'),('kanboard','json'),('trello','json'),('deck','json'),('focalboard','boardarchive'),
                                                  ('github','json'),('gitea','json'),('forgejo','json'),
                                                  ('asana','json'),('zenkit','json'),('linear','csv'),('quire','csv'),
                                                  ('pivotal','csv'),('redmine','csv'),('clickup','csv'),('ticktick','csv'),
                                                  ('tasksorg','json'),('openproject','json'),('superproductivity','json'),
                                                  ('meistertask','csv'),('notion','csv'),('mslists','csv'),('azuredevops','csv')]:
                        status,headers,body=request('GET',export_path+'/'+format_name,token=token)
                        assert status==200 and f'board.{extension}' in headers['Content-Disposition'],(status,headers)
                        assert b'Scoped @user1' in body and not re.search(rb'Scoped @user(?![0-9])',body),body
                    status,headers,body=request('GET',export_path.replace('/export','/calendar.ics'),token=token)
                    assert status==200 and headers['Content-Type'].startswith('text/calendar'),(status,headers)
                    assert b'SUMMARY:Scoped @user1 (due)' in body,body
                    assert client.find('cards',card['_id'])[0]['title']=='Scoped @user'
                finally:
                    client.command({'delete':'settings','deletes':[dict(q={'_id':'export-settings'},limit=1)]})
                    client.command({'delete':'card_comments','deletes':[dict(q={'_id':'export-subtask-comment'},limit=1)]})
                    client.command({'delete':'scrumSprints','deletes':[dict(q={'_id':'export-gitlab-sprint'},limit=1)]})
                    client.command({'delete':'cards','deletes':[dict(q={'_id':'export-subtask'},limit=1)]})
                    client.command({'delete':'customFields','deletes':[dict(q={'_id':'export-person-field'},limit=1)]})
                    changes={'$set':{'title':original_card['title']}}
                    if 'scrum' in original_card:changes['$set']['scrum']=original_card['scrum']
                    else:changes['$unset']={'scrum':''}
                    if 'dueAt' in original_card:changes['$set']['dueAt']=original_card['dueAt']
                    else:changes.setdefault('$unset',{})['dueAt']=''
                    client.command({'update':'cards','updates':[dict(q={'_id':card['_id']},u=changes)]})
                print('PASS: scoped and field-filtered JSON anonymizes card and Scrum prose without changing stored data')

                create_card_path='/api/boards/b/lists/l/cards'
                status,_,body=request('POST',create_card_path,dict(linkedId=card['_id'],swimlaneId='s'),token)
                assert status==200,(status,body)
                linked_id=json.loads(body)['_id']
                linked,=client.find('cards',linked_id)
                assert linked['type']=='cardType-linkedCard' and linked['linkedId']==card['_id']
                assert linked['title']==card['title'] and linked['userId']=='u'
                activities=client.command({'find':'activities','filter':dict(cardId=linked_id,activityType='createCard')})
                assert len(activities['cursor']['firstBatch'])==1
                assert request('POST',create_card_path,dict(linkedId=linked_id,swimlaneId='s'),token)[0]==400
                assert request('DELETE',create_card_path+'/'+linked_id,token=token)[0]==200
                card=client.find('cards',card['_id'])[0]
                print('PASS: linked REST cards store a reference, emit one creation activity, and refuse link chains')

                bulk_path='/api/boards/b/lists/l/cards/bulk'
                client.command({'create':'eventlog'})
                client.command({'insert':'boards','documents':[dict(_id='parent-private-board',title='Private parent board',
                    slug='private-parent-board',permission='private',members=[])]})
                client.command({'insert':'cards','documents':[dict(_id='parent-private-card',boardId='parent-private-board',
                    title='Private parent title',archived=False)]})
                for expected in (1,2):
                    status,_,body=request('POST',bulk_path,dict(swimlaneId='s',
                        cards=[dict(title='Rejected child',parentId='parent-private-card')]),token)
                    assert (status,json.loads(body))==(200,[dict(index=0,error='Forbidden')]),(status,body)
                    event,=client.command({'find':'eventlog','filter':dict(bleed='ParentBleed')})['cursor']['firstBatch']
                    assert event['count']==expected and isinstance(event['at'],DateMs) and isinstance(event['firstAt'],DateMs)
                    if expected==1:first_seen=event['firstAt']
                    else:assert event['firstAt']==first_seen
                    assert 'parent-private-card' not in str(event) and 'parent-private-board' not in str(event)
                print('PASS: shared parent denials fold into one typed event without private identifiers')
                client.command({'insert':'cards','documents':[dict(_id='private-link-child',boardId='b',listId='l',
                    swimlaneId='s',title='Child with private parent',parentId='parent-private-card',archived=False)]})
                child_path=create_card_path+'/private-link-child'
                status,_,body=request('GET',child_path,token=token)
                assert status==200 and 'parentId' not in json.loads(body)
                assert request('DELETE',child_path,token=token)[0]==200
                print('PASS: REST card reads omit a parent on an inaccessible board')
                status,_,body=request('POST',bulk_path,dict(swimlaneId='s',cards=[
                    dict(title='Child',parentId=card['_id'],members=['u']),
                    dict(title='Invalid placement',swimlaneId='missing'),
                    dict(title='Unassigned',assignees=None),
                ]),token)
                assert status==200,(status,body)
                created=json.loads(body)
                assert created[1]==dict(index=1,error='swimlaneId does not belong to this board.'),created
                child,unassigned=[client.find('cards',created[i]['_id'])[0] for i in (0,2)]
                assert child['parentId']==card['_id'] and child['members']==['u']
                assert unassigned['members']==[] and unassigned['assignees']==[]
                assert [child['cardNumber'],unassigned['cardNumber']]==[card['cardNumber']+1,card['cardNumber']+2]
                delete_path='/api/boards/b/cards/bulk'
                ids=[child['_id'],unassigned['_id']]
                assert request('DELETE',delete_path,dict(cardIds=[ids[0],None]),token)[0]==400
                assert client.find('cards',ids[0])
                status,_,body=request('DELETE',delete_path,dict(cardIds=[ids[0],'missing',ids[1],ids[0]]),token)
                assert (status,json.loads(body))==(200,dict(deleted=ids,notFound=['missing',ids[0]])),(status,body)
                for card_id in ids:
                    assert not client.find('cards',card_id)
                    activity,=client.command({'find':'activities','filter':dict(cardId=card_id,activityType='deleteCard')})['cursor']['firstBatch']
                    assert activity['userId']=='u' and activity['boardId']=='b'
                print('PASS: shared REST bulk deletion reports missing entries and writes one activity per card')
                print('PASS: shared REST bulk creation saves valid entries, assignment arrays and distinct card numbers')

                check_shared_checklists(request,client,token,card)
                login_response=request('POST','/sign-in',urlencode(dict(username='user',password='test-password')))
                assert 'Set-Cookie' not in login_response[1]
                web_session=signed_in(login_response)
                web_navigation=urlencode(dict(nav_view='1',sessionId=web_session,lang='en'))
                webhook_page='/board/webhooks?id=b&lang=en&sessionId='+web_session
                assert request('GET','/board/webhooks?id=b')[0]==401
                status,head,body=request('GET',webhook_page)
                assert status==200 and 'Set-Cookie' not in head and 'no-store' in head['Cache-Control']
                assert b'Outgoing Webhooks' in body and b'fixture-secret' not in body
                assert b'/board/webhooks?id=b' in request('POST','/board?id=b',web_navigation)[2]
                hook_members=client.find('boards','b')[0]['members']
                def set_webhook_members(members):
                    assert client.command({'update':'boards','updates':[
                        {'q':{'_id':'b'},'u':{'$set':{'members':members}}}
                    ]})['n']==1
                set_webhook_members([dict(member,isAdmin=False) if member['userId']=='u' else member
                                     for member in hook_members])
                try:
                    assert request('GET',webhook_page)[0]==403
                    assert b'/board/webhooks?id=b' not in request('POST','/board?id=b',web_navigation)[2]
                finally:
                    set_webhook_members(hook_members)
                assert request('PUT',integration_path,dict(title='Refreshed <name>',enabled=False),token)[0]==200
                body=request('GET',webhook_page)[2]
                assert b'Refreshed &lt;name&gt;' in body and b'Refreshed <name>' not in body
                assert request('DELETE',integration_path,token=token)[0]==200
                assert b'Refreshed' not in request('GET',webhook_page)[2]
                print('PASS: cookie-free board webhook settings reflect REST changes on reload')
                status,head,body=request('GET','/board/webhooks?id=b&lang=fi')
                assert status==401 and head['Content-Language']=='fi'
                assert head['Content-Type'].startswith('text/html') and 'Set-Cookie' not in head
                assert b'/sign-in?lang=fi' in body
                status,head,body=request('GET','/board/webhooks?'+urlencode(dict(id='missing',lang='ar',
                    sessionId=parse_qs(urlsplit(webhook_page).query)['sessionId'][0])))
                assert status==403 and head['Content-Language']=='ar'
                assert head['Content-Type'].startswith('text/html') and b'dir="rtl"' in body
                print('PASS: webhook sign-in and board denial render localized cookie-free HTML')

                def webhook_form(operation, identity=''):
                    parser=Forms()
                    parser.feed(request('GET',webhook_page)[2].decode())
                    return next(fields for path,fields in parser.forms if path=='/board/webhooks'
                                and fields.get('operation')==operation and fields.get('integrationId')==identity)
                wrong=dict(webhook_form('create'),url='invalid-url',lang='ar')
                status,head,body=request('POST','/board/webhooks',urlencode(wrong))
                assert status==400 and head['Content-Language']=='ar'
                assert head['Content-Type'].startswith('text/html') and b'dir="rtl"' in body
                assert b'/board/webhooks?id=b&amp;sessionId=' in body and b'lang=ar' in body
                assert not json.loads(request('GET','/api/boards/b/integrations',token=token)[2])
                creation=webhook_form('create')
                creation['url']='https://1.1.1.1/browser'
                assert request('POST','/board/webhooks',urlencode(dict(creation,boardId='other')))[0] in (403,404)
                status,head,_=request('POST','/board/webhooks',urlencode(creation))
                assert status==303 and 'Set-Cookie' not in head and 'sessionId=' in head['Location'],(status,head)
                assert request('POST','/board/webhooks',urlencode(creation))[0]==403
                made,=json.loads(request('GET','/api/boards/b/integrations',token=token)[2])
                stored=client.find('integrations',made['_id'])
                wrong=dict(webhook_form('save',made['_id']),url='invalid-url',title='Rejected title')
                status,head,body=request('POST','/board/webhooks',urlencode(wrong))
                assert status==400 and head['Content-Type'].startswith('text/html')
                assert client.find('integrations',made['_id'])==stored
                edit=dict(webhook_form('save',made['_id']),title='Edited in HTML',url=creation['url'])
                assert request('POST','/board/webhooks',urlencode(edit))[0]==303
                edited,=client.find('integrations',made['_id'])
                assert edited['title']=='Edited in HTML' and edited['enabled'] is False
                removal=webhook_form('delete',made['_id'])
                assert request('POST','/board/webhooks',urlencode(removal))[0]==303
                assert not client.find('integrations',made['_id'])
                print('PASS: cookie-free webhook forms create, edit and delete with scoped one-use tokens')
                if os.environ.get('WELITE_UI')=='1':
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/webhooks.js'),
                                    f'http://localhost:{http_port}'+webhook_page],input=token,text=True,check=True)
                attachment_id='shared-export-file'
                contents=b'WeLite export regression'
                digest=hashlib.sha256(attachment_id.encode()).hexdigest()
                chunks=[digest[i:i+8] for i in range(0,len(digest),8)]
                attachment_path=data.parent.joinpath('attachme',*chunks[:-1],chunks[-1]+'.bin')
                attachment_path.parent.mkdir(parents=True)
                attachment_path.write_bytes(contents)
                client.command({'insert':'attachments','documents':[dict(_id=attachment_id,name='export.txt',
                    type='text/plain',storageBackend='filesystem',metadata_json='{}',
                    meta=dict(boardId='b',listId='l',swimlaneId='s',cardId=card['_id']))]})
                upload_path='/api/attachment/upload?'+urlencode(dict(boardId='b',swimlaneId='s',
                    listId='l',cardId=card['_id'],fileName='rollback.bin'))
                file_store=data.parent/'attachme'
                before_files=set(file_store.rglob('*.bin'))
                comments_path='/api/boards/b/cards/'+card['_id']+'/comments'
                status,_,body=request('POST',comments_path,dict(comment='Checklist review'),token)
                assert status==200,(status,body)
                comment_path=comments_path+'/'+json.loads(body)['_id']
                saved_members=client.find('boards','b')[0]['members']
                saved_list,=client.find('lists','l')
                def attachment_rule(update):
                    assert client.command({'update':'lists','updates':[dict(q={'_id':'l'},u=update)]})['n']==1
                set_webhook_members([dict(m,isAdmin=False) if m['userId']=='u' else m for m in saved_members])
                try:
                    attachment_rule({'$set':{'roleExceptions':{'normal':{'write':False}}}})
                    locked_path='/api/boards/b/lists/l/cards/'+card['_id']
                    original=client.find('cards',card['_id'])
                    assert request('PUT',locked_path,dict(title='Locked edit'),token)[0]==403
                    assert request('PUT',locked_path.replace('/l/','/stale/'),dict(archive=True),token)[0]==403
                    for assignment in ('members','assignees'):
                        for verb in ('POST','DELETE'):
                            assert request(verb,locked_path+'/'+assignment+'/u',token=token)[0]==403
                    # A list write restriction alone does not revoke comment privileges.
                    assert request('PUT',comment_path,dict(comment='Comment allowed'),token)[0]==200
                    assert request('PUT',comment_path,dict(comment='Checklist review'),token)[0]==200
                    attachment_rule({'$set':{'roleExceptions':{'normal':{'write':False,'comment':False}}}})
                    assert request('PUT',comment_path,dict(comment='Locked edit'),token)[0]==403
                    assert request('DELETE',comment_path,token=token)[0]==403
                    assert b'Checklist review' in request('GET',comment_path,token=token)[2]
                    checklist_path='/api/boards/b/cards/'+card['_id']+'/checklists'
                    assert request('GET',checklist_path,token=token)[0]==200
                    assert request('POST',checklist_path,dict(title='Locked checklist'),token)[0]==403
                    assert client.find('cards',card['_id'])==original
                    assert request('POST',upload_path,b'locked',token,content_type='application/octet-stream')[0]==403
                    assert request('DELETE','/api/attachment/delete/'+attachment_id,token=token)[0]==403
                    assert set(file_store.rglob('*.bin'))==before_files
                    assert 'deletedAt' not in client.find('attachments',attachment_id)[0]
                finally:
                    attachment_rule({'$set':{'roleExceptions':saved_list['roleExceptions']}}
                                    if 'roleExceptions' in saved_list else {'$unset':{'roleExceptions':''}})
                    set_webhook_members(saved_members)
                assert request('PUT',comment_path,dict(comment='Review completed'),token)[0]==200
                assert request('DELETE',comment_path,token=token)[0]==200
                print('PASS: card edits, checklist creation, participant and comment changes honor list permissions')
                print('PASS: list write lock blocks card attachment upload and deletion')
                with sqlite3.connect(database) as con:
                    con.execute("CREATE TRIGGER fail_attachment_insert INSTEAD OF INSERT ON attachments "
                                "BEGIN SELECT RAISE(ABORT,'fixture metadata write'); END")
                try:
                    status,_,_=request('POST',upload_path,b'\x00failed\xff',token,
                        content_type='application/octet-stream')
                    assert status==500 and set(file_store.rglob('*.bin'))==before_files
                    assert not client.command({'find':'attachments','filter':dict(name='rollback.bin')})['cursor']['firstBatch']
                finally:
                    with sqlite3.connect(database) as con:
                        con.execute('DROP TRIGGER fail_attachment_insert')
                print('PASS: attachment metadata failure rolls back and cleans up newly written bytes')
                deleted_attachment='rest-deleted-file'
                foreign_attachment='rest-foreign-file'
                client.command({'insert':'attachments','documents':[
                    dict(_id=deleted_attachment,name='deleted.txt',deletedAt=now,
                        meta=dict(boardId='b',listId='l',swimlaneId='s',cardId=card['_id'])),
                    dict(_id=foreign_attachment,name='foreign.txt',
                        meta=dict(boardId='parent-private-board',listId='l',swimlaneId='s',cardId=card['_id']))]})
                try:
                    listing='/api/attachment/list/b'
                    assert request('GET',listing)[0]==401
                    assert request('GET','/api/attachment/list/parent-private-board',token=token)[0]==403
                    for suffix in ('','/s','/s/l','/s/l/'+card['_id'],'/null/null/'+card['_id']):
                        status,_,body=request('GET',listing+suffix,token=token)
                        assert status==200,(status,body)
                        envelope=json.loads(body)
                        entries={entry['attachmentId']:entry for entry in envelope['attachments']}
                        assert envelope['count']==len(entries)
                        assert entries[attachment_id]['cardId']==card['_id']
                        assert deleted_attachment not in entries and foreign_attachment not in entries
                    assert request('GET',listing+'/s/l/missing-card',token=token)[0]==404
                    status,_,body=request('GET','/api/boards/b/attachments',token=token)
                    assert status==200 and deleted_attachment not in {entry['_id'] for entry in json.loads(body)}
                finally:
                    client.command({'delete':'attachments','deletes':[dict(q={'_id':item},limit=1)
                        for item in (deleted_attachment,foreign_attachment)]})
                print('PASS: REST attachment listings scope board and resources and hide soft-deleted metadata')
                raw_attachment='/api/attachment/download/'+attachment_id+'?raw=1'
                assert request('GET',raw_attachment)[0]==401
                status,raw_headers,raw_bytes=request('GET',raw_attachment,token=token)
                assert status==200 and raw_bytes==contents and raw_headers['Content-Type']=='application/octet-stream'
                assert raw_headers['Content-Disposition']=='attachment' and 'Set-Cookie' not in raw_headers
                assert request('GET','/api/attachment/download/missing?raw=1',token=token)[0]==404
                print('PASS: raw REST attachment download returns stored bytes with authorization')
                original_card,=client.find('cards',card['_id'])
                description='<b>Export roadmap</b><script>ignored content</script>'
                def update_export_card(change):
                    assert client.command({'update':'cards','updates':[
                        dict(q={'_id':card['_id']},u=change)]})['n']==1
                update_export_card({'$set':{'description':description}})
                rules_path='/b/b/board/rules/export?ui=html5'
                rules_cookie='meteor_login_token='+token
                client.command({'insert':'settings','documents':[dict(_id='rules-export-policy',anonymizeExportUsers=True)]})
                original_board=client.find('boards','b')[0]
                try:
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'title':'Rules workflow @user'}})]})
                    status,headers,body=request('GET',rules_path+'&format=wrike',cookie=rules_cookie)
                    assert status==200 and 'wrike-workflow.json' in headers['Content-Disposition'],(status,body[:300])
                    assert json.loads(body)['data'][0]['name']=='Rules workflow @user1'
                    client.command({'insert':'triggers','documents':[dict(_id='anon-rule-trigger',boardId='b',
                        activityType='createCard',userId='u')]})
                    client.command({'insert':'actions','documents':[dict(_id='anon-rule-action',boardId='b',
                        actionType='addAssignee',username='user')]})
                    client.command({'insert':'rules','documents':[dict(_id='anon-rule',boardId='b',title='Rule for @user',
                        triggerId='anon-rule-trigger',actionId='anon-rule-action')]})
                    status,_,body=request('GET',rules_path+'&format=json',cookie=rules_cookie)
                    assert status==200,(status,body[:300])
                    rules=json.loads(body)['rules']
                    matching=[rule for rule in rules if re.fullmatch(r'Rule for @user[0-9]+',rule['title'])]
                    assert len(matching)==1,rules
                    rule=matching[0]
                    alias=rule['title'].split('@')[1]
                    assert rule['trigger']['userId']==alias and rule['action']['username']==alias,rule
                    status,_,body=request('GET',rules_path+'&format=csv',cookie=rules_cookie)
                    assert status==200 and rule['title'].encode() in body and b'addAssignee' in body,(status,body)

                    client.command({'update':'settings','updates':[dict(q={'_id':'rules-export-policy'},u={'$set':{'disableAllExport':True}})]})
                    assert request('GET',rules_path+'&format=wrike',cookie=rules_cookie)[0]==403
                finally:
                    for collection,fixture in [('rules','anon-rule'),('triggers','anon-rule-trigger'),('actions','anon-rule-action')]:
                        client.command({'delete':collection,'deletes':[dict(q={'_id':fixture},limit=1)]})
                    client.command({'delete':'settings','deletes':[dict(q={'_id':'rules-export-policy'},limit=1)]})
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'title':original_board['title']}})]})
                download='/board/export?id=b&sessionId='+web_session
                assert request('GET','/board/export?id=b')[0]==401
                board_page=request('GET','/board?id=b&sessionId='+web_session)
                assert board_page[0]==200 and b'/board/export?id=b' in board_page[2]
                for suffix in ('','&attachments=false'):
                    status,download_headers,body=request('GET',download+suffix)
                    assert status==200 and 'Set-Cookie' not in download_headers,(status,body)
                    assert download_headers['Content-Disposition']=='attachment; filename="board.json"'
                    document=json.loads(body)
                    exported_card=next(row for row in document['cards'] if row['_id']==card['_id'])
                    assert exported_card['description']=='Export roadmap'
                    exported=next(row for row in document['attachments'] if row['_id']==attachment_id)
                    if suffix:assert 'file' not in exported
                    else:assert base64.b64decode(exported['file'])==contents
                if os.environ.get('WELITE_UI')=='1':
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/boardexp.js'),
                                    f'http://localhost:{http_port}/board?id=b&sessionId='+web_session,
                                    card['_id'],attachment_id,base64.b64encode(contents).decode('ascii'),
                                    'Export roadmap'],check=True)
                assert client.find('cards',card['_id'])[0]['description']==description
                if 'description' in original_card:
                    update_export_card({'$set':{'description':original_card['description']}})
                else:
                    update_export_card({'$unset':{'description':''}})
                delete_attachment='/api/attachment/delete/'+attachment_id
                client.command({'update':'cards','updates':[dict(q={'_id':card['_id']},
                    u={'$set':{'coverId':attachment_id}})]})
                before_delete,=client.find('attachments',attachment_id)
                with sqlite3.connect(database) as con:
                    physical=con.execute("SELECT table_name FROM _ferretdb_collections WHERE name='attachments'").fetchone()[0]
                    con.execute(f'CREATE TRIGGER fail_soft_attachment BEFORE UPDATE ON "{physical}" '
                                "BEGIN SELECT RAISE(ABORT,'fixture delete failure'); END")
                try:
                    assert request('DELETE',delete_attachment,token=token)[0]==500
                    assert client.find('attachments',attachment_id)==[before_delete]
                    assert client.find('cards',card['_id'])[0]['coverId']==attachment_id
                finally:
                    with sqlite3.connect(database) as con:
                        con.execute('DROP TRIGGER fail_soft_attachment')
                assert request('DELETE',delete_attachment,token=token)[0]==200
                retained,=client.find('attachments',attachment_id)
                assert isinstance(retained['deletedAt'],DateMs) and retained['deletedBy']=='u' and retained['deleteBatchId']
                assert retained==dict(before_delete,deletedAt=retained['deletedAt'],deletedBy='u',deleteBatchId=retained['deleteBatchId'])
                assert 'coverId' not in client.find('cards',card['_id'])[0]
                assert request('DELETE',delete_attachment,token=token)[0]==200
                assert client.find('attachments',attachment_id)==[retained]
                assert request('GET',raw_attachment,token=token)[2]==contents
                events=client.command({'find':'activities','filter':dict(attachmentId=attachment_id,
                    activityType='deleteAttachment')})['cursor']['firstBatch']
                assert len(events)==1 and events[0]['userId']=='u'
                def removal_history(attachment):
                    return client.command({'find':'changeHistory','filter':dict(entityType='attachment',
                        entityId=attachment,changeType='removed')})['cursor']['firstBatch']
                def verify_removal_hash(row):
                    keys=('batchId','boardId','cardId','changeType','createdAt','entityId','entityType',
                        'group','listId','newContent','previousContent','previousHash','restoredByUserId',
                        'restoredFromId','swimlaneId','userId')
                    value={key:row[key] for key in keys}
                    epoch=datetime.datetime(1970,1,1,tzinfo=datetime.timezone.utc)
                    stamp=epoch+datetime.timedelta(milliseconds=row['createdAt'])
                    value['createdAt']={'$date':stamp.isoformat(timespec='milliseconds').replace('+00:00','Z')}
                    wire=json.dumps(value,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()
                    assert hashlib.sha256(wire).hexdigest()==row['integrityHash']
                direct_history,=removal_history(attachment_id)
                verify_removal_hash(direct_history)
                assert direct_history['previousContent']==dict(deleted=False,name='export.txt')
                assert direct_history['newContent'] is None and direct_history['userId']=='u'
                assert direct_history['batchId']==retained['deleteBatchId']
                assert isinstance(direct_history['createdAt'],DateMs) and len(direct_history['integrityHash'])==64
                print('PASS: shared attachment delete retains bytes and typed metadata, clears cover and is idempotent')
                def attachment_for(card_id,name):
                    query=urlencode(dict(boardId='b',swimlaneId='s',listId='l',cardId=card_id,fileName=name))
                    status,_,body=request('POST','/api/attachment/upload?'+query,contents,token,
                        content_type='application/octet-stream')
                    assert status==200,(status,body)
                    return json.loads(body)['attachmentId']

                for mode in ('single','bulk'):
                    target=f'attachment-cascade-{mode}'
                    client.command({'insert':'cards','documents':[dict(_id=target,boardId='b',listId='l',
                        swimlaneId='s',title='Attachment cascade fixture',archived=False)]})
                    ids=[attachment_for(target,mode+'-first.bin'),attachment_for(target,mode+'-second.bin')]
                    old=attachment_for(target,mode+'-old.bin')
                    assert request('DELETE','/api/attachment/delete/'+old,token=token)[0]==200
                    earlier=client.find('attachments',old)
                    snapshots=[client.find('attachments',attachment)[0] for attachment in ids]
                    assert request('DELETE','/api/boards/b/lists/missing/cards/'+target,token=token)[0]==404
                    assert all(client.find('attachments',attachment)==[before]
                               for attachment,before in zip(ids,snapshots))
                    if mode=='bulk':
                        status,_,body=request('DELETE','/api/boards/b/cards/bulk',dict(cardIds=[target]),token)
                        assert status==200 and json.loads(body)['deleted']==[target]
                    else:
                        assert request('DELETE','/api/boards/b/lists/l/cards/'+target,token=token)[0]==200
                    assert not client.find('cards',target)
                    assert client.find('attachments',old)==earlier
                    batches=[]
                    for attachment,before in zip(ids,snapshots):
                        saved,=client.find('attachments',attachment)
                        assert saved==dict(before,deletedAt=saved['deletedAt'],deletedBy='u',deleteBatchId=saved['deleteBatchId'])
                        assert isinstance(saved['deletedAt'],DateMs)
                        batches.append(saved['deleteBatchId'])
                        status,_,body=request('GET','/api/attachment/download/'+attachment+'?raw=1',token=token)
                        assert status==200 and body==contents
                        events=client.command({'find':'activities','filter':dict(attachmentId=attachment,
                            activityType='deleteAttachment')})['cursor']['firstBatch']
                        assert len(events)==1 and events[0]['userId']=='u'
                        history,=removal_history(attachment)
                        verify_removal_hash(history)
                        assert history['boardId']=='b' and history['cardId']==target and history['userId']=='u'
                        assert history['batchId']==saved['deleteBatchId'] and history['newContent'] is None
                        assert history['previousContent']==dict(deleted=False,name=before['name'])
                    assert batches[0] and batches[0]==batches[1]
                    client.command({'delete':'attachments','deletes':[dict(q={'_id':item},limit=1)
                        for item in [*ids,old]]})
                print('PASS: single and bulk REST card deletion retain attachment files and batch active records')
                queued=attachment_for(card['_id'],'retry-history.bin')
                queued_delete='/api/attachment/delete/'+queued
                gate_id=hashlib.sha256(json.dumps(['history-writer-gate','b'],separators=(',',':')).encode()).hexdigest()
                writer='22222222-3333-4444-8555-666666666666'
                client.command({'create':'historyWriterGates'})
                client.command({'create':'historyWriterLeases'})
                try:
                    client.command({'insert':'historyWriterGates','documents':[dict(_id=gate_id,boardId='b',
                        version=1,mode='legacy',migrationId=None,writers=[writer])]})
                    client.command({'insert':'historyWriterLeases','documents':[dict(_id=writer,boardId='b',
                        version=1,state='active',expiresAt=DateMs(int(time.time()*1000)+360000),pending=None)]})
                    assert request('DELETE',queued_delete,token=token)[0]==200
                    queued_record,=client.find('attachments',queued)
                    assert queued_record['deletedBy']=='u' and not removal_history(queued)
                    assert request('DELETE',queued_delete,token=token)[0]==200
                    assert client.find('attachments',queued)==[queued_record] and not removal_history(queued)
                finally:
                    client.command({'drop':'historyWriterGates'})
                    client.command({'drop':'historyWriterLeases'})
                for _ in range(2):
                    assert request('DELETE',queued_delete,token=token)[0]==200
                    recovered,=removal_history(queued)
                    assert recovered['batchId']==queued_record['deleteBatchId']
                    assert recovered['createdAt']==queued_record['deletedAt']
                    assert recovered['userId']==queued_record['deletedBy']
                    verify_removal_hash(recovered)
                    assert client.find('attachments',queued)==[queued_record]
                print('PASS: retry recovers deferred attachment history with original time, actor and batch')


                client.command({'delete':'attachments','deletes':[dict(q={'_id':attachment_id},limit=1)]})
                print('PASS: cookie-free board download includes real attachment bytes only when requested')
                lane_id='delete-scope-lane'
                lane_card='delete-scope-card'
                client.command({'insert':'swimlanes','documents':[dict(
                    _id=lane_id,boardId='b',title='Temporary lane',createdAt=now)]})
                client.command({'insert':'cards','documents':[dict(
                    _id=lane_card,boardId='b',listId='l',swimlaneId=lane_id,title='Temporary card',userId='u',createdAt=now)]})
                lane_path='/api/boards/b/swimlanes/'+lane_id
                with sqlite3.connect(database) as con:
                    physical,=con.execute("SELECT table_name FROM _ferretdb_collections WHERE name='swimlanes'").fetchone()
                    physical='"'+physical.replace('"','""')+'"'
                    con.execute('CREATE TRIGGER reject_lane_delete AFTER DELETE ON '+physical+
                                " BEGIN SELECT RAISE(FAIL,'fixture lane rollback'); END")
                try:
                    assert request('DELETE',lane_path,token=token)[0]==500
                    assert client.find('cards',lane_card) and client.find('swimlanes',lane_id)
                finally:
                    with sqlite3.connect(database) as con:
                        con.execute('DROP TRIGGER reject_lane_delete')
                assert request('DELETE',lane_path,token=token)[0]==200
                assert not client.find('cards',lane_card) and not client.find('swimlanes',lane_id)
                status,_,body=request('DELETE',lane_path,token=token)
                assert status==404 and json.loads(body)=={'error':'Swimlane not found'}
                print('PASS: REST swimlane deletion rolls back its cards on failure and reports missing lanes')
                check_list_soft_delete(request,client,database,token,web_session)
                list_path='/api/boards/b/lists/l'
                before=client.find('lists','l')[0]
                assert update_resource(list_path, dict(title='Rejected',color='#abc'), token)[0]==400
                assert client.find('lists','l')[0]==before
                members=client.find('boards','b')[0]['members']
                def set_list_admin(enabled):
                    result=client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{
                        'members':[dict(member,isAdmin=enabled) if member['userId']=='u' else member for member in members]
                    }})]})
                    assert result['n']==1,result
                wip=dict(value=4,enabled=True,soft=False)
                set_list_admin(False)
                try:
                    assert update_resource(list_path, dict(title='Rejected',wipLimit=wip), token)[0]==403
                    assert client.find('lists','l')[0]==before
                finally:
                    set_list_admin(True)
                status,_,body=update_resource(list_path, dict(title='Edited list',color='#Aa01fF',starred=True,wipLimit=wip), token)
                assert status==200 and json.loads(body)=={'_id':'l'},(status,body)
                updated=client.find('lists','l')[0]
                assert (updated['title'],updated['color'],updated['starred'])==('Edited list','#Aa01fF',True),updated
                assert updated['wipLimit']['value']==4 and updated['wipLimit']['enabled'] is True and updated['wipLimit']['soft'] is False,updated
                print('PASS: live shared list PUT stores typed WIP values and rejects unauthorized or invalid edits atomically')

                settings_path='/api/boards/b/cardSettings'
                client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{'legacySetting':now}})]})
                status,_,body=request('GET',settings_path,token=token)
                assert status==200 and json.loads(body)['allowsDueDate'] is True
                assert 'legacySetting' not in json.loads(body)
                flags = {'allows'+field+'On'+side: side=='Card'
                         for field in ('Blocked','ClassOfService','Moscow','Wsjf') for side in ('Card','Minicard')}
                flags.update(allowsMinicardMenu=False,showCardAvatarFullNames=True,showMinicardAvatarFullNames=False)
                assert not flags.keys() & json.loads(body).keys()
                set_list_admin(False)
                try:
                    assert request('PUT',settings_path,flags,token)[0]==403
                finally:
                    set_list_admin(True)
                assert not flags.keys() & client.find('boards','b')[0].keys()
                assert request('PUT',settings_path,flags,token)[0]==200
                saved=json.loads(request('GET',settings_path,token=token)[2])
                raw=client.find('boards','b')[0]
                for key,value in flags.items():
                    assert saved[key] is value and raw[key] is value,key
                assert request('PUT',settings_path,dict(unknownSetting=True),token)[0]==400
                set_list_admin(False)
                try:
                    assert request('PUT',settings_path,dict(allowsDueDate=False),token)[0]==403
                finally:
                    set_list_admin(True)
                status,_,body=request('PUT',settings_path,dict(allowsDueDate=False,cardAgingDays1=14),token)
                assert status==200 and json.loads(body)['allowsDueDate'] is False and json.loads(body)['cardAgingDays1']==14
                settings_board=client.find('boards','b')[0]
                assert settings_board['allowsDueDate'] is False and settings_board['cardAgingDays1']==14
                assert settings_board['legacySetting']==now
                print('PASS: shared REST card settings return defaults, enforce admin access and preserve unrelated BSON')

                # CommentBleed: membership alone cannot moderate another author's comment.
                moderation_id='other-author-comment'
                moderation_path=comments_path+'/'+moderation_id
                client.command({'insert':'card_comments','documents':[dict(_id=moderation_id,
                    boardId='b',cardId=card['_id'],userId='other',text='Original')]})
                try:
                    def assert_moderation_denied():
                        assert request('PUT',moderation_path,dict(comment='Refused'),token)[0]==403
                        assert request('DELETE',moderation_path,token=token)[0]==403
                        assert client.find('card_comments',moderation_id)[0]['text']=='Original'
                    set_list_admin(False)
                    assert_moderation_denied()
                    assert request('PUT',settings_path,dict(restrictCommentEditing=False),token)[0]==403
                    set_list_admin(True)
                    # Direct Meteor-style changes must take effect on the next request.
                    for restricted in (True,'invalid'):
                        client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{
                            'restrictCommentEditing':restricted}})]})
                        assert_moderation_denied()
                    assert request('PUT',settings_path,dict(restrictCommentEditing=False),token)[0]==200
                    assert client.find('boards','b')[0]['restrictCommentEditing'] is False
                    assert request('PUT',moderation_path,dict(comment='Moderated'),token)[0]==200
                    assert request('DELETE',moderation_path,token=token)[0]==200
                    assert not client.find('card_comments',moderation_id)
                finally:
                    set_list_admin(True)
                    client.command({'delete':'card_comments','deletes':[dict(q={'_id':moderation_id},limit=1)]})
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$unset':{'restrictCommentEditing':''}})]})
                print('PASS: CommentBleed checks stored author, administrator and live board moderation policy')

                label_path='/api/boards/b/labels'
                assert request('PUT',label_path,dict(label=dict(name='Bad',color='invalid')),token)[0]==400
                status,_,body=request('PUT',label_path,dict(label=' Bug '),token)
                assert status==200,(status,body)
                label_id=json.loads(body)
                assert isinstance(label_id,str)
                labels=client.find('boards','b')[0]['labels']
                assert labels==[dict(_id=label_id,name='Bug',color='green',jiraComponent=None)],labels
                repeat=request('PUT',label_path,dict(label=dict(name='Bug',color='green')),token)
                assert repeat[0]==200 and json.loads(repeat[2])==label_id
                assert len(client.find('boards','b')[0]['labels'])==1
                print('PASS: shared board label creation returns a bare ID and deduplicates trimmed names')
                labels_path='/api/boards/b/cards/labels'
                assert request('POST',labels_path,dict(cardIds=[card['_id']],addLabelIds=[],removeLabelIds=[]),token)[0]==400
                status,_,body=request('POST',labels_path,dict(cardIds=[card['_id'],'missing'],addLabelIds=[label_id,label_id]),token)
                assert (status,json.loads(body))==(200,dict(updated=[{'_id':card['_id'],'labelIds':[label_id]}],notFound=['missing']))
                assert client.find('cards',card['_id'])[0]['labelIds']==[label_id]
                status,_,body=request('POST',labels_path,dict(cardIds=[card['_id']],removeLabelIds=[label_id]),token)
                assert status==200 and json.loads(body)['updated'][0]['labelIds']==[]
                assert client.find('cards',card['_id'])[0]['labelIds']==[]
                locked_list='label-locked-parent'
                locked_card='label-locked-card'
                open_card='bulk-unlocked-card'
                locked_lane='label-locked-lane'
                client.command({'insert':'swimlanes','documents':[dict(_id=locked_lane,boardId='b',title='Original',archived=False)]})
                client.command({'insert':'lists','documents':[dict(_id=locked_list,boardId='b',title='Locked',
                    roleExceptions={'normal':{'write':False}})]})
                client.command({'insert':'cards','documents':[dict(_id=locked_card,boardId='b',listId=locked_list,swimlaneId=locked_lane,
                    title='Locked card',archived=False),
                    dict(_id=open_card,boardId='b',listId='l',swimlaneId='s',title='Open card',archived=False)]})
                previous_members=client.find('boards','b')[0]['members']
                set_card_membership([dict(m,isAdmin=False) if m['userId']=='u' else m for m in previous_members])
                try:
                    def scoped_placement(target,source,expected):
                        args=[dict(boardId='b',**target),source,['sort']]
                        status,_,payload=request('POST','/_methods/importScoped',json.dumps(args).encode(),
                            cookie='meteor_login_token='+token)
                        assert status==expected,(target,status,payload[:200])
                    import_source=dict(cards=[dict(_id='scope-import',title='Test destination')])
                    scoped_placement(dict(cardId=locked_card),import_source,403)
                    scoped_placement(dict(listId=locked_list),import_source,403)
                    scoped_placement({},dict(lists=[dict(_id='source',title='Locked')],
                        cards=[dict(_id='scope-import',title='Test destination',listId='source')]),403)
                    client.command({'insert':'cards','documents':[dict(_id='import-typed-card',boardId='b',
                        listId=Regex('l',''),swimlaneId='s',title='Typed',archived=False)]})
                    scoped_placement(dict(cardId='import-typed-card'),import_source,404)
                    client.command({'delete':'cards','deletes':[dict(q={'_id':'import-typed-card'},limit=1)]})
                    def imported_cards():
                        return client.command({'find':'cards','filter':{'title':'Test destination'}})['cursor']['firstBatch']
                    assert not imported_cards()
                    scoped_placement(dict(cardId=open_card,listId='l',swimlaneId='s'),import_source,200)
                    imported,=imported_cards()
                    assert (imported['boardId'],imported['listId'],imported['swimlaneId'])==('b','l','s')
                    client.command({'delete':'cards','deletes':[dict(q={'_id':imported['_id']},limit=1)]})
                    print('PASS: ImportPlacementBleed enforces list write exceptions on explicit and matched destinations')
                    comment_url='/api/boards/b/cards/'+locked_card+'/comments'
                    def comment_access(value):
                        rules={'normal':{'write':False},'comment-only':{'comment':value,'write':False}}
                        client.command({'update':'lists','updates':[dict(q={'_id':locked_list},u={'$set':{'roleExceptions':rules}})]})
                    set_card_membership([dict(m,isAdmin=False,isCommentOnly=True) if m['userId']=='u' else m for m in previous_members])
                    # CommentWriteBleed: exercise an unlocked list so that only
                    # the member's role can account for the denial.
                    for path,fields in [('/api/boards/b/lists/l/cards',dict(title='Refused',swimlaneId='s')),
                                        (f'/api/boards/b/cards/{open_card}/checklists',dict(title='Refused'))]:
                        status,_,payload=request('POST',path,fields,token)
                        assert status==403,(path,status,payload)
                    print('PASS: CommentWriteBleed denies card and checklist creation to a commenter')
                    comment_access(False)
                    assert request('POST',comment_url,dict(comment='Refused'),token)[0]==403
                    comment_access(True)
                    status,_,payload=request('POST',comment_url,dict(comment='Allowed'),token)
                    assert status==200,(status,payload)
                    own_comment=comment_url+'/'+json.loads(payload)['_id']
                    assert request('PUT',own_comment,dict(comment='My edit'),token)[0]==200
                    cid=own_comment.split('/')[-1]
                    retro='/board/card?id=b&card='+locked_card
                    def reaction_form():
                        forms=Forms()
                        forms.feed(request('GET',retro+'&sessionId='+web_session)[2].decode())
                        return next(f for path,f in forms.forms if f.get('commentId')==cid)
                    def react(fields,choice,expected):
                        status,_,payload=request('POST',retro,urlencode(dict(fields,reaction=choice)))
                        assert status==expected,(status,payload[:200])
                    def reaction_doc():
                        record,=client.command({'find':'card_comment_reactions',
                            'filter':{'cardCommentId':cid}})['cursor']['firstBatch']
                        return record
                    fields=reaction_form()
                    react(dict(fields,commentId='other'),'add:128077',403)
                    react(fields,'add:128077',303)
                    react(fields,'add:128077',403)  # consumed token
                    react(reaction_form(),'add:128077',303)
                    assert reaction_doc()['reactions']==[dict(reactionCodepoint='&#128077;',userIds=['u'])]
                    assert b'value="remove:128077"' in request('GET',retro+'&sessionId='+web_session)[2]
                    for choice in ('remove:128077','add:10084'):
                        fields=reaction_form()
                        comment_access(False)
                        react(fields,choice,403)
                        comment_access(True)
                    def replace_reaction(**updates):
                        client.command({'update':'card_comment_reactions','updates':[
                            dict(q={'cardCommentId':cid},u={'$set':updates})]})
                    replace_reaction(cardId='foreign')
                    react(reaction_form(),'remove:128077',409)
                    replace_reaction(cardId=locked_card,reactions=[dict(reactionCodepoint='&#128077;',userIds=['u','other'])])
                    react(reaction_form(),'remove:128077',303)
                    assert reaction_doc()['reactions']==[dict(reactionCodepoint='&#128077;',userIds=['other'])]
                    assert b'value="remove:128077"' not in request('GET',retro+'&sessionId='+web_session)[2]
                    def set_reaction_role(**role):
                        set_card_membership([dict(m,isAdmin=False,**role) if m['userId']=='u' else m for m in previous_members])
                    def reaction_rules(rules):
                        client.command({'update':'lists','updates':[dict(q={'_id':locked_list},u={'$set':{'roleExceptions':rules}})]})
                        assert client.find('lists',locked_list)[0]['roleExceptions']==rules
                    set_reaction_role(isReadOnly=True)
                    assert b'class="comment-reactions"' not in request('GET',retro+'&sessionId='+web_session)[2]
                    reaction_rules({'read-only':{'comment':True}})
                    react(reaction_form(),'add:10084',303)
                    assert request('POST','/api/boards/b/cards/'+locked_card+'/checklists',dict(title='Rejected'),token)[0]==403
                    client.command({'insert':'customBoardRoles','documents':[dict(_id='react-role',
                        name='Reaction role',capabilities=dict(comment=False))]})
                    fields=reaction_form()
                    set_reaction_role(customRoleId='react-role')
                    react(fields,'remove:10084',403)
                    reaction_rules({})
                    reaction_rules({'custom:react-role':{'comment':True}})
                    react(reaction_form(),'remove:10084',303)
                    client.command({'delete':'customBoardRoles','deletes':[dict(q={'_id':'react-role'},limit=1)]})
                    set_reaction_role(isCommentOnly=True)
                    print('PASS: ListReactionBleed requires current list permission and a comment-bound HTML4 token')
                    comment_access(False)
                    assert request('PUT',own_comment,dict(comment='Refused'),token)[0]==403
                    assert request('DELETE',own_comment,token=token)[0]==403
                    comment_access(True)
                    assert request('DELETE',own_comment,token=token)[0]==200
                    def limited_role(role):
                        # Some FerretDB builds report nModified=0 when only the key
                        # of a true flag changes. Exercise an explicit role transition.
                        roles = ('isCommentAssignedOnly', 'isReadAssignedOnly', 'isNormalAssignedOnly')
                        assert role in roles
                        set_card_membership([dict(userId='u', isActive=True, isAdmin=False,
                                                  **{key: key == role for key in roles})])
                    def assign_to(ids):
                        client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$set':{'assignees':ids}})]})
                    limited_role('isCommentAssignedOnly')
                    assign_to(['u'])
                    status,_,payload=request('POST',comment_url,dict(comment='Assigned'),token)
                    assert status==200,(status,payload)
                    assigned_comment=comment_url+'/'+json.loads(payload)['_id']
                    assert request('GET',comment_url,token=token)[0]==200
                    assert request('GET',assigned_comment,token=token)[0]==200
                    assert request('POST',f'/api/boards/b/cards/{open_card}/comments',dict(comment='Refused'),token)[0]==403
                    assert request('GET',f'/api/boards/b/cards/{open_card}/comments',token=token)[0]==403
                    assert request('PUT',assigned_comment,dict(comment='Revision'),token)[0]==200
                    limited_role('isReadAssignedOnly')
                    assert request('GET',assigned_comment,token=token)[0]==200
                    assert request('PUT',assigned_comment,dict(comment='Refused'),token)[0]==403
                    assert request('POST',comment_url,dict(comment='Refused'),token)[0]==403
                    limited_role('isNormalAssignedOnly')
                    for ids in ([],['other'],[Regex('u','')]):
                        assign_to(ids)
                        assert request('GET',assigned_comment,token=token)[0]==403
                        assert request('DELETE',assigned_comment,token=token)[0]==403
                    assign_to(['u'])
                    assert request('DELETE',assigned_comment,token=token)[0]==200
                    assign_to([])
                    print('PASS: assigned comment access tracks typed assignees, revocation and read-only roles')
                    set_card_membership([dict(m,isAdmin=False) if m['userId']=='u' else m for m in previous_members])
                    print('PASS: list comment rules apply independently from list writes')
                    def edit_entry(identity, parent):
                        path='/api/boards/b/lists/'+parent+'/cards/'+identity
                        status,_,body=request('GET',path,token=token)
                        assert status==200,(status,body)
                        return dict(cardId=identity,revision=json.loads(body)['revision'],fields=dict(title='Updated'))
                    edits=[edit_entry(locked_card,locked_list),edit_entry(open_card,'l')]
                    status,_,reply=request('PUT','/api/boards/b/cards/bulk',dict(cards=edits),token)
                    assert status==200 and [r['status'] for r in json.loads(reply)['results']]==[403,200],reply
                    assert client.find('cards',locked_card)[0]['title']=='Locked card'
                    assert client.find('cards',open_card)[0]['title']=='Updated'
                    print('PASS: bulk edits preserve per-card success and locked source refusal')
                    for source,target in [(locked_card,open_card),(open_card,locked_card)]:
                        edge=f'/api/boards/b/cards/{source}/dependencies'
                        assert request('POST',edge,dict(cardId=target,type='blocks'),token)[0]==403
                        assert not client.find('cards',source)[0].get('cardDependencies')
                    edge=f'/api/boards/b/cards/{locked_card}/dependencies/{open_card}'
                    original_edge=[dict(cardId=open_card,type='blocks')]
                    client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$set':{'cardDependencies':original_edge}})]})
                    assert request('PUT',edge,dict(type='fixes'),token)[0]==403
                    assert request('DELETE',edge,token=token)[0]==403
                    assert client.find('cards',locked_card)[0]['cardDependencies']==original_edge
                    print('PASS: list locks protect dependency creation, editing and removal')
                    def copy_card(source,identity,target,lane):
                        return request('POST',f'/api/boards/b/lists/{source}/cards/{identity}/copy',
                                       dict(toListId=target,toSwimlaneId=lane),token)
                    assert copy_card(locked_list,locked_card,'l','s')[0]==403
                    assert copy_card('l',open_card,locked_list,locked_lane)[0]==403
                    assert request('POST','/api/boards/b/lists/'+locked_list+'/copy',
                                   dict(toSwimlaneId='s'),token)[0]==403
                    assert request('POST','/api/boards/b/swimlanes/'+locked_lane+'/copy',
                                   dict(title='Blocked'),token)[0]==403
                    client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$set':{'parentId':open_card}})]})
                    assert copy_card('l',open_card,'l','s')[0]==403
                    def submit_selection(action,**items):
                        forms=Forms()
                        forms.feed(request('GET','/board?id=b&sessionId='+web_session)[2].decode())
                        form=next(fields for path,fields in forms.forms if path=='/board/move')
                        return request('POST','/board/move',urlencode(dict(form,action=action,**items)))[0]
                    for action in ('clone','confirm-delete'):
                        assert submit_selection(action,sel_card=open_card)==403,action
                    assert submit_selection('save',sel_card=open_card,sel_list=locked_list,
                        **{'title_card_'+open_card:'Rejected','title_list_'+locked_list:'Rejected'})==403
                    assert client.find('cards',open_card)[0]['title']=='Updated'
                    assert client.find('lists',locked_list)[0]['title']=='Locked'
                    assert submit_selection('save',sel_card=locked_card,**{'title_card_'+locked_card:'Rejected'})==403
                    assert submit_selection('save',sel_card=open_card,**{'title_card_'+open_card:'Allowed'})==302
                    assert client.find('cards',open_card)[0]['title']=='Allowed'
                    print('PASS: selection edits check direct rows and deep actions check descendants')
                    client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$unset':{'parentId':''}})]})
                    status,_,payload=copy_card('l',open_card,'l','s')
                    assert status==200,payload
                    copied=json.loads(payload)['_id']
                    assert copied!=open_card and client.find('cards',copied)[0]['title']=='Allowed'
                    client.command({'delete':'cards','deletes':[dict(q={'_id':copied},limit=1)]})
                    client.command({'insert':'boards','documents':[dict(_id='reuse-b',title='Reuse',archived=False,
                        members=client.find('boards','b')[0]['members'])]})
                    client.command({'insert':'lists','documents':[dict(_id='reuse-l',boardId='reuse-b',title='Locked',archived=False)]})
                    try:
                        status,_,payload=request('POST','/api/boards/reuse-b/lists/reuse-l/copy',
                                                 dict(toBoardId='b',toSwimlaneId=locked_lane),token)
                        assert status==403,payload
                    finally:
                        for collection,identity in [('lists','reuse-l'),('boards','reuse-b')]:
                            client.command({'delete':collection,'deletes':[dict(q={'_id':identity},limit=1)]})
                    print('PASS: copy checks source, destination, descendants and reused lists')
                    client.command({'insert':'checklists','documents':[dict(_id='move-check',boardId='b',
                        cardId=locked_card,title='Steps',sort=0)]})
                    client.command({'insert':'checklistItems','documents':[dict(_id='move-item',boardId='b',
                        cardId=locked_card,checklistId='move-check',title='Step',sort=0)]})
                    def move_child(kind,identity):
                        destination=dict(boardId='b',swimlaneId='s',listId='l',cardId=open_card)
                        args=['b',[dict(kind=kind,id=identity)],destination]
                        return request('POST','/_methods/moveBoardObjects',json.dumps(args).encode(),
                                       cookie='meteor_login_token='+token)
                    try:
                        for kind,identity in [('checklist','move-check'),('item','move-item')]:
                            status,_,payload=move_child(kind,identity)
                            assert status==403 and b'not-authorized' in payload,(status,payload)
                        assert client.find('checklists','move-check')[0]['cardId']==locked_card
                        assert client.find('checklistItems','move-item')[0]['cardId']==locked_card
                        client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$set':{'listId':'l','swimlaneId':'s'}})]})
                        status,_,payload=move_child('checklist','move-check')
                        assert status==200,(status,payload)
                        assert client.find('checklists','move-check')[0]['cardId']==open_card
                        assert client.find('checklistItems','move-item')[0]['cardId']==open_card
                    finally:
                        client.command({'update':'cards','updates':[dict(q={'_id':locked_card},u={'$set':{'listId':locked_list,'swimlaneId':locked_lane}})]})
                        for collection,identity in [('checklistItems','move-item'),('checklists','move-check')]:
                            client.command({'delete':collection,'deletes':[dict(q={'_id':identity},limit=1)]})
                    print('PASS: checklist and item moves honor the stored source card list')
                    selection=dict(cardIds=[card['_id'],locked_card],addLabelIds=[label_id])
                    assert request('POST','/api/boards/b/lists/'+locked_list+'/move',
                                   dict(toSwimlaneId='s'),token)[0]==403
                    assert request('POST','/api/boards/b/swimlanes/'+locked_lane+'/move',
                                   dict(title='Blocked'),token)[0]==403
                    assert client.find('swimlanes',locked_lane)[0]['title']=='Original'
                    assert request('POST',labels_path,selection,token)[0]==403
                    for identity in selection['cardIds']:
                        assert not client.find('cards',identity)[0].get('labelIds')
                finally:
                    set_card_membership(previous_members)
                    for collection, identity in [('cards',open_card),('cards',locked_card),('lists',locked_list),('swimlanes',locked_lane)]:
                        client.command({'delete':collection,'deletes':[dict(q={'_id':identity},limit=1)]})
                print('PASS: a locked second list refuses the entire bulk label change')
                print('PASS: shared bulk labels preserve request order, report missing cards and clear the last label')


                check_custom_api(request,client,database,token)
                check_export_policy(request,client,database)
                check_relation_scope(request,client,database,token,web_session)
                check_graph_snapshot(request,client,database,snapshot_control)
                check_clone_policy(request,client,database,token,web_session)
                board_url='/board?id=b&sessionId='+web_session
                if os.environ.get('WELITE_UI')=='1':
                    client.command({'insert':'lists','documents':[dict(_id='brow-list',boardId='b',
                        title='Wrong list fixture',archived=False,sort=99)]})
                    client.command({'insert':'cards','documents':[
                        dict(_id='brow-sort',boardId='b',listId='l',swimlaneId='s',
                            title='First card for browser sorting',archived=False,sort=10),
                        dict(_id='brow-card',boardId='b',listId='l',swimlaneId='s',
                            title='Keep my browser checklist',archived=False,sort=20,spentTime=2,isOvertime=False)]})
                    client.command({'insert':'checklists','documents':[dict(_id='brow-check',boardId='b',
                        cardId='brow-card',title='Steps',sort=0)]})
                    client.command({'insert':'checklistItems','documents':[dict(_id='brow-item',boardId='b',
                        cardId='brow-card',checklistId='brow-check',title='Retained REST item',sort=0)]})
                    board_setting='allowsCustomFieldsOnMinicard'
                    before_setting=client.find('boards','b')[0].get(board_setting)
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u={'$set':{board_setting:True}})]})
                    client.command({'insert':'customFields','documents':[dict(_id='browser-mini-field',
                        boardIds=['b'],name='Browser choice',type='dropdown',showLabelOnMiniCard=True,
                        settings=dict(dropdownItems=[
                            dict(_id='browser-mini-option',name='Original choice'),
                            dict(_id='browser-mini-remove',name='Removable choice'),
                            dict(_id='browser-mini-alternate',name='Alternate choice')]))]})
                    client.command({'update':'cards','updates':[dict(q={'_id':'brow-sort'},
                        u={'$set':{'customFields':[dict(_id='browser-mini-field',value='browser-mini-option')]}})]})
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/minifield.js'),
                                    f'http://localhost:{http_port}'+board_url],input=token,text=True,check=True)
                    board_restore={'$unset':{board_setting:''}} if before_setting is None else {'$set':{board_setting:before_setting}}
                    client.command({'update':'boards','updates':[dict(q={'_id':'b'},u=board_restore)]})
                    client.command({'update':'cards','updates':[dict(q={'_id':'brow-sort'},u={'$unset':{'customFields':''}})]})
                    client.command({'delete':'customFields','deletes':[dict(q={'_id':'browser-mini-field'},limit=1)]})
                    upload_bytes=bytes(range(256))*1025
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/cardupload.js'),
                                    f'http://localhost:{http_port}/board/card?id=b&card=brow-sort&sessionId='+web_session,
                                    str(len(upload_bytes))],check=True)
                    uploaded,=client.command({'find':'attachments',
                        'filter':{'meta.cardId':'brow-sort','name':'Native upload å.bin'}})['cursor']['firstBatch']
                    assert uploaded['size']==len(upload_bytes)
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/carddel.js'),
                                    f'http://localhost:{http_port}'+board_url],input=token,text=True,check=True)
                    assert not client.find('cards','brow-card') and not client.find('checklists','brow-check')
                    assert not client.find('checklistItems','brow-item')
                    removed,=client.find('attachments',uploaded['_id'])
                    assert isinstance(removed['deletedAt'],DateMs) and removed['deletedBy']=='u' and removed['deleteBatchId']
                    assert removed==dict(uploaded,deletedAt=removed['deletedAt'],deletedBy='u',
                                         deleteBatchId=removed['deleteBatchId'])
                    status,_,bytes_after_delete=request('GET','/api/attachment/download/'+uploaded['_id']+'?raw=1',token=token)
                    assert status==200 and bytes_after_delete==upload_bytes
                    event,=client.command({'find':'activities','filter':dict(attachmentId=uploaded['_id'],
                        activityType='deleteAttachment')})['cursor']['firstBatch']
                    assert event['userId']=='u'
                    history,=removal_history(uploaded['_id'])
                    verify_removal_hash(history)
                    assert history['cardId']=='brow-sort' and history['userId']=='u'
                    assert history['batchId']==removed['deleteBatchId']
                    assert history['previousContent']==dict(deleted=False,name=uploaded['name'])
                    print('PASS: native upload and native selection deletion retain the attachment metadata and bytes')
                    client.command({'delete':'cards','deletes':[dict(q={'_id':'brow-sort'},limit=1)]})
                    client.command({'delete':'lists','deletes':[dict(q={'_id':'brow-list'},limit=1)]})

                profile_response=request('GET',board_url)
                assert profile_response[0]==200, (profile_response[0], profile_response[1].get('Content-Language'))
                assert b'dir="rtl"' in profile_response[2] and b'lang="ar"' in profile_response[2], profile_response[1].get('Content-Language')
                assert profile_response[1]['Content-Language']=='ar'
                assert b'dir="rtl"' not in request('GET',board_url+'&lang=fi')[2]
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),u={'$set':{'profile.language':'fi'}})]})
                profile_response=request('GET',board_url)
                assert b'dir="rtl"' not in profile_response[2] and profile_response[1]['Content-Language']=='fi'
                assert client.find('users','u')[0]['profile']==dict(language='fi',retained=Long(9007199254740993))
                assert len(client.find('users','u')[0]['services']['resume']['loginTokens'])==1,'Private browser session became a Meteor bearer'
                tokens=['fixture-first-rest-token','fixture-second-rest-token','fixture-third-rest-token']
                records=[dict(hashedToken=base64.b64encode(hashlib.sha256(raw.encode()).digest()).decode(),when=now)
                         for raw in tokens]
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),u={'$set':{'services.resume.loginTokens':records}})]})
                assert request('POST','/users/logout',{},tokens[0])[0]==200
                assert request('GET','/api/user',token=tokens[0])[0]==401
                assert client.find('users','u')[0]['services']['resume']['loginTokens']==records[1:]
                assert request('GET','/api/user',token=tokens[1])[0]==200
                assert request('GET',board_url)[0]==200
                assert request('POST','/users/logout',dict(all=True),tokens[1])[0]==200
                assert client.find('users','u')[0]['services']['resume']['loginTokens']==[]
                for raw in tokens[1:]:
                    assert request('GET','/api/user',token=raw)[0]==401
                assert request('GET',board_url)[0]==404
                print('PASS: shared REST logout preserves other sessions by default and revokes all on request')
                restart_token='fixture-restart-token'
                restart_record=dict(hashedToken=base64.b64encode(hashlib.sha256(restart_token.encode()).digest()).decode(),when=now)
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),u={'$set':{'services.resume.loginTokens':[restart_record]}})]})
                assert request('GET','/api/user',token=restart_token)[0]==200
                stop();app=start('1')
                assert request('GET','/api/user',token=restart_token)[0]==200,'API token did not survive adapter restart'
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),u={'$set':{'services.resume.loginTokens':[]}})]})
                assert request('GET','/api/user',token=restart_token)[0]==401
                target_token='fixture-delete-target-token'
                target_hash=base64.b64encode(hashlib.sha256(target_token.encode()).digest()).decode()
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),
                    u={'$set':{'services.resume.loginTokens':[dict(hashedToken=target_hash,when=now)]}})]})
                assert request('GET','/api/user',token=target_token)[0]==200
                admin_token='fixture-site-admin-token'
                admin_hash=base64.b64encode(hashlib.sha256(admin_token.encode()).digest()).decode()
                client.command({'insert':'users','documents':[dict(_id='fixture-admin',username='fixture-admin',isAdmin=True,
                    services=dict(password=password,resume=dict(loginTokens=[dict(hashedToken=admin_hash,when=now)])))]})
                client.command({'insert':'users','documents':[dict(_id='ownership-target',username='ownership-target')]})
                owned_member=dict(userId='ownership-target',isAdmin=True,isActive=True)
                ordinary_members=[dict(userId='ownership-target',isAdmin=False,isActive=True),
                                  dict(userId='fixture-admin',isAdmin=True,isActive=True)]
                client.command({'insert':'boards','documents':[
                    dict(_id='ownership-owned',title='Owned',members=[owned_member]),
                    dict(_id='ownership-ordinary',title='Ordinary',members=ordinary_members)]})
                ownership=dict(action='takeOwnership')
                assert request('PUT','/api/users/ownership-target',ownership,target_token)[0]==403
                status,_,body=request('PUT','/api/users/ownership-target',ownership,admin_token)
                assert status==200 and json.loads(body)==[dict(_id='ownership-owned',title='Owned')],(status,body)
                assert client.find('boards','ownership-owned')[0]['members']==[dict(owned_member,userId='fixture-admin')]
                assert client.find('boards','ownership-ordinary')[0]['members']==ordinary_members
                status,_,body=request('PUT','/api/users/ownership-target',ownership,admin_token)
                assert status==200 and json.loads(body)==[]
                client.command({'delete':'boards','deletes':[dict(q={'_id':{'$in':['ownership-owned','ownership-ordinary']}},limit=0)]})
                client.command({'delete':'users','deletes':[dict(q={'_id':'ownership-target'},limit=1)]})
                print('PASS: shared REST ownership transfer preserves ordinary memberships')
                issue='/api/createtoken/u'
                assert request('POST',issue,dict(reason='test'))[0]==401
                assert request('POST',issue,dict(reason='test'),target_token)[0]==403
                assert request('POST',issue,dict(reason='  '),admin_token)[0]==400
                assert request('POST','/api/createtoken/missing',dict(reason='test'),admin_token)[0]==404
                status,_,body=request('POST',issue,dict(reason='  Regression audit  '),admin_token)
                issued=json.loads(body)
                assert status==200 and issued['_id']=='u',(status,body)
                assert request('GET','/api/user',token=issued['authToken'])[0]==200
                reason='restCreateToken: Regression audit'
                audit=client.command({'find':'impersonatedUsers','filter':dict(reason=reason)})['cursor']['firstBatch']
                assert len(audit)==1 and audit[0]['adminId']=='fixture-admin' and audit[0]['userId']=='u'
                assert isinstance(audit[0]['createdAt'],type(now)) and 'authToken' not in audit[0]
                before=client.find('users','u')[0]['services']['resume']['loginTokens']
                with sqlite3.connect(database) as con:
                    physical=con.execute("SELECT table_name FROM _ferretdb_collections WHERE name='impersonatedUsers'").fetchone()[0]
                    con.execute(f'CREATE TRIGGER issue_audit_fail BEFORE INSERT ON "{physical}" '
                                "BEGIN SELECT RAISE(ABORT,'fixture audit failure'); END")
                try:
                    assert request('POST',issue,dict(reason='Rollback audit'),admin_token)[0]!=200
                    assert client.find('users','u')[0]['services']['resume']['loginTokens']==before
                finally:
                    with sqlite3.connect(database) as con:
                        con.execute('DROP TRIGGER issue_audit_fail')
                issued_hash=base64.b64encode(hashlib.sha256(issued['authToken'].encode()).digest()).decode()
                assert request('POST','/api/deletetoken',dict(userId='u',token=issued_hash),admin_token)[0]==200
                print('PASS: admin issuance requires a reason, records a typed audit and rolls back on audit failure')
                revoked_token='fixture-revoke-one'
                revoked_hash=base64.b64encode(hashlib.sha256(revoked_token.encode()).digest()).decode()
                client.command({'update':'users','updates':[dict(q=dict(_id='u'),u={'$push':{
                    'services.resume.loginTokens':dict(hashedToken=revoked_hash,when=now)}})]})
                assert request('GET','/api/user',token=revoked_token)[0]==200
                revoke='/api/deletetoken'
                assert request('POST',revoke,dict(userId='u',token=revoked_hash),target_token)[0]==403
                assert request('POST',revoke,dict(userId='u',token=revoked_token),admin_token)[0]==200
                assert request('GET','/api/user',token=revoked_token)[0]==200
                status,_,body=request('POST',revoke,dict(userId='missing'),admin_token)
                assert status==404 and json.loads(body)=={'error':'User not found'}
                status,_,body=request('POST',revoke,dict(userId='u',token=revoked_hash),admin_token)
                assert status==200 and revoked_hash.encode() not in body
                assert request('GET','/api/user',token=revoked_token)[0]==401
                assert request('GET','/api/user',token=target_token)[0]==200
                print('PASS: admin revokes a specific stored hash and preserves other sessions')
                people_login = request('POST', '/sign-in',
                    urlencode(dict(username='fixture-admin', password='test-password')))
                assert 'Set-Cookie' not in people_login[1]
                people_session = signed_in(people_login)
                people_url='/admin/people?sessionId='+people_session
                def check_people_flag(kind,expected):
                    status,headers,page=request('GET',people_url)
                    assert status==200 and 'Set-Cookie' not in headers
                    assert b'unknown private fixture field' not in page
                    flag=(kind+'SyncMembersFromAuth').encode()
                    marker=b'data-feature="'+flag+b'"'
                    assert marker+(b' checked' if expected else b'')+b'>' in page
                # Organization administration does not confer site directory access.
                account=client.find('users','u')[0]
                try:
                    client.command({'update':'users','updates':[dict(q={'_id':'u'},
                        u={'$set':{'orgs':[dict(orgId='group',isAdmin=True)]}})]})
                    for query in ('','?filter=authenticationMethod&value=private-probe'):
                        assert request('GET','/api/users'+query,token=target_token)[0]==403
                        status,headers,body=request('GET','/api/users'+query,token=admin_token)
                        assert status==200 and 'no-store' in headers['Cache-Control'],(status,body[:120])
                        assert any(u['_id']=='fixture-admin' for u in json.loads(body))
                        assert all(set(u)=={'_id','username'} for u in json.loads(body))
                finally:
                    restore={'$set':{'orgs':account['orgs']}} if 'orgs' in account else {'$unset':{'orgs':''}}
                    client.command({'update':'users','updates':[dict(q={'_id':'u'},u=restore)]})
                print('PASS: PeopleBleed excludes organization admins from the site directory')
                assert request('GET','/admin/people')[0]==302
                for group in ['org','team']:
                    endpoint='/api/admin/'+group+'s'
                    assert request('GET',endpoint)[0]==401
                    assert request('GET',endpoint,token=target_token)[0]==403
                    assert json.loads(request('GET',endpoint,token=admin_token)[2])==[]
                    client.command({'create':group})
                    row={'_id':'group',group+'DisplayName':'Example',group+'ShortName':'example',
                         group+'SharedTemplates':True,'unknown':'unknown private fixture field'}
                    client.command({'insert':group,'documents':[row]})
                    status,_,body=request('GET',endpoint,token=admin_token)
                    assert status==200 and json.loads(body)==[{
                        '_id':'group',group+'DisplayName':'Example',group+'ShortName':'example',
                        group+'SharedTemplates':True,group+'PropagateMembersToBoards':False,
                        group+'SyncMembersFromAuth':False}],(status,body)
                    assert client.find(group,'group')[0]==row
                    check_people_flag(group,False)
                    bulk_features=endpoint+'/features'
                    flag=group+'SyncMembersFromAuth'
                    assert request('PUT',bulk_features,dict(field=flag,value=True),target_token)[0]==403
                    assert json.loads(request('PUT',bulk_features,dict(field='unknown',value=True),admin_token)[2])==dict(error='invalid-field')
                    assert request('PUT',bulk_features,dict(field=flag,value='false'),admin_token)[0]==400
                    assert client.find(group,'group')[0]==row
                    client.command({'insert':group,'documents':[dict(_id='other',counter=Long(9007199254740993))]})
                    for enabled in [True,False]:
                        status,_,body=request('PUT',bulk_features,dict(field=flag,value=enabled),admin_token)
                        assert status==200 and json.loads(body)==dict(updated=2),(status,body)
                        assert client.find(group,'group')[0]==dict(row,**{flag:enabled})
                        other=client.find(group,'other')[0]
                        assert other[flag] is enabled and isinstance(other['counter'],Long)
                        check_people_flag(group,enabled)
                    for enabled in [True,False]:
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('groupId')=='group' and data.get('feature')==flag)
                        if enabled: payload['enabled']='1'
                        status,headers,_=request('POST','/admin/people',urlencode(payload))
                        assert status==303 and headers['Location'].startswith('/admin/people?'),(status,headers)
                        check_people_flag(group,enabled)
                        assert client.find(group,'group')[0][flag] is enabled
                for group,other_group in [('org','team'),('team','org')]:
                    flag=group+'SyncMembersFromAuth'
                    for enabled in [True,False]:
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-feature-bulk' and data.get('feature')==flag)
                        payload['enabled']='1' if enabled else '0'
                        assert request('POST','/admin/people',urlencode(payload))[0]==303
                        assert client.find(group,'group')[0][flag] is enabled
                        assert client.find(group,'other')[0][flag] is enabled
                        assert client.find(other_group,'group')[0][other_group+'SyncMembersFromAuth'] is False
                original_board=client.find('boards','b')[0]
                for group,bulk in [('org',False),('team',True)]:
                    group_list=group+'s'
                    group_links=['legacy group label',False,None,{group+'Id':'group','isActive':True}]
                    flag=group+'PropagateMembersToBoards'
                    client.command({'update':'users','updates':[{'q':{'_id':'fixture-admin'},
                        'u':{'$set':{group_list:group_links}}}]})
                    client.command({'update':'boards','updates':[{'q':{'_id':'b'},
                        'u':{'$set':{'type':'board',group_list:group_links}}}]})
                    endpoint='/api/admin/'+group_list+('/features' if bulk else '/group/features')
                    for enabled in [True,True,False]:
                        payload=dict(field=flag,value=enabled) if bulk else {flag:enabled}
                        assert request('PUT',endpoint,payload,admin_token)[0]==200
                        members=client.find('boards','b')[0]['members']
                        grants=[m for m in members if m['userId']=='fixture-admin']
                        assert len(grants)==1 and grants[0]['grantedBy']==[group+':group'],grants
                        assert all(m in members for m in original_board['members'])
                        assert client.find('boards','b')[0][group_list]==group_links
                        assert client.find('users','fixture-admin')[0][group_list]==group_links
                    client.command({'update':'boards','updates':[{'q':{'_id':'b'},
                        'u':{'$set':{'members':original_board['members']},'$unset':{group_list:''}}}]})
                    client.command({'update':'users','updates':[{'q':{'_id':'fixture-admin'},
                        'u':{'$unset':{group_list:''}}}]})
                print('PASS: individual and bulk REST propagation add grants without duplicating or removing memberships')
                for group in ['org','team']:
                    def create_group(display_name,short_name):
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-create' and data.get('groupKind')==group)
                        return request('POST','/admin/people',urlencode(dict(payload,displayName=display_name,
                                                                              shortName=short_name)))[0]
                    assert create_group('','new-short')==400
                    assert create_group('New Group','new-short')==303
                    assert create_group('Different Group','new-short')==400
                    groups=json.loads(request('GET','/api/admin/'+group+'s',token=admin_token)[2])
                    added=[row for row in groups if row.get(group+'ShortName')=='new-short']
                    assert len(added)==1 and added[0][group+'DisplayName']=='New Group'
                    group_id=added[0]['_id']
                    def rename_group(display_name,short_name):
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-rename' and data.get('groupId')==group_id)
                        return request('POST','/admin/people',urlencode(dict(payload,displayName=display_name,
                                                                              shortName=short_name)))[0]
                    before=client.find(group,group_id)[0]
                    assert rename_group('Renamed Group','example')==400
                    assert client.find(group,group_id)[0]==before
                    assert rename_group('Renamed Group','renamed-short')==303
                    assert client.find(group,group_id)[0]==dict(before,**{
                        group+'DisplayName':'Renamed Group',group+'ShortName':'renamed-short'})
                    def add_group_member(username):
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-member-add' and data.get('groupId')==group_id)
                        return request('POST','/admin/people',urlencode(dict(payload,username=username)))[0]
                    board_before=client.find('boards','b')[0]['members']
                    grant=group+':'+group_id
                    client.command({'update':group,'updates':[{'q':{'_id':group_id},
                        'u':{'$set':{group+'PropagateMembersToBoards':True}}}]})
                    client.command({'update':'boards','updates':[{'q':{'_id':'b'},
                        'u':{'$set':{'type':'board',group+'s':[{group+'Id':group_id,'isActive':True}]}}}]})
                    assert add_group_member('missing-group-user')==400
                    for attempt in range(2):
                        assert add_group_member('fixture-admin')==303
                    linked=client.find('users','fixture-admin')[0][group+'s']
                    assert linked==[{group+'Id':group_id,group+'DisplayName':'Renamed Group'}],linked
                    propagated=client.find('boards','b')[0]['members']
                    assert propagated==board_before+[dict(userId='fixture-admin',isActive=True,grantedBy=[grant])],propagated
                    legacy_memberships=['legacy group label',False,None,
                                        {group+'Id':'legacy-group','counter':Long(9007199254740993)}]
                    direct=dict(userId='fixture-admin',isActive=True,isReadOnly=True)
                    admin_member=dict(userId='fixture-admin',isActive=True,isReadOnly=False,isAdmin=True)
                    inactive=dict(direct,isActive=False,grantedBy=[])
                    for derived,after in [(dict(direct,grantedBy=[grant,'team:other']),
                                           dict(direct,grantedBy=['team:other'])),
                                          (dict(direct,grantedBy=[grant,grant]),inactive),
                                          (dict(admin_member,grantedBy=[grant]),admin_member),
                                          (dict(admin_member,grantedBy=[grant,'org:other']),
                                           dict(admin_member,grantedBy=['org:other'])),
                                          (direct,direct),
                                          (dict(direct,isActive=False),dict(direct,isActive=False)),
                                          (dict(direct,grantedBy=[grant]),inactive)]:
                        assert add_group_member('fixture-admin')==303
                        client.command({'update':'users','updates':[{'q':{'_id':'fixture-admin'},
                            'u':{'$set':{group+'s':[{group+'Id':group_id}]+legacy_memberships}}}]})
                        page=request('GET',people_url)[2]
                        assert b'<ul class="group-members"><li>fixture-admin' in page
                        set_card_membership(board_before+[derived])
                        parser=Forms()
                        parser.feed(page.decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-member-remove' and data.get('groupId')==group_id)
                        # A concurrent removal may have dropped the group
                        # link but left an active board grant behind.
                        if derived.get('grantedBy')==[grant,grant]:
                            client.command({'update':'users','updates':[dict(q={'_id':'fixture-admin'},
                                u={'$set':{group+'s':legacy_memberships}})]})
                        assert request('POST','/admin/people',urlencode(payload))[0]==303
                        remaining=client.find('users','fixture-admin')[0][group+'s']
                        assert remaining==legacy_memberships,remaining
                        assert isinstance(remaining[-1]['counter'],Long)
                        actual=client.find('boards','b')[0]['members']
                        assert actual==board_before+[after],(group,derived,after,actual,board_before)
                        assert request('POST','/admin/people',urlencode(payload))[0]==403
                    assert add_group_member('fixture-admin')==303
                    assert client.find('boards','b')[0]['members']==board_before+[dict(direct,grantedBy=[grant])]
                    # Check actual HTTP access with a non-site-admin token.
                    # The same session must lose access and regain it on rejoin.
                    set_card_membership([admin_member])
                    def board_status():
                        return request('GET','/api/boards/b',token=target_token)[0]
                    assert board_status()==403
                    for attempt in range(2):
                        assert add_group_member('user')==303
                        assert board_status()==200
                        parser=Forms()
                        parser.feed(request('GET',people_url)[2].decode())
                        payload=next(data for path,data in parser.forms if path=='/admin/people' and
                                     data.get('action')=='group-member-remove' and data.get('groupId')==group_id and
                                     data.get('userId')=='u')
                        assert request('POST','/admin/people',urlencode(payload))[0]==303
                        assert board_status()==403
                        assert client.find('boards','b')[0]['members']==[
                            admin_member,dict(userId='u',isActive=False,grantedBy=[])]
                    client.command({'update':'boards','updates':[{'q':{'_id':'b'},
                        'u':{'$set':{'members':board_before},'$unset':{group+'s':''}}}]})
                    client.command({'update':'users','updates':[{'q':{'_id':'fixture-admin'},
                        'u':{'$unset':{group+'s':''}}}]})
                print('PASS: GroupGrantBleed revokes sole grants, preserves admins and direct access, and reactivates returning members')
                print('PASS: People forms assign existing users to organizations and teams without duplicates')
                print('PASS: People forms create and rename organizations and teams and reject duplicate short names')
                print('PASS: native People forms save individual and bulk organization and team feature flags')
                if os.environ.get('WELITE_UI')=='1':
                    subprocess.run([os.environ.get('NODE','node'),str(root/'tests/people.js'),
                                    f'http://localhost:{http_port}'+people_url],input=admin_token,text=True,check=True)
                print('PASS: shared bulk feature updates are admin-gated and preserve unrelated BSON')
                print('PASS: shared People list routes project names and boolean flags only for site administrators')
                member_path='/api/boards/b/members/fixture-admin'
                assert request('POST','/api/boards/b/members/u/remove',dict(action='remove'),target_token)[0]==409
                assert request('POST',member_path+'/add',dict(action='add',role='readOnly'),target_token)[0]==200
                def fixture_member():
                    return next(m for m in client.find('boards','b')[0]['members'] if m['userId']=='fixture-admin')
                assert fixture_member()['isActive'] is True and fixture_member()['isReadOnly'] is True
                assert request('POST',member_path+'/remove',dict(action='remove'),target_token)[0]==200
                assert fixture_member()['isActive'] is False and fixture_member()['isAdmin'] is False
                assert request('POST',member_path+'/remove',dict(action='remove'),target_token)[0]==404
                assert request('POST',member_path+'/add',dict(action='add',role='normal'),target_token)[0]==200
                assert fixture_member()['isActive'] is True and fixture_member()['isReadOnly'] is False
                print('PASS: shared REST membership guards the last admin and reactivates inactive members with new roles')
                response=request('DELETE','/api/users/u',token=target_token)
                assert response[0]==403 and client.find('users','u')
                response=request('DELETE','/api/users/u',token=admin_token)
                assert response[0]==200 and json.loads(response[2])=={'_id':'u'},response
                assert not client.find('users','u')
                assert request('GET','/api/user',token=target_token)[0]==401
                response=request('DELETE','/api/users/u',token=admin_token)
                assert response[0]==404 and json.loads(response[2])=={'error':'User not found'},response
                print('PASS: REST user deletion requires site administration and invalidates the deleted account bearer')
                assert not shadow.exists(),'A normalized public database shadowed the shared file'
                with sqlite3.connect(database) as con:assert con.execute("SELECT type FROM sqlite_master WHERE name='users'").fetchone()==('view',)
                stop()
                native=out/'native';native_file=native/'local/files/db/wekan.db';native_file.parent.mkdir(parents=True)
                with sqlite3.connect(native_file) as con:con.execute('CREATE TABLE users(id TEXT PRIMARY KEY)')
                app=start('1',native)
                assert request('GET','/')[0]==404
                with sqlite3.connect(native_file) as con:
                    assert con.execute("SELECT name FROM sqlite_master WHERE type='table'").fetchall()==[('users',)]
                print('PASS:',backend,'canonical existing shared HTTP activation, no shadow, Mongo/HTTP changes, BSON, private web session, API restart and shared revocation')
            finally:
                stop();server.terminate();server.wait(timeout=10)
