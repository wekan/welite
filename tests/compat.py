"""Run WeKan's actual optional API middleware against a disposable WeLite."""
import argparse
import json
import os
from pathlib import Path
import sqlite3
import subprocess

from routepol import registrations, requirements, audit
import view

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('wekan', nargs='?', type=Path, default=ROOT.parents[2])
parser.add_argument('--write', action='store_true', help='regenerate the observed handler map')
args = parser.parse_args()
routes = registrations((ROOT/'src/wlhttp.lpr').read_text())
policies = requirements()
assert not audit(routes, policies)
catalog = ROOT/'security/compat.json'


def run(request, auth, board_id, lane, list_id, card_id, db_path, cookie_value):
    def login(name):
        response = request('POST', '/users/login', {'username': name, 'password': 'test-password'})
        assert response[0] == 200
        return json.loads(response[2])

    former = login('worker')
    user = former['id']
    base = '/api/boards/'+board_id
    members = base+'/members/'+user
    for action in ('add', 'remove'):
        status, _, reply, _ = request('POST', members+'/'+action, {'action': action}, headers=auth, as_json=True)
        assert status == 200, (action, status, reply)
        token = {'Authorization': 'Bearer '+former['token']}
        for url, key in [('/api/user?include=boards','boardId'), ('/api/users/'+user+'/boards','_id')]:
            code, headers, body, _ = request('GET', url, headers=token)
            assert code == 200 and 'no-store' in headers['Cache-Control'], (url,code)
            rows = json.loads(body)
            if isinstance(rows, dict):
                rows = rows['boards']
                assert all(set(row) == {'boardId'} for row in rows)
            assert any(row[key] == board_id for row in rows) == (action == 'add')
    with sqlite3.connect(db_path) as db:
        assert db.execute('SELECT isActive FROM board_members WHERE boardId=? AND userId=?',
                          (board_id,user)).fetchone() == (0,)
    assert request('GET', base+'/members', headers=token)[0] == 403
    assert request('GET', '/api/compat/github/user', headers=auth)[0] == 404
    print('PASS: membership removal hides the board in both discovery responses')
    # Independent boards exercise automatic Open and Closed list creation
    # for both adapters, regardless of which one runs first.
    repos = {}
    for key in ('github', 'gitea'):
        code, _, data, _ = request('POST', '/api/boards', {'title': key}, headers=auth, as_json=True)
        assert code == 200, (code,data)
        repo = repos[key] = json.loads(data)['_id']
        code, _, data, _ = request('PUT','/api/boards/'+repo+'/labels',
                                    {'label': {'name':'Demo','color':'green'}},headers=auth,as_json=True)
        assert code == 200, (code,data)
    reader = login('silent')
    for board in [board_id, *repos.values()]:
        code, _, data, _ = request('POST', '/api/boards/'+board+'/members/'+reader['id']+'/add',
                                   {'action':'add','role':'readonly'}, headers=auth, as_json=True)
        assert code == 200, (code,data)
    case = dict(repos=repos, board=board_id, list=list_id, card=card_id, port=request.port,
                owner=auth['Authorization'].split()[1], former=former['token'], reader=reader['token'], routes=routes)
    result = subprocess.run([os.environ.get('NODE','node'), '--experimental-vm-modules',
                             ROOT/'tests/compat.mjs', args.wekan.resolve()],
                            input=json.dumps(case), stdout=subprocess.PIPE, text=True, check=True)
    observed = json.loads(result.stdout)
    assert observed['github']['routes'] == observed['gitea']['routes']
    for api in observed.values():
        for name, targets in api['routes'].items():
            api['routes'][name] = {key: routes[key] for key in targets}
    if args.write:
        observations.append(observed)
    else:
        assert observed == json.loads(catalog.read_text()), 'Review the compatibility handler map'
    print('PASS:', sum(len(api['routes']) for api in observed.values()), 'adapter routes match native REST policies')


if __name__ == '__main__':
    observations = []
    view.main(run)
    if args.write:
        assert observations and all(result == observations[0] for result in observations)
        catalog.write_text(json.dumps(observations[0], indent=2)+'\n')
