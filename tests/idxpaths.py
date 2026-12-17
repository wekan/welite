"""Exercise FerretDB index predicates through WeLite's linked and CLI SQLite."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]


def quote(text):
    return "'" + text.replace("'", "''") + "'"


with tempfile.TemporaryDirectory(prefix='wlindex-', dir=os.environ['TMPDIR']) as directory:
    tmp = Path(directory)
    for backend in ('linked', 'cli'):
        out = tmp / backend
        out.mkdir()
        env = os.environ.copy()
        env.pop('WELITE_SQLITE_EXT', None)
        flags = [env.get('FPC', 'fpc'), '-B', '-Fu' + str(root / 'src'), '-FU' + str(out), '-FE' + str(out)]
        if backend == 'cli':
            extension = out / 'wlfunc.so'
            subprocess.run(flags + ['-Cg', '-dWLSQLEXT', '-o' + str(extension), root / 'src/wlfunc.lpr'], check=True)
            env['WELITE_SQLITE_EXT'] = str(extension)
            flags.append('-dWLDB_CLI')
        subprocess.run(flags + [root / 'tests/sjsql.lpr'], check=True)

        def check(function, document, paths, expected):
            raw = "wl_sjson(" + quote(json.dumps(document)) + ",'','{}')"
            sql = 'SELECT ferret_' + function + '(' + raw + ',' + ','.join(map(quote, paths)) + ');'
            result = subprocess.check_output([out / 'sjsql', out / 'test.db', 'query'],
                                             input=sql, text=True, env=env, timeout=10)
            assert json.loads(result) == expected, (backend, sql, result)

        for doc, path, present in [
            ({}, 'a', 0), ({'a': None}, 'a', 1), ({'a': []}, 'a', 1),
            ({'a': []}, 'a.b', 0), ({'a': [{}, {'b': False}]}, 'a.b', 1),
            ({'a': [{'b': 1}, {}]}, 'a.1.b', 0),
            ({'services': {'ldap': {'id': 'user'}}}, 'services.ldap.id', 1),
        ]:
            check('has_sparse_index_key', doc, [path], [[str(present)]])
        check('has_sparse_index_key', {'b': 0}, ['a', 'b'], [['1']])
        check('validate_compound_index_paths', {'a': [1], 'b': [2]}, ['a', 'b'], [])
        check('validate_compound_index_paths', {'a': [{'b': [1]}, {'c': [2]}]}, ['a.b', 'a.c'], [['1']])
        check('validate_compound_index_paths', {'a': [{}, {'b': [], 'c': []}]}, ['a.b', 'a.c'], [])
        check('validate_numeric_index_path', {'a': [{'0': 2}]}, ['a.0'], [])
        check('validate_numeric_index_path', {'a': [{'1': 2}]}, ['a.1'], [['1']])
        print(backend, 'index predicates passed')
