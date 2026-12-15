"""Read-only WeKan data folders: reader harness and HTML4 pages, linked and CLI SQLite.

The databases are written by a real FerretDB v1 (FERRETDB, default the parent
.tools/ferretdb-test/ferretdb) into WeKan's files/db layout; without one, the
FerretDB-written dumps in tests/wkdir/ are loaded instead. One domain's FerretDB
keeps running during the first half, so the reader is checked against a live WAL
database as well as a stopped one. Nothing in the data folders may change.
Set WELITE_WKDIR_PLAYWRIGHT to the absolute path of a Playwright package with
a browser installed to run the no-JavaScript grain check. Set WELITE_WKDIR_BROWSER
to chromium or firefox to select another engine (default: webkit). Set
WELITE_WKDIR_VIEWPORT to WIDTHxHEIGHT to change the default 320x480 viewport.
With FerretDB, WELITE_TEST_LARGE_GRID=1 tests a download above 64 MiB and
WELITE_TEST_LARGE_GRID=wide tests a download above 2 GiB.
WELITE_TEST_SHORT_SIDECARS=1 requires short-name FerretDB and both SQLite builds.
"""
from contextlib import contextmanager
import hashlib
import html
import http.client
import json
import os
import re
import shlex
import shutil
import socket
import struct
import zlib
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path
from urllib.parse import urlencode, urlsplit, parse_qs

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wkfix  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
FPC = os.environ.get('FPC', 'fpc')
RUNNER = shlex.split(os.environ.get('WELITE_WKDIR_RUNNER', ''))


def command(binary, *args):
    if os.name == 'nt':
        binary = binary.with_suffix('.exe')
    return [*RUNNER, str(binary), *args]


def compile_program(source, out, flags):
    out.mkdir(parents=True, exist_ok=True)
    result = subprocess.run([FPC, *flags, '-B', '-Fu' + str(ROOT / 'src'), '-FU' + str(out), '-FE' + str(out), str(source)],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    assert result.returncode == 0, result.stdout


def snapshot(*folders):
    """Every file under the WeKan folders: name -> (size, sha256). SHM is SQLite's lock memory."""
    state = {}
    for folder in folders:
        for path in sorted(folder.rglob('*')):
            if path.name.startswith('.ferret'):
                continue
            if path.is_symlink():
                state[str(path)] = ('link', os.readlink(path))
            elif path.is_file():
                if path.name.endswith(('-shm', '.shm')):
                    digest = 'shm'
                else:
                    checksum = hashlib.sha256()
                    with path.open('rb') as source:
                        for chunk in iter(lambda: source.read(1024 * 1024), b''):
                            checksum.update(chunk)
                    digest = checksum.hexdigest()
                state[str(path)] = (path.stat().st_size if digest != 'shm' else 0, digest)
            else:
                state[str(path)] = ('dir',)
    return state


def port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


def make_tree(tmp, ferret):
    """Weddy-style root with domains, a Docker-style root and a Snap-style files root."""
    weddy, single, snap = tmp / 'weddy', tmp / 'single', tmp / 'snap' / 'files'
    running = wkfix.make(weddy / 'domains' / 'one.example', 'one', ferret, keep_running=bool(ferret))
    wkfix.make(weddy / 'domains' / 'two.example', 'two', ferret)
    wkfix.make(single, 'two', ferret)
    # Snap: WRITABLE_PATH=$SNAP_COMMON/files is the files folder itself (models/lib/filesRoot.js).
    snap.mkdir(parents=True)
    wkfix.write_from_dump('two', snap / 'db')
    (snap / 'attachments').mkdir()
    # Malformed and missing databases.
    broken = weddy / 'domains' / 'broken.example' / 'files' / 'db'
    broken.mkdir(parents=True)
    (broken / 'wekan.sqlite').write_bytes(b'not a database at all' * 100)
    corrupt = weddy / 'domains' / 'corrupt.example' / 'files' / 'db'
    corrupt.mkdir(parents=True)
    (corrupt / 'wekan.sqlite').write_bytes(b'SQLite format 3\0' + b'\xff' * 8192)
    plain = weddy / 'domains' / 'plain.example' / 'files' / 'db'
    plain.mkdir(parents=True)
    import sqlite3
    con = sqlite3.connect(plain / 'wekan.sqlite')
    con.execute('CREATE TABLE boards(id TEXT)')
    con.commit()
    con.close()
    (weddy / 'domains' / 'nodb.example' / 'files' / 'attachments').mkdir(parents=True)
    # Not domains: an invalid name and a symbolic link to another domain.
    (weddy / 'domains' / 'Bad_Name' / 'files' / 'db').mkdir(parents=True)
    os.symlink(weddy / 'domains' / 'two.example', weddy / 'domains' / 'link.example', target_is_directory=True)
    with zipfile.ZipFile(weddy / 'Example board.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.writestr('wekan.json', json.dumps({
            'title': 'Export <title>', 'description': 'Export & description',
            'swimlanes': [{'_id': 'lane2', 'title': 'Later lane', 'sort': 2},
                          {'_id': 'lane', 'title': 'Export lane', 'sort': 1}],
            'lists': [{'_id': 'list2', 'title': 'Later list', 'swimlaneId': 'lane2', 'sort': 2},
                      {'_id': 'list', 'title': 'Export list', 'sort': 1}],
            'cards': [{'_id': 'export-card', 'title': 'Export card', 'description': '<script>unsafe</script>',
                       'listId': 'list', 'swimlaneId': 'lane', 'labelIds': ['label'],
                       'members': ['member'], 'assignees': ['assigned', 'unresolved'], 'customFields': [{'_id': 'field', 'value': 'Blue & red'}]},
                      {'_id': 'later', 'title': 'Later card', 'listId': 'list2', 'swimlaneId': 'lane2'},
                      {'_id': 'archived', 'title': 'Archived export card', 'listId': 'list', 'archived': True}],
            'attachments': [
                {'cardId': 'export-card', 'name': 'Example.png'},
                {'cardId': 'export-card', 'name': 'Renamed.txt', 'archivePath': 'attachments/custom.txt'},
                {'cardId': 'export-card', 'name': 'ambiguous.txt'},
                {'cardId': 'other', 'name': 'ambiguous.txt'},
                {'cardId': 'export-card', 'name': 'ambiguous-1.txt'},
                {'cardId': 'other', 'name': 'other-only.txt'},
            ],
            'labels': [{'_id': 'label', 'name': 'Export <label>', 'color': 'green'}],
            'users': [{'_id': 'member', 'username': 'member-account', 'profile': {'fullname': 'Member <name>'}},
                      {'_id': 'assigned', 'username': 'assigned-account'},
                      {'_id': 'author', 'username': 'comment-author'}],
            'customFields': [{'_id': 'field', 'name': 'Export field', 'type': 'text'}],
            'checklists': [{'_id': 'check', 'cardId': 'export-card', 'title': 'Export checklist'}],
            'checklistItems': [
                {'checklistId': 'check', 'cardId': 'export-card', 'title': 'Done', 'isFinished': True},
                {'checklistId': 'check', 'cardId': 'other', 'title': 'Foreign checklist item'},
            ],
            'comments': [{'cardId': 'export-card', 'userId': 'author', 'text': 'Export <comment>'},
                         {'cardId': 'other', 'text': 'Foreign comment'}],
        }))
        archive.writestr('attachments/Example.png', wkfix.PNG)
        archive.writestr('attachments/custom.txt', b'custom contents')
        archive.writestr('attachments/ambiguous.txt', b'ambiguous contents')
        archive.writestr('attachments/ambiguous-1.txt', b'ambiguous numbered contents')
        archive.writestr('attachments/other-only.txt', b'other contents')
    with zipfile.ZipFile(weddy / 'invalid.zip', 'w') as archive:
        archive.writestr('wekan.json', '{"title":"Invalid","cards":[]}')
        archive.writestr('attachments/../escape.txt', 'invalid')
    with zipfile.ZipFile(weddy / 'large-export.zip', 'w') as archive:
        archive.writestr('wekan.json', '{"title":"Large export","cards":[]}')
        with archive.open('attachments/large.bin', 'w') as payload:
            for _ in range(65):
                payload.write(b'x' * (1024 * 1024))
    bad_crc = weddy / 'bad-crc.zip'
    with zipfile.ZipFile(bad_crc, 'w') as archive:
        archive.writestr('wekan.json', '{"title":"Stored CRC","cards":[]}')
        archive.writestr('attachments/damaged.bin', b'ORIGINAL-CONTENT')
    bad_crc.write_bytes(bad_crc.read_bytes().replace(b'ORIGINAL-CONTENT', b'MODIFIED-CONTENT'))
    with zipfile.ZipFile(weddy / 'grain.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.writestr('metadata', b'grain metadata')
        archive.write(snap / 'db/wekan.sqlite', 'data/files/db/wekan.sqlite')
    wkfix.write_from_dump('one', tmp / 'grain-fixture')
    with zipfile.ZipFile(weddy / 'grain-files.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.write(tmp / 'grain-fixture/wekan.sqlite', 'data/files/db/wekan.sqlite')
        archive.writestr('data/files/attachments/a1.txt', wkfix.TEXT)
        archive.writestr('data/files/attachments/a2-original-photo.png', wkfix.PNG)
        archive.writestr('data/files/avatars/a2-original-photo.png', wkfix.PNG)
        archive.writestr('data/files/avatars/../avatars/a1.txt', b'unrelated')
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-nested-db.zip', 'w') as archive:
            # A backup can include an unrelated SQLite database before its WeKan grain.
            archive.write(snap / 'db/wekan.sqlite', 'backups/weekly/inventory.sqlite')
            for name in original.namelist():
                member = 'data/files/db/wekan.db' if name == 'data/files/db/wekan.sqlite' else name
                archive.writestr('backups/weekly/saved-grain/' + member, original.read(name))
    wal_fixture = tmp / 'grain-wal-fixture'
    wkfix.write_from_dump('two', wal_fixture)
    database = wal_fixture / 'wekan.sqlite'
    connection = sqlite3.connect(database)
    try:
        assert connection.execute('PRAGMA journal_mode=WAL').fetchone() == ('wal',)
        connection.execute('PRAGMA wal_autocheckpoint=0')
        table, = connection.execute("SELECT table_name FROM _ferretdb_collections WHERE name='boards'").fetchone()
        connection.execute(f'UPDATE "{table}" SET _ferretdb_sjson=jsonb_set(_ferretdb_sjson, ?, ?)',
                           ('$.title', 'Only in the backup WAL'))
        connection.commit()
        assert b'Only in the backup WAL' not in database.read_bytes()
        source_wal = next(wal_fixture.glob('*wal'))
        wal_bytes = source_wal.read_bytes()
        for database_name, filename in (
            ('wekan.sqlite', 'wekan.sqlite-wal'),
            ('wekan.sqlite', 'wekan.wal'),
            ('wekan.db', 'wekan.db-wal'),
        ):
            with zipfile.ZipFile(weddy / (filename + '.zip'), 'w') as archive:
                archive.write(database, 'data/files/db/' + database_name)
                archive.write(source_wal, 'data/files/db/' + filename)
        with zipfile.ZipFile(weddy / 'grain-db-short-wal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.db')
            archive.write(source_wal, 'data/files/db/wekan.wal')
        with zipfile.ZipFile(weddy / 'grain-mismatched-wal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.db')
            archive.write(source_wal, 'data/files/db/wekan.sqlite-wal')
    finally:
        connection.close()
    rollback_fixture = tmp / 'grain-rollback-fixture'
    wkfix.write_from_dump('two', rollback_fixture)
    database = rollback_fixture / 'wekan.sqlite'
    connection = sqlite3.connect(database)
    try:
        assert connection.execute('PRAGMA journal_mode=DELETE').fetchone() == ('delete',)
        connection.execute('CREATE TABLE padding (payload BLOB)')
        connection.executemany('INSERT INTO padding VALUES (zeroblob(4096))', [()] * 32)
        connection.commit()
        connection.execute('PRAGMA cache_size=4')
        connection.execute('PRAGMA cache_spill=ON')
        table, = connection.execute("SELECT table_name FROM _ferretdb_collections WHERE name='boards'").fetchone()
        connection.execute(f'UPDATE "{table}" SET _ferretdb_sjson=jsonb_set(_ferretdb_sjson, ?, ?)',
                           ('$.title', 'Uncommitted board title'))
        connection.execute('UPDATE padding SET payload=randomblob(4096)')
        assert b'Uncommitted board title' in database.read_bytes()
        source_journal = next(p for p in rollback_fixture.iterdir() if p.name.endswith(('-journal', '.nal')))
        for filename in ('wekan.sqlite-journal', 'wekan.nal'):
            with zipfile.ZipFile(weddy / (filename + '.zip'), 'w') as archive:
                archive.write(database, 'data/files/db/wekan.sqlite')
                archive.write(source_journal, 'data/files/db/' + filename)
        with zipfile.ZipFile(weddy / 'wekan.db-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.db')
            archive.write(source_journal, 'data/files/db/wekan.db-journal')
        with zipfile.ZipFile(weddy / 'grain-db-short-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.db')
            archive.write(source_journal, 'data/files/db/wekan.nal')
        with zipfile.ZipFile(weddy / 'grain-mismatched-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.db')
            archive.write(source_journal, 'data/files/db/wekan.sqlite-journal')
        with zipfile.ZipFile(weddy / 'grain-bad-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.sqlite')
            archive.writestr('data/files/db/wekan.nal', bytes(4096))
        with zipfile.ZipFile(weddy / 'grain-conflicting-journals.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.sqlite')
            archive.write(source_journal, 'data/files/db/wekan.sqlite-journal')
            archive.write(source_journal, 'data/files/db/wekan.nal')
        for label, sidecars in (
            ('wal-first', (('wekan.sqlite-wal', wal_bytes), ('wekan.sqlite-journal', source_journal.read_bytes()))),
            ('journal-first', (('wekan.sqlite-journal', source_journal.read_bytes()), ('wekan.sqlite-wal', wal_bytes))),
        ):
            with zipfile.ZipFile(weddy / ('grain-mixed-' + label + '.zip'), 'w') as archive:
                archive.write(database, 'data/files/db/wekan.sqlite')
                for name, data in sidecars:
                    archive.writestr('data/files/db/' + name, data)
        # SQLite rollback journals end with the super-journal path, its
        # length and checksum, then the same magic as the file header.
        journal = source_journal.read_bytes()
        super_path = b'other-db-mj003'
        page_size, = connection.execute('PRAGMA page_size').fetchone()
        marker = (0x40000000 // page_size + 1).to_bytes(4, 'big')
        trailer = (marker + super_path + len(super_path).to_bytes(4, 'big')
                   + sum(super_path).to_bytes(4, 'big') + journal[:8])
        with zipfile.ZipFile(weddy / 'grain-super-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.sqlite')
            archive.writestr('data/files/db/wekan.sqlite-journal', journal + trailer)
        with zipfile.ZipFile(weddy / 'grain-linked-super-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.sqlite')
            archive.writestr('data/files/db/wekan.sqlite-journal', journal + trailer)
            archive.writestr('data/files/db/other-db-mj003',
                             b'/data/files/db/wekan.sqlite-journal\0/data/files/db/other-db-journal\0')
        with zipfile.ZipFile(weddy / 'grain-unrelated-super-journal.zip', 'w') as archive:
            archive.write(database, 'data/files/db/wekan.sqlite')
            archive.writestr('data/files/db/wekan.sqlite-journal', journal + trailer)
            archive.writestr('data/files/db/other-db-mj003', b'/other/files/db/wekan.sqlite-journal\0')

        for name, original_dir, journal_name in (
            ('grain-relocated-super-journal.zip', b'/srv/previous-grain/wekan', 'wekan.sqlite-journal'),
            ('grain-windows-super-journal.zip', br'C:\previous-grain\wekan', 'wekan.nal'),
        ):
            separator = b'\\' if b'\\' in original_dir else b'/'
            original_super = original_dir + separator + super_path
            relocated_trailer = (marker + original_super + len(original_super).to_bytes(4, 'big')
                                 + sum(original_super).to_bytes(4, 'big') + journal[:8])
            members = (original_dir + separator + journal_name.encode('ascii') + b'\0'
                       + original_dir + separator + b'other-db-journal\0')
            with zipfile.ZipFile(weddy / name, 'w') as archive:
                archive.write(database, 'data/files/db/wekan.sqlite')
                archive.writestr('data/files/db/' + journal_name, journal + relocated_trailer)
                archive.writestr('data/files/db/other-db-mj003', members)


    finally:
        connection.close()
    for source, target in (
        ('grain-files.zip', 'grain-wrapped-files.zip'),
        ('grain-linked-super-journal.zip', 'grain-wrapped-journal.zip'),
        ('grain-windows-super-journal.zip', 'grain-wrapped-short-journal.zip'),
        ('wekan.db-wal.zip', 'grain-wrapped-wal.zip'),
    ):
        with zipfile.ZipFile(weddy / source) as original, zipfile.ZipFile(weddy / target, 'w') as archive:
            for name in original.namelist():
                archive.writestr('saved-grain/' + name, original.read(name))
            if target == 'grain-wrapped-files.zip':
                archive.writestr('data/files/avatars/a2-original-photo.png', b'wrong avatar directory')
            if target == 'grain-wrapped-wal.zip':
                archive.writestr('data/files/db/wekan.db-wal', b'wrong WAL directory')
            if target == 'grain-wrapped-journal.zip':
                archive.writestr('data/files/db/wekan.sqlite-journal', b'wrong rollback directory')
                archive.writestr('data/files/db/other-db-mj003', b'wrong super-journal directory')
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        for size in (65536, 65537):
            with zipfile.ZipFile(weddy / f'grain-text-{size}.zip', 'w', compression=zipfile.ZIP_DEFLATED) as archive:
                for name in original.namelist():
                    payload = original.read(name)
                    if name.endswith('/attachments/a1.txt'):
                        payload = b'Preview boundary ' + b'x' * (size - len(b'Preview boundary '))
                    archive.writestr(name, payload)
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-invalid-utf8.zip', 'w') as archive:
            for name in original.namelist():
                payload = b'Invalid UTF-8: \xff' if name.endswith('/attachments/a1.txt') else original.read(name)
                archive.writestr(name, payload)
    json_payload = b'{"value":"<garden> & notes"}'
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        json_database = tmp / 'grain-json.sqlite'
        json_database.write_bytes(original.read('data/files/db/wekan.sqlite'))
        with sqlite3.connect(json_database) as connection:
            table, = connection.execute(
                "SELECT table_name FROM _ferretdb_collections WHERE name='attachments'").fetchone()
            connection.execute(
                f'UPDATE "{table}" SET _ferretdb_sjson=jsonb_set(_ferretdb_sjson, ?, ?, ?, ?) '
                "WHERE json_extract(_ferretdb_sjson, '$._id') = 'a1'",
                ('$.type', 'application/json', '$.name', 'Sää raportti.json'))
        with zipfile.ZipFile(weddy / 'grain-json.zip', 'w') as archive:
            for name in original.namelist():
                if name.endswith('/wekan.sqlite'):
                    archive.write(json_database, name)
                else:
                    archive.writestr(name, json_payload if name.endswith('/attachments/a1.txt') else original.read(name))
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-empty-attachment.zip', 'w') as archive:
            for name in original.namelist():
                archive.writestr(name, b'' if name.endswith('/attachments/a1.txt') else original.read(name))
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-missing-attachment.zip', 'w') as archive:
            for name in original.namelist():
                if not name.endswith('/attachments/a2-original-photo.png'):
                    archive.writestr(name, original.read(name))
    def png_chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))

    wide_png = (b'\x89PNG\r\n\x1a\n'
                + png_chunk(b'IHDR', struct.pack('>IIBBBBB', 1024, 8, 8, 0, 0, 0, 0))
                + png_chunk(b'IDAT', zlib.compress(bytes((1024 + 1) * 8)))
                + png_chunk(b'IEND', b''))
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-wide-image.zip', 'w') as archive:
            for name in original.namelist():
                payload = wide_png if name.endswith('/attachments/a2-original-photo.png') else original.read(name)
                archive.writestr(name, payload)
    shutil.copyfile(weddy / 'grain-files.zip', weddy / 'Varmuuskopio + sää.zip')
    shutil.copyfile(weddy / 'grain-files.zip', weddy / 'Board & notes.zip')
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-explicit-directories.zip', 'w') as archive:
            prefix = 'saved-grain/'
            archive.writestr(prefix, b'')
            for name in ('data/', 'data/files/', 'data/files/db/', 'data/files/attachments/', 'data/files/avatars/'):
                archive.writestr(prefix + name, b'')
            for name in original.namelist():
                archive.writestr(prefix + name, original.read(name))
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-deflated.zip', 'w', compression=zipfile.ZIP_DEFLATED) as archive:
            for name in original.namelist():
                archive.writestr('compressed backup/' + name, original.read(name))
    # A non-seekable output forces ZIP data descriptors after each member.
    class StreamedZip:
        def __init__(self, output):
            self.output = output

        def write(self, data):
            return self.output.write(data)

        def flush(self):
            self.output.flush()

    streamed = weddy / 'grain-streamed.zip'
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original, streamed.open('wb') as output:
        with zipfile.ZipFile(StreamedZip(output), 'w', compression=zipfile.ZIP_DEFLATED) as archive:
            for name in original.namelist():
                archive.writestr('streamed backup/' + name, original.read(name))
    with zipfile.ZipFile(streamed) as archive:
        assert all(member.flag_bits & 8 for member in archive.infolist())
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-zip64-members.zip', 'w') as archive:
            for name in original.namelist():
                with archive.open('ZIP64 backup/' + name, 'w', force_zip64=True) as member:
                    member.write(original.read(name))
    # Lower the fixture writer's threshold to exercise ZIP64 end records without a large archive.
    zip64_archive = weddy / 'grain-zip64-directory.zip'
    limit = zipfile.ZIP_FILECOUNT_LIMIT
    try:
        zipfile.ZIP_FILECOUNT_LIMIT = 1
        with zipfile.ZipFile(weddy / 'grain-files.zip') as original, zipfile.ZipFile(zip64_archive, 'w') as archive:
            for name in original.namelist():
                archive.writestr('ZIP64 directory/' + name, original.read(name))
    finally:
        zipfile.ZIP_FILECOUNT_LIMIT = limit
    assert zip64_archive.read_bytes()[-42:-38] == b'PK\x06\x07'  # ZIP64 end locator
    with zipfile.ZipFile(weddy / 'grain-files.zip') as original:
        with zipfile.ZipFile(weddy / 'grain-with-comment.zip', 'w') as archive:
            archive.comment = 'Weekly grain backup — sää'.encode()
            for name in original.namelist():
                archive.writestr('saved-grain/' + name, original.read(name))
    long_comment = weddy / 'grain-long-comment.zip'
    shutil.copyfile(weddy / 'grain-with-comment.zip', long_comment)
    with zipfile.ZipFile(long_comment, 'a') as archive:
        archive.comment = b'c' * 65535
    with zipfile.ZipFile(long_comment) as archive:
        assert len(archive.comment) == 65535
    with zipfile.ZipFile(weddy / 'grain-wrapped-files.zip') as original:
        for target, prefix in (
            ('grain-nested.zip', 'backups/weekly/'),
            ('grain-unicode.zip', 'Varmuuskopiot/Viikko 1 – sää/'),
            ('grain-dotdot.zip', 'backups/../'),
        ):
            with zipfile.ZipFile(weddy / target, 'w') as archive:
                for name in original.namelist():
                    archive.writestr(prefix + name, original.read(name))
    for source, target in [('grain-wrapped-wal.zip', 'grain-nested-wal.zip'),
                           ('grain-wrapped-journal.zip', 'grain-nested-journal.zip')]:
        with zipfile.ZipFile(weddy / source) as original, zipfile.ZipFile(weddy / target, 'w') as archive:
            for name in original.namelist():
                archive.writestr('backups/weekly/' + name, original.read(name))
    with zipfile.ZipFile(weddy / 'grain-ambiguous.zip', 'w') as archive:
        archive.write(snap / 'db/wekan.sqlite', 'data/files/db/wekan.sqlite')
        archive.write(snap / 'db/wekan.sqlite', 'saved-grain/data/files/db/wekan.sqlite')
    with zipfile.ZipFile(weddy / 'grain-nested-ambiguous.zip', 'w') as archive:
        for directory in ('backups/weekly/grain-one', 'backups/weekly/grain-two'):
            archive.write(snap / 'db/wekan.sqlite', directory + '/data/files/db/wekan.sqlite')
    with zipfile.ZipFile(weddy / 'grain.zip') as original:
        for sidecar in ('wal', 'journal'):
            with zipfile.ZipFile(weddy / ('grain-empty-' + sidecar + '.zip'), 'w') as archive:
                for name in original.namelist():
                    archive.writestr(name, original.read(name))
                archive.writestr('data/files/db/wekan.sqlite-' + sidecar, b'')
    with zipfile.ZipFile(weddy / 'grain-wal.zip', 'w') as archive:
        archive.write(snap / 'db/wekan.sqlite', 'data/files/db/wekan.sqlite')
        archive.writestr('data/files/db/wekan.sqlite-wal', b'incomplete WAL')
    with zipfile.ZipFile(weddy / 'grain-invalid-wal.zip', 'w') as archive:
        archive.write(snap / 'db/wekan.sqlite', 'data/files/db/wekan.sqlite')
        archive.writestr('data/files/db/wekan.sqlite-wal', bytes(4096))
    os.symlink(weddy / 'Example board.zip', weddy / 'linked.zip')
    (weddy / 'cloud').mkdir()
    (weddy / 'cloud' / 'domains.json').write_text(json.dumps({'cloudPanelDomain': 'cloud.example', 'domains': [
        {'domain': 'one.example', 'startDate': '2026-01-01', 'endDate': '2026-12-31'},
        {'domain': 'absent.example', 'startDate': '2026-02-02'}]}))
    return [weddy, single, tmp / 'snap' / 'files'], running


def harness_checks(binary, env, live):
    def run(*args, code=0):
        result = subprocess.run(command(binary, *args), env=env, capture_output=True, text=True)
        assert result.returncode == code, (args, result.returncode, result.stdout, result.stderr)
        return result.stdout.splitlines()
    sites = [line.split('|') for line in run('sites')]
    names = [(s[0], s[1]) for s in sites]
    assert names == [('0', 'broken.example'), ('0', 'corrupt.example'), ('0', 'nodb.example'), ('0', 'one.example'),
                     ('0', 'plain.example'), ('0', 'two.example'), ('1', ''), ('2', '')], names
    one = [s for s in sites if s[1] == 'one.example'][0]
    assert one[4:] == ['1', '2026-01-01', '2026-12-31'], one
    assert sites[-1][3].replace(os.sep, '/').endswith('/snap/files') and sites[-2][3].replace(os.sep, '/').endswith('/single/files'), sites
    assert run('dbs', '0', 'one.example') == ['wekan', 'default=wekan']
    cards = run('open', '0', 'one.example', 'wekan', 'cards')
    assert cards[0].endswith('?mode=ro' if live else '?immutable=1'), cards[0]
    assert cards[1:] == ['c1|<script>alert(1)</script>|2026-11-16 12:34 UTC', 'c2|Water plants|2026-11-16 12:34 UTC',
                         'c3|Second lane card|2026-11-16 12:34 UTC', 'c4|Archived card|2026-11-16 12:34 UTC',
                         'c5|Old card|2026-11-16 12:34 UTC', 'skipped=0'], cards
    assert run('open', '2', '', 'wekan', 'boards')[1:] == ['tb|Second domain board|2026-11-16 12:34 UTC', 'skipped=0']
    files = {}
    for fid in ['a1', 'a2', 'a3', '../../secret', 'a5', 'a6']:
        files[fid] = run('file', '0', 'one.example', 'wekan', fid)[0]
    assert files['a1'].startswith('file|') and files['a1'].replace(os.sep, '/').endswith('/one.example/files/attachments/a1.txt'), files
    assert files['a2'].replace(os.sep, '/').endswith('/attachments/a2-original-photo.png'), files
    # NEGATIVE: traversal in the recorded path or the id, and a symlink out of the folder.
    assert files['a3'] == files['../../secret'] == files['a5'] == 'none|missing', files
    assert files['a6'] == 'none|storage', files
    for bad in ['broken.example', 'corrupt.example', 'plain.example']:
        out = run('open', '0', bad, 'wekan', 'cards', code=3)
        assert out[0].startswith('unreadable|'), out
    assert run('dbs', '0', 'nodb.example') == ['default=']
    assert run('dbs', '0', '../weddy/domains/one.example', code=2) == ['nosite']
    assert run('dbs', '0', 'link.example', code=2) == ['nosite']
    assert run('dbs', '0', 'Bad_Name', code=2) == ['nosite']
    for leaf, ok in [('a.txt', '1'), ('..', '0'), ('.', '0'), ('a/b', '0'), ('a\\b', '0'), ('c:x', '0'), ('', '0'), ('a\tb', '0')]:
        if leaf:
            assert run('leaf', leaf) == [ok], leaf
    print('PASS: reader harness (%s FerretDB database)' % ('live' if live else 'stopped'))


def http_checks(server_bin, roots, tmp, backend, env_base):
    data = tmp / ('welite-' + backend)
    listen = port()
    env = dict(env_base, WELITE_DATA=str(data), WELITE_SHARED='0', WELITE_PORT=str(listen),
               WELITE_SCHEMA=str(ROOT / 'src/schema.sql'), WELITE_DESIGNER=str(ROOT / 'src/designer.sql'),
               WELITE_I18N=str(ROOT / 'i18n'), WELITE_WEKAN_ROOTS=';'.join(map(str, roots)))
    for variable in ['REQUIRE_2FA', 'LDAP_ENABLE', 'WELITE_ENTROPY_FILE', 'WELITE_ARGON_SECRET_FILE', 'WELITE_SHORT_NAMES']:
        env.pop(variable, None)
    if wkfix.SHORT_SIDECARS:
        env['WELITE_SHORT_NAMES'] = '1'
    boot = subprocess.run(command(server_bin, 'initadmin', 'global-admin'), cwd=tmp,
                          env=dict(env, WELITE_ADMIN_PASSWORD='global-test-password'), capture_output=True)
    assert boot.returncode == 0, boot.stderr
    log = (tmp / ('server-' + backend + '.log')).open('w+')
    proc = subprocess.Popen(command(server_bin), cwd=tmp, env=env, stdout=log, stderr=log)

    def request(method, path, data=None, host='admin', hash_body=False, extra_headers=None):
        conn = http.client.HTTPConnection('127.0.0.1', listen, timeout=180 if hash_body and wkfix.WIDE_GRID else 20)
        headers = {'Host': host, 'User-Agent': 'Welite-test'}
        headers.update(extra_headers or {})
        body = None
        if data is not None:
            headers['Content-Type'] = 'application/x-www-form-urlencoded'
            body = urlencode(data)
        conn.request(method, path, body, headers)
        resp = conn.getresponse()
        if hash_body:
            digest = hashlib.sha256()
            size = 0
            for chunk in iter(lambda: resp.read(1024 * 1024), b''):
                digest.update(chunk)
                size += len(chunk)
            result = resp.status, dict(resp.getheaders()), (size, digest.digest())
        else:
            result = resp.status, dict(resp.getheaders()), resp.read()
        conn.close()
        return result
    try:
        for _ in range(200):
            try:
                request('GET', '/sign-in')
                break
            except (OSError, http.client.HTTPException):
                if proc.poll() is not None:
                    log.seek(0)
                    raise AssertionError(log.read())
                time.sleep(.05)
        def session(response):
            # Sign-in answers with the signed-in page (or a redirect) carrying the session.
            status, headers, body = response
            if status == 302:
                return parse_qs(urlsplit(headers['Location']).query)['sessionId'][0]
            assert status == 200, (status, body[-400:])
            return re.search(rb'name="sessionId" value="([0-9a-f]+)"', body).group(1).decode()
        admin = session(request('POST', '/sign-in', {'username': 'global-admin', 'password': 'global-test-password'}))
        local = session(request('POST', '/register', {'username': 'local-admin', 'password': 'test-password',
                                                      'confirm': 'test-password'}, host='localhost'))

        def page(path, **query):
            status, headers, body = request('GET', path + '?' + urlencode(dict(query, sessionId=admin)))
            return status, headers, body.decode('utf-8')

        # Access: the Global Admin only. NEGATIVE: no session, a Domain Global Admin.
        assert request('GET', '/wekan')[0] == 302
        assert request('GET', '/wekan/board?root=0&domain=one.example&board=b1')[0] == 302
        assert request('GET', '/wekan?sessionId=' + local, host='localhost')[0] == 403
        assert request('GET', '/wekan/file?root=0&domain=one.example&board=b1&card=c1&file=a1&sessionId=' + local,
                       host='localhost')[0] == 403
        status, _, home = request('GET', '/admin?sessionId=' + admin)
        assert status == 200 and b'action="/wekan"' in home, home
        status, _, home = request('GET', '/admin?sessionId=' + local, host='localhost')
        assert status == 200 and b'action="/wekan"' not in home

        status, headers, body = page('/wekan')
        assert status == 200 and headers.get('Cache-Control') == 'no-store' and 'Set-Cookie' not in headers, headers
        assert body.startswith('<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN"'), body[:80]
        assert '<script' not in body.lower()
        for name in ['one.example', 'two.example', 'broken.example', 'corrupt.example', 'plain.example', 'nodb.example',
                     '>single<', '>files<', '2026-01-01', '2026-12-31']:
            assert name in body, name
        assert 'Bad_Name' not in body and 'link.example' not in body
        assert 'Example board.zip' in body and 'linked.zip' not in body
        archive_url = '/wekan/archive?' + urlencode(dict(root='0', archive='Example board.zip', sessionId=admin))
        status, _, archive = request('GET', archive_url)
        assert status == 200 and b'Export &lt;title&gt;' in archive and b'&lt;script&gt;unsafe&lt;/script&gt;' in archive
        assert b'Export lane' in archive and b'Export list' in archive and b'Export card' in archive
        table = archive.split(b'<table class="wekan-kanban"', 1)[1].split(b'</table>', 1)[0]
        columns, first_lane, second_lane = table.split(b'</tr>')[:3]
        assert re.findall(rb'<th scope="col" align="left">([^<]+)</th>', columns) == [
            b'Swimlanes / Lists', b'Export list', b'Later list',
        ], (backend, columns)
        assert b'<th scope="row" align="left" valign="top">Export lane</th>' in first_lane
        assert b'<th scope="row" align="left" valign="top">Later lane</th>' in second_lane
        assert b'Export lane' in first_lane and b'Export card' in first_lane and b'Later card' not in first_lane
        assert b'Later lane' in second_lane and b'Later card' in second_lane and b'Export card' not in second_lane
        assert b'Archived export card' not in table and b'Archived export card' in archive
        status, headers, arabic_archive = request('GET', archive_url + '&lang=ar')
        assert status == 200 and headers['Content-Language'] == 'ar'
        arabic_table = arabic_archive.split(b'<table class="wekan-kanban"', 1)[1].split(b'</table>', 1)[0]
        assert b'<th scope="row" align="right" valign="top">Export lane</th>' in arabic_table
        assert b'<th scope="row" align="right" valign="top">Later lane</th>' in arabic_table
        assert b'<th scope="row" align="left"' not in arabic_table
        arabic_columns = arabic_table.split(b'</tr>', 1)[0]
        assert re.findall(rb'<th scope="col" align="([^"]+)">', arabic_columns) == [b'right'] * 3


        assert b'member=Example.png' in archive
        member_url = archive_url + '&member=Example.png'
        status, _, complete_member = request('GET', member_url)
        assert status == 200 and len(complete_member) > 5
        status, headers, head = request('HEAD', member_url, extra_headers={'Range': 'bytes=0-1'})
        assert status == 200 and head == b'' and headers['Content-Length'] == str(len(complete_member))
        assert headers['Accept-Ranges'] == 'bytes' and 'Content-Range' not in headers

        status, headers, partial_member = request('GET', member_url, extra_headers={'Range': 'bytes=-5'})
        assert status == 206 and partial_member == complete_member[-5:]
        assert headers['Content-Range'] == (
            f'bytes {len(complete_member) - 5}-{len(complete_member) - 1}/{len(complete_member)}')

        assert b'card=export-card' in archive
        status, _, card_detail = request('GET', archive_url + '&card=export-card')
        assert status == 200 and all(text in card_detail for text in (
            b'Export lane', b'Export list', b'Export field: Blue &amp; red', b'Export checklist',
            b'[x] Done', b'Export &lt;comment&gt;', b'&lt;script&gt;unsafe&lt;/script&gt;',
            b'[Export &lt;label&gt;]', b'Member &lt;name&gt;', b'assigned-account, unresolved', b'comment-author'))
        assert b'Foreign' not in card_detail
        assert b'member=Example.png' in card_detail and b'member=custom.txt' in card_detail
        assert b'ambiguous-1.txt' not in card_detail and b'ambiguous.txt' not in card_detail and b'other-only.txt' not in card_detail
        status, _, payload = request('GET', archive_url + '&card=export-card&member=custom.txt')
        assert status == 200 and payload == b'custom contents'
        for member in ('other-only.txt', 'ambiguous.txt', 'ambiguous-1.txt'):
            assert request('GET', archive_url + '&card=export-card&member=' + member)[0] == 404

        assert request('GET', archive_url + '&card=other')[0] == 404

        status, headers, payload = request('GET', archive_url + '&member=Example.png')
        assert status == 200 and payload == wkfix.PNG and headers['Content-Disposition'].startswith('attachment;')
        for name in ('invalid.zip', 'linked.zip', '../Example board.zip', 'missing.zip'):
            target = '/wekan/archive?' + urlencode(dict(root='0', archive=name, sessionId=admin))
            assert request('GET', target)[0] == 404
        assert request('GET', archive_url + '&member=../Example.png')[0] == 404
        missing_member = 'Missing & notes.txt'
        for language in ('ar', 'en'):
            status, headers, error_page = request('GET', archive_url + '&' + urlencode(dict(
                card='export-card', member=missing_member, lang=language)))
            assert status == 404 and headers['Content-Language'] == language
            assert b'<form method="get" action="/wekan/archive">' in error_page
            assert b'name="card" value="export-card"' in error_page
            assert b'name="member" value="Missing &amp; notes.txt"' in error_page
            assert b'name="archive" value="Example board.zip"' in error_page
        grain_url = '/wekan/archive?' + urlencode(dict(root='0', archive='grain.zip', sessionId=admin))
        status, headers, _ = request('GET', grain_url)
        assert status == 303 and 'grain=grain.zip' in headers['Location']
        status, _, grain_boards = request('GET', headers['Location'])
        assert status == 200 and b'Second domain board' in grain_boards
        assert re.search(rb'<th scope="row" align="left"><a [^>]+>Second domain board</a></th>', grain_boards)
        status, _, arabic_boards = request('GET', headers['Location'] + '&lang=ar')
        assert status == 200 and re.search(
            rb'<th scope="row" align="right"><a [^>]+>Second domain board</a></th>', arabic_boards)

        for index_page, alignment in ((grain_boards, b'left'), (arabic_boards, b'right')):
            assert re.findall(rb'<th scope="col" align="([^"]+)">', index_page) == [alignment] * 6

        for sidecar in ('wal', 'journal'):
            status, _, empty_sidecar = request('GET', headers['Location'].replace(
                'grain.zip', 'grain-empty-' + sidecar + '.zip'))
            assert status == 200 and b'Second domain board' in empty_sidecar, (backend, sidecar, status)
        grain_query = urlencode(dict(root='0', grain='grain.zip', board='tb', sessionId=admin))
        status, _, grain_board = request('GET', '/wekan/board?' + grain_query)
        assert status == 200 and b'Only card in two' in grain_board and b'grain=grain.zip' in grain_board
        assert re.search(rb'<th scope="col" align="left" valign="top">[^<]+ [(]1[)]</th>', grain_board)
        status, _, grain_card = request('GET', '/wekan/card?' + grain_query + '&card=tc')
        assert status == 200 and b'Only card in two' in grain_card
        for language, alignment in [('ar', 'right'), ('en', 'left')]:
            for path, query in [('board', grain_query), ('card', grain_query + '&card=tc')]:
                status, headers, markup = request('GET', '/wekan/' + path + '?' + query + '&lang=' + language)
                assert status == 200 and headers['Content-Language'] == language
                opposite = 'left' if alignment == 'right' else 'right'
                assert f'<th scope="row" align="{alignment}"'.encode() in markup
                assert f'<th scope="row" align="{opposite}"'.encode() not in markup
        named_backup = 'Varmuuskopio + sää.zip'
        status, _, overview = page('/wekan', lang='ar')
        assert status == 200
        listed = re.search(r'<a href="([^"]+)">' + re.escape(named_backup) + r'</a>', overview)
        assert listed, backend
        named_url = html.unescape(listed.group(1))
        listed_query = parse_qs(urlsplit(named_url).query)
        assert listed_query['archive'] == [named_backup] and listed_query['lang'] == ['ar']
        status, named_headers, _ = request('GET', named_url)
        assert status == 303, (backend, status)
        named_location = named_headers['Location']
        assert '%2B' in named_location.upper()
        assert parse_qs(urlsplit(named_location).query)['grain'] == [named_backup]
        assert parse_qs(urlsplit(named_location).query)['lang'] == ['ar']
        status, headers, named_boards = request('GET', named_location)
        assert headers['Content-Language'] == 'ar'
        assert status == 200, (backend, status)
        named_board = re.search(rb'<a href="(/wekan/board[?][^"]+\bboard=b1(?:&amp;[^"]*)?)">', named_boards)
        assert named_board, backend
        named_board_url = html.unescape(named_board.group(1).decode())
        assert parse_qs(urlsplit(named_board_url).query)['grain'] == [named_backup]
        assert parse_qs(urlsplit(named_board_url).query)['lang'] == ['ar']
        status, headers, named_board_page = request('GET', named_board_url)
        assert headers['Content-Language'] == 'ar'
        assert status == 200, (backend, named_backup, status, named_board_page[-1000:])
        assert b'<th scope="col" align="right" valign="top">' in named_board_page
        named_card = re.search(rb'<a href="(/wekan/card[?][^"]+\bcard=c1(?:&amp;[^"]*)?)">', named_board_page)
        assert named_card, backend
        named_card_url = html.unescape(named_card.group(1).decode())
        assert parse_qs(urlsplit(named_card_url).query)['grain'] == [named_backup]
        assert parse_qs(urlsplit(named_card_url).query)['lang'] == ['ar']
        status, headers, named_card_page = request('GET', named_card_url)
        assert headers['Content-Language'] == 'ar'
        assert status == 200 and b'notes.txt' in named_card_page, (backend, status)
        picker = re.search(rb'<form method="get" action="/wekan/card">(.+?)</form>', named_card_page, re.S)
        assert picker, backend
        fields = picker.group(1)
        assert b'<option value="ar" lang="ar" dir="rtl" selected="selected">' in fields
        assert b'<option value="en" lang="en" dir="ltr" selected="selected">' not in fields
        archive_field = re.search(rb'<input type="hidden" name="grain" value="([^"]*)">', fields)
        assert archive_field and html.unescape(archive_field.group(1).decode()) == named_backup
        assert re.search(rb'<html\b[^>]* dir="rtl"', named_card_page)
        english_url = '/wekan/card?' + urlencode(dict(
            root='0', grain=named_backup, board='b1', card='c1', sessionId=admin, lang='en'))
        status, headers, english_card = request('GET', english_url)
        assert status == 200 and headers['Content-Language'] == 'en' and b'notes.txt' in english_card
        english_document = re.search(rb'<html\b[^>]*>', english_card)
        assert english_document and b'dir="rtl"' not in english_document[0]
        for card_page, alignment in ((named_card_page, b'right'), (english_card, b'left')):
            headers = re.findall(rb'<th scope="row" align="([^"]+)">', card_page)
            assert len(headers) >= 2 and set(headers) == {alignment}, (backend, headers)
        assert b'<option value="ar" lang="ar" dir="rtl">' in english_card
        assert b'<option value="en" lang="en" dir="ltr" selected="selected">' in english_card
        special_name = 'Board & notes.zip'
        status, _, special_page = request('GET', '/wekan/card?' + urlencode(dict(
            root='0', grain=special_name, board='b1', card='c1', sessionId=admin, lang='ar')))
        assert status == 200 and b'notes.txt' in special_page
        assert b'name="grain" value="Board &amp; notes.zip"' in special_page
        assert b'name="grain" value="Board & notes.zip"' not in special_page


        named_file = '/wekan/file?' + urlencode(dict(root='0', grain=named_backup, sessionId=admin,
                                                    board='b1', card='c1', file='a1'))
        status, _, named_attachment = request('GET', named_file)
        assert status == 200 and named_attachment == wkfix.TEXT, (backend, status)
        grain_files = urlencode(dict(root='0', grain='grain-files.zip', sessionId=admin))
        grain_board = grain_files + '&board=b1&card=c1'
        status, _, card = request('GET', '/wekan/card?' + grain_board)
        assert status == 200 and b'file=a1' in card and b'>Download</a>' in card
        assert re.search(rb'<th scope="row" align="left"><a [^>]+>notes[.]txt</a></th><td>text/plain</td>', card)
        status, _, arabic_card = request('GET', '/wekan/card?' + grain_board + '&lang=ar')
        assert status == 200 and re.search(
            rb'<th scope="row" align="right"><a [^>]+>notes[.]txt</a></th><td>text/plain</td>', arabic_card)

        assert re.search(rb'<h2>Attachments</h2><table[^>]*><tr>'
                         rb'<th scope="col" align="left">Name</th><th scope="col" align="left">Type</th>'
                         rb'<th scope="col" align="left">Size \(bytes\)</th><th scope="col" align="left">File</th>', card)
        assert re.findall(rb'<th scope="col" align="([^"]+)">', arabic_card) == [b'right'] * 4
        attachment = re.search(rb'<a href="([^"]+)">notes[.]txt</a>', arabic_card)
        assert attachment, backend
        attachment_url = html.unescape(attachment.group(1).decode())
        status, headers, detail = request('GET', attachment_url)
        assert status == 200 and headers['Content-Language'] == 'ar', (backend, status)
        assert b'<th scope="row" align="right">' in detail and b'text/plain' in detail
        assert b'<th scope="row" align="left">' not in detail
        assert b'<pre style="white-space:pre-wrap;word-wrap:break-word">Garden notes\nline two &amp; &lt;tags&gt;\n</pre>' in detail
        download = re.search(rb'<a href="([^"]*file=a1[^"]*)">', detail)
        assert download, backend
        download_url = html.unescape(download.group(1).decode())
        params = parse_qs(urlsplit(download_url).query)
        assert params['lang'] == ['ar'] and params['grain'] == ['grain-files.zip']
        status, _, downloaded = request('GET', download_url)
        assert status == 200 and downloaded == wkfix.TEXT
        status, headers, partial = request('GET', download_url, extra_headers={'Range': 'bytes=-4'})
        assert status == 206 and partial == wkfix.TEXT[-4:]
        assert headers['Content-Disposition'].startswith('attachment')
        assert headers['Content-Range'] == f'bytes {len(wkfix.TEXT) - 4}-{len(wkfix.TEXT) - 1}/{len(wkfix.TEXT)}', (backend, status)
        back = re.search(rb'<a href="([^"]*/wekan/card[?][^"]+)">', detail)
        assert back, backend
        status, headers, returned_card = request('GET', html.unescape(back.group(1).decode()))
        assert status == 200 and headers['Content-Language'] == 'ar', (backend, status)
        assert b'notes.txt' in returned_card and b'grain=grain-files.zip' in returned_card

        for size in (65536, 65537):
            path = '/wekan/file?' + grain_board.replace('grain-files.zip', f'grain-text-{size}.zip') + '&file=a1'
            status, _, sized_detail = request('GET', path + '&view=1')
            assert status == 200 and ((b'<pre style="white-space:pre-wrap;word-wrap:break-word">Preview boundary ' in sized_detail) == (size == 65536)), (backend, size)
            status, _, sized_download = request('GET', path)
            assert status == 200 and sized_download == b'Preview boundary ' + b'x' * (size - len(b'Preview boundary '))
        invalid_text = '/wekan/file?' + grain_board.replace('grain-files.zip', 'grain-invalid-utf8.zip') + '&file=a1'
        status, _, invalid_detail = request('GET', invalid_text + '&view=1')
        assert status == 200 and b'<pre' not in invalid_detail and b'>Download</a>' in invalid_detail
        status, _, invalid_download = request('GET', invalid_text)
        assert status == 200 and invalid_download == b'Invalid UTF-8: \xff'
        json_file = '/wekan/file?' + grain_board.replace('grain-files.zip', 'grain-json.zip') + '&file=a1'
        status, _, json_detail = request('GET', json_file + '&view=1')
        assert status == 200 and b'application/json' in json_detail
        assert b'&lt;garden&gt; &amp; notes' in json_detail and b'<garden>' not in json_detail
        status, _, json_download = request('GET', json_file)
        assert status == 200 and json_download == b'{"value":"<garden> & notes"}'
        status, headers, json_suffix = request('GET', json_file, extra_headers={'Range': 'bytes=-6'})
        assert status == 206 and json_suffix == json_download[-6:]
        assert "filename*=UTF-8''S%C3%A4%C3%A4%20raportti.json" in headers['Content-Disposition']

        empty_file = '/wekan/file?' + grain_board.replace('grain-files.zip', 'grain-empty-attachment.zip') + '&file=a1'
        status, _, empty_detail = request('GET', empty_file + '&view=1')
        assert status == 200 and b'>Download</a>' in empty_detail and b'<pre' not in empty_detail
        status, headers, empty_download = request('GET', empty_file)
        assert status == 200 and headers['Content-Length'] == '0' and empty_download == b''
        status, headers, empty_range = request('GET', empty_file, extra_headers={'Range': 'bytes=0-'})
        assert status == 416 and headers['Content-Range'] == 'bytes */0' and empty_range == b''

        status, _, payload = request('GET', '/wekan/file?' + grain_board + '&file=a1')
        assert status == 200 and payload == wkfix.TEXT
        grain_download = '/wekan/file?' + grain_board + '&file=a1'
        status, headers, head = request('HEAD', grain_download, extra_headers={'Range': 'bytes=0-1'})
        assert status == 200 and head == b'', (backend, status)
        assert headers['Content-Length'] == str(len(wkfix.TEXT))
        assert headers['Accept-Ranges'] == 'bytes'

        status, headers, partial = request('GET', grain_download, extra_headers={'Range': 'bytes=2-6'})
        assert status == 206 and partial == wkfix.TEXT[2:7]
        assert headers['Content-Disposition'].startswith('attachment;')
        assert 'notes.txt' in headers['Content-Disposition']
        assert headers['Content-Type'] == 'application/octet-stream'
        assert headers['Accept-Ranges'] == 'bytes' and headers['Content-Range'] == f'bytes 2-6/{len(wkfix.TEXT)}'
        offset = len(wkfix.TEXT) // 2
        status, headers, remainder = request('GET', grain_download, extra_headers={'Range': f'bytes={offset}-'})
        assert status == 206 and remainder == wkfix.TEXT[offset:]
        assert headers['Content-Length'] == str(len(remainder))
        assert headers['Content-Range'] == f'bytes {offset}-{len(wkfix.TEXT) - 1}/{len(wkfix.TEXT)}'
        status, headers, first_part = request('GET', grain_download, extra_headers={'Range': f'bytes=0-{offset - 1}'})
        assert status == 206 and headers['Content-Range'] == f'bytes 0-{offset - 1}/{len(wkfix.TEXT)}'
        assert first_part + remainder == wkfix.TEXT
        last_byte = len(wkfix.TEXT) - 1
        status, headers, clipped = request('GET', grain_download,
                                           extra_headers={'Range': f'bytes={last_byte}-999'})
        assert status == 206 and clipped == wkfix.TEXT[-1:]
        assert headers['Content-Length'] == '1'
        assert headers['Content-Range'] == f'bytes {last_byte}-{last_byte}/{len(wkfix.TEXT)}'



        for unavailable_range in ('bytes=999-', 'bytes=-0'):
            status, headers, partial = request('GET', grain_download, extra_headers={'Range': unavailable_range})
            assert status == 416 and headers['Content-Range'] == f'bytes */{len(wkfix.TEXT)}' and partial == b''
            assert headers['Content-Length'] == '0'
        for archive in ('grain-deflated.zip', 'grain-streamed.zip'):
            compressed = grain_download.replace('grain-files.zip', archive)
            status, headers, partial = request('GET', compressed, extra_headers={'Range': 'bytes=2-6'})
            assert status == 206 and partial == wkfix.TEXT[2:7], (backend, archive, status)
            assert headers['Content-Length'] == '5'
            assert headers['Content-Range'] == f'bytes 2-6/{len(wkfix.TEXT)}'
        status, _, full = request('GET', grain_download, extra_headers={'Range': 'bytes=2-6', 'If-Range': '"old"'})
        assert status == 200 and full == wkfix.TEXT
        for ignored_range in ('items=0-1', 'bytes=0-1,4-5', 'bytes=6-2'):
            status, headers, complete = request('GET', grain_download, extra_headers={'Range': ignored_range})
            assert status == 200 and complete == wkfix.TEXT, (backend, ignored_range, status)
            assert 'Content-Range' not in headers and headers['Content-Length'] == str(len(wkfix.TEXT))


        status, _, image_detail = request('GET', '/wekan/file?' + grain_board + '&file=a2&view=1&lang=ar')
        assert status == 200
        image = re.search(rb'<img [^>]*src="([^"]+)"', image_detail)
        assert image, backend
        preview_url = html.unescape(image.group(1).decode())
        preview_query = parse_qs(urlsplit(preview_url).query)
        assert preview_query['grain'] == ['grain-files.zip'] and preview_query['lang'] == ['ar']
        assert preview_query['file'] == ['a2'] and preview_query['preview'] == ['1']
        status, headers, inline_preview = request('GET', preview_url)
        assert status == 200 and headers['Content-Type'] == 'image/png' and inline_preview == wkfix.PNG
        assert headers['Content-Disposition'].startswith('inline')
        assert headers['X-Content-Type-Options'] == 'nosniff'
        status, headers, preview_head = request('HEAD', preview_url)
        assert status == 200 and preview_head == b'' and headers['Content-Length'] == str(len(wkfix.PNG))
        assert headers['Content-Type'] == 'image/png' and headers['Content-Disposition'].startswith('inline')
        assert headers['X-Content-Type-Options'] == 'nosniff'
        status, headers, partial_preview = request('GET', preview_url, extra_headers={'Range': 'bytes=0-7'})
        assert status == 206 and partial_preview == wkfix.PNG[:8]
        assert headers['Content-Range'] == f'bytes 0-7/{len(wkfix.PNG)}'
        assert headers['Content-Type'] == 'image/png' and headers['Content-Disposition'].startswith('inline')
        assert headers['X-Content-Type-Options'] == 'nosniff'

        status, headers, image_download = request('GET', '/wekan/file?' + grain_board + '&file=a2')
        assert status == 200 and image_download == wkfix.PNG
        assert headers['Content-Disposition'].startswith('attachment')
        assert headers['Content-Type'] == 'application/octet-stream'

        missing_image = '/wekan/file?' + grain_board.replace(
            'grain-files.zip', 'grain-missing-attachment.zip') + '&file=a2'
        status, _, missing_detail = request('GET', missing_image + '&view=1')
        assert status == 200 and b'<img' not in missing_detail and b'>Download</a>' not in missing_detail
        assert request('GET', missing_image)[0] == 404
        for language in ('ar', 'en'):
            status, headers, error_page = request('GET', missing_image + '&preview=1&lang=' + language)
            assert status == 404 and headers['Content-Language'] == language
            assert b'<form method="get" action="/wekan/file">' in error_page
            assert b'name="preview" value="1"' in error_page
            assert b'name="file" value="a2"' in error_page
        status, headers, payload = request('GET', '/wekan/file?' + grain_board + '&file=a2&preview=1')
        assert status == 200 and payload == wkfix.PNG and headers['Content-Type'] == 'image/png'
        assert request('GET', '/wekan/file?' + grain_files + '&board=b1&card=c2&file=a1')[0] == 404
        status, _, wrapped = request('GET', '/wekan/file?' +
                                     grain_board.replace('grain-files.zip', 'grain-wrapped-files.zip') + '&file=a1')
        assert status == 200 and wrapped == request('GET', '/wekan/file?' + grain_board + '&file=a1')[2]
        for backup in ('grain-nested.zip', 'grain-nested-db.zip', 'grain-unicode.zip', 'grain-explicit-directories.zip', 'grain-deflated.zip', 'grain-streamed.zip', 'grain-zip64-members.zip', 'grain-zip64-directory.zip', 'grain-with-comment.zip', 'grain-long-comment.zip'):
            query = grain_board.replace('grain-files.zip', backup)
            status, _, card = request('GET', '/wekan/card?' + query)
            assert status == 200 and b'file=a1' in card, (backend, backup)
            status, _, payload = request('GET', '/wekan/file?' + query + '&file=a1')
            assert status == 200 and payload == wkfix.TEXT, (backend, backup)
        rejected = '/wekan/boards?' + urlencode(dict(root='0', grain='grain-dotdot.zip', sessionId=admin))
        assert request('GET', rejected)[0] == 404
        ambiguous = '/wekan/boards?' + urlencode(dict(root='0', grain='grain-ambiguous.zip', sessionId=admin))
        assert request('GET', ambiguous)[0] == 404
        assert request('GET', ambiguous.replace('grain-ambiguous.zip', 'grain-nested-ambiguous.zip'))[0] == 404

        status, _, avatars = request('GET', '/wekan/avatars?' + grain_files)
        assert status == 200 and b'avatar=a2' in avatars and b'avatar=a1' not in avatars, (status, avatars)
        status, _, payload = request('GET', '/wekan/avatars?' + grain_files + '&avatar=a2')
        assert status == 200 and payload == wkfix.PNG
        for language in ('ar', 'en'):
            status, headers, missing_avatar = request(
                'GET', '/wekan/avatars?' + grain_files + '&avatar=a1&lang=' + language)
            assert status == 404 and headers['Content-Language'] == language
            assert b'<form method="get" action="/wekan/avatars">' in missing_avatar
            assert b'name="avatar" value="a1"' in missing_avatar
            assert b'name="grain" value="grain-files.zip"' in missing_avatar
        nested_avatar = '/wekan/avatars?' + grain_files.replace('grain-files.zip', 'grain-nested.zip') + '&avatar=a2'
        status, headers, partial_avatar = request('GET', nested_avatar, extra_headers={'Range': 'bytes=0-7'})
        assert status == 206 and partial_avatar == wkfix.PNG[:8]
        assert headers['Content-Range'] == f'bytes 0-7/{len(wkfix.PNG)}'
        status, headers, head = request('HEAD', nested_avatar, extra_headers={'Range': 'bytes=0-1'})
        assert status == 200 and head == b'' and headers['Content-Length'] == str(len(wkfix.PNG))
        assert headers['Accept-Ranges'] == 'bytes' and 'Content-Range' not in headers


        for backup in ('grain-wrapped-files.zip', 'grain-nested.zip', 'grain-nested-db.zip', 'grain-unicode.zip', 'grain-explicit-directories.zip', 'grain-deflated.zip', 'grain-streamed.zip', 'grain-zip64-members.zip', 'grain-zip64-directory.zip', 'grain-with-comment.zip', 'grain-long-comment.zip'):
            wrapped_avatars = grain_files.replace('grain-files.zip', backup)
            status, _, payload = request('GET', '/wekan/avatars?' + wrapped_avatars + '&avatar=a2')
            assert status == 200 and payload == wkfix.PNG, backup

        bad_grain = '/wekan/boards?' + urlencode(dict(root='0', grain='grain-wal.zip', sessionId=admin))
        assert request('GET', bad_grain)[0] == 404
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-invalid-wal.zip'))[0] == 404
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-mismatched-wal.zip'))[0] == 404
        for filename in ('wekan.sqlite-wal.zip', 'wekan.wal.zip', 'wekan.db-wal.zip', 'grain-wrapped-wal.zip',
                         'grain-nested-wal.zip', 'grain-db-short-wal.zip'):
            grain_wal_url = '/wekan/boards?' + urlencode(dict(root='0', grain=filename, sessionId=admin))
            status, _, recovered = request('GET', grain_wal_url)
            assert status == 200 and b'Only in the backup WAL' in recovered and b'Second domain board' not in recovered
        for filename in ('wekan.sqlite-journal.zip', 'wekan.nal.zip', 'wekan.db-journal.zip', 'grain-db-short-journal.zip'):
            grain_journal_url = '/wekan/boards?' + urlencode(dict(root='0', grain=filename, sessionId=admin))
            status, _, recovered = request('GET', grain_journal_url)
            assert status == 200 and b'Second domain board' in recovered and b'Uncommitted board title' not in recovered
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-bad-journal.zip'))[0] == 404
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-conflicting-journals.zip'))[0] == 404
        for filename in ('grain-mixed-wal-first.zip', 'grain-mixed-journal-first.zip'):
            assert request('GET', bad_grain.replace('grain-wal.zip', filename))[0] == 404, filename
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-mismatched-journal.zip'))[0] == 404
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-super-journal.zip'))[0] == 404
        assert request('GET', bad_grain.replace('grain-wal.zip', 'grain-unrelated-super-journal.zip'))[0] == 404
        for filename in ('grain-linked-super-journal.zip', 'grain-relocated-super-journal.zip',
                         'grain-windows-super-journal.zip', 'grain-wrapped-journal.zip',
                         'grain-wrapped-short-journal.zip', 'grain-nested-journal.zip'):
            status, _, recovered = request('GET', bad_grain.replace('grain-wal.zip', filename))
            assert status == 200 and b'Second domain board' in recovered and b'Uncommitted board title' not in recovered, (backend, filename, status, recovered[-800:])



        assert request('GET', '/wekan/boards?root=0&grain=grain.zip&sessionId=' + local,
                       host='localhost')[0] == 403

        large_url = '/wekan/archive?' + urlencode(dict(root='0', archive='large-export.zip', sessionId=admin))
        status, _, large_page = request('GET', large_url)
        assert status == 200 and b'member=large.bin' in large_page
        status, headers, (length, actual) = request('GET', large_url + '&member=large.bin', hash_body=True)
        assert status == 200 and length == 65 * 1024 * 1024 and headers['Content-Length'] == str(length)
        digest = hashlib.sha256()
        for _ in range(65):
            digest.update(b'x' * (1024 * 1024))
        assert actual == digest.digest()
        status, headers, tail = request('GET', large_url + '&member=large.bin',
                                        extra_headers={'Range': 'bytes=-16'})
        assert status == 206 and tail == b'x' * 16
        assert headers['Content-Length'] == '16'
        assert headers['Content-Range'] == f'bytes {length - 16}-{length - 1}/{length}'

        bad_crc_url = '/wekan/archive?' + urlencode(dict(root='0', archive='bad-crc.zip', sessionId=admin))
        assert request('GET', bad_crc_url)[0] == 200
        assert request('GET', bad_crc_url + '&member=damaged.bin')[0] == 404

        assert request('GET', '/wekan/archive?root=0&archive=Example+board.zip&sessionId=' + local,
                       host='localhost')[0] == 403

        status, _, arabic_overview = page('/wekan', lang='ar')
        assert status == 200
        for domain in ('one.example', 'broken.example'):
            assert re.search(r'<tr><th scope="row" align="right"><a [^>]+>' +
                             re.escape(domain) + r'</a></th><td', arabic_overview), domain
        row = re.search(r'<tr><th scope="row" align="left"><a [^>]*>one\.example</a></th>(.*?)</tr>', body).group(1)
        cells = re.findall(r'<td[^>]*>(.*?)</td>', row)
        sizes = len(wkfix.TEXT) + len(wkfix.PNG) + 7 + 7 + 7 + 11 + 3
        large_fixture = env.get('WELITE_TEST_GRID_FIXTURE') == '1' and env.get('WELITE_TEST_LARGE_GRID') in ('1', 'wide')
        if large_fixture:
            sizes += wkfix.LARGE_GRID_FULL_CHUNKS * wkfix.LARGE_GRID_CHUNK + len(wkfix.LARGE_GRID_TAIL)
        assert cells[:4] == ['wekan', '3', '5', '8' if large_fixture else '7'], cells
        assert cells[4].split()[0] == str(sizes), cells
        assert body.count('No readable WeKan database was found.') == 4, body
        # The new message in another language, from the shared WeKan catalogs.
        fi = json.loads((ROOT / 'i18n/data/fi.jsn').read_text())['wekan-data-no-database']
        status, _, finnish = page('/wekan', lang='fi')
        assert status == 200 and finnish.count(fi) == 4 and 'lang="fi"' in finnish, fi
        acehnese_message = json.loads((ROOT / 'i18n/data/ace.jsn').read_text())['wekan-data-no-database']
        assert acehnese_message != 'No readable WeKan database was found.'
        status, headers, acehnese = request('GET', '/wekan/boards?' + urlencode(dict(
            root='0', domain='nodb.example', sessionId=admin, lang='ace')))
        assert status == 404 and headers['Content-Language'] == 'ace'
        assert acehnese_message.encode() in acehnese
        assert b'<option value="ace" lang="ace" dir="ltr" selected="selected">' in acehnese
        status, headers, regional = request('GET', '/wekan/boards?' + urlencode(dict(
            root='0', domain='nodb.example', sessionId=admin, lang='af_ZA')))
        assert status == 404 and headers['Content-Language'] == 'af-ZA'
        assert b'<option value="af_ZA" lang="af-ZA" dir="ltr" selected="selected">' in regional

        status, _, body = page('/wekan/boards', root='0', domain='one.example')
        assert status == 200
        assert 'Garden &lt;b&gt;&amp;&lt;/b&gt; board' in body and '<b>&</b>' not in body
        row = re.search(r'board=b1[^>]*>Garden.*?</tr>', body).group(0)
        board_counts = re.findall(r'<td>([^<]*)</td>', row)[-4:]
        assert board_counts[:3] == ['2', '4', '7' if large_fixture else '6'], row
        assert board_counts[3].split()[0] == str(sizes - 3), row
        assert 'Old archive</a> <small>(Archived)</small>' in body and 'template-container' in body

        status, _, board = page('/wekan/board', root='0', domain='one.example', board='b1')
        assert status == 200
        assert '&lt;script&gt;alert(1)&lt;/script&gt;' in board and '<script' not in board.lower(), board
        heads = re.findall(r'<th scope="col" align="left" valign="top">([^<]*)</th>', board)
        assert heads == ['Swimlanes / Lists', 'To do (1)', 'Doing (1)', 'Lane two only (1)'], heads
        lanes = re.findall(r'<tr><th scope="row" align="left" valign="top">([^<]*)</th>', board)
        assert lanes == ['Default', 'Second lane'], lanes
        for gone in ['Archived card', 'Archived list', 'Archived lane', 'Old card']:
            assert gone not in board, gone
        assert '<font color="#' in board and '[Urgent]' in board and '[green]' in board
        assert 'Members: alice' in board and 'Assignees: bob' in board
        assert 'Due: 2026-11-19 12:34 UTC' in board and 'Checklists 1/2' in board and 'Comments 1' in board
        assert 'Attachments 4' in board and f'Attachments {3 if large_fixture else 2}' in board
        assert f'Cards: 4 &nbsp; Attachments: {7 if large_fixture else 6}' in board
        # Second-lane list only in its own lane: the first row has an empty cell under it.
        first = board.split('<tr><th scope="row" align="left" valign="top">Default</th>')[1].split('<tr><th scope="row" align="left" valign="top">')[0]
        assert first.endswith('<td valign="top">&nbsp;</td></tr>') and 'Second lane card' not in first, first

        status, _, card = page('/wekan/card', root='0', domain='one.example', board='b1', card='c1')
        assert status == 200
        assert '<h1>&lt;script&gt;alert(1)&lt;/script&gt;</h1>' in card and '<script' not in card.lower()
        assert 'Line one<br>&lt;b&gt;bold&lt;/b&gt; &amp; more' in card
        assert '<th scope="row" align="left">Notes</th><td>Text &lt;value&gt;</td>' in card
        assert '<th scope="row" align="left">Priority</th><td>High</td>' in card
        assert '<th scope="row" align="left">Deadline</th><td>2026-11-23 12:34 UTC</td>' in card
        assert '<th scope="row" align="left">Approved</th><td>[x] Yes</td>' in card
        assert '<li>[x] Dig</li>' in card and '<li>[ ] Plant &lt;seeds&gt;</li>' in card
        assert '<b>bob</b>' in card and 'Looks &lt;i&gt;good&lt;/i&gt;' in card
        assert 'gone.txt' not in card and 'notes.txt' in card and 'photo.png' in card
        assert card.count('>Download</a>') == 2, card
        assert '>Not found</td>' in card

        def file(fid, card='c1', hash_body=False, **extra):
            return request('GET', '/wekan/file?' + urlencode(dict(root='0', domain='one.example', board='b1', card=card,
                                                                 file=fid, sessionId=admin, **extra)), hash_body=hash_body)
        avatar_url = '/wekan/avatars?' + urlencode(dict(root='0', domain='one.example', sessionId=admin))
        status, headers, raw = request('GET', avatar_url)
        assert status == 200 and b'photo.png' in raw and b'avatar=a2' in raw
        assert b'avatar=a1' not in raw and b'avatar=a5' not in raw
        raw_list = raw
        status, headers, raw = request('GET', avatar_url + '&avatar=a2')
        assert status == 200 and raw == wkfix.PNG and headers['Content-Disposition'].startswith('attachment;')
        if env.get('WELITE_TEST_GRID_FIXTURE') == '1':
            assert b'avatar=grid-avatar' in raw_list
            status, headers, raw = request('GET', avatar_url + '&avatar=grid-avatar')
            assert status == 200 and raw == wkfix.PNG and headers['Content-Disposition'].startswith('attachment;')
            for avatar in ('a6', 'wrong-owner'):
                status, _, _ = request('GET', avatar_url + '&avatar=' + avatar)
                assert status == 404
        for avatar in ('a1', 'a5', '../a2'):
            status, _, raw = request('GET', avatar_url + '&' + urlencode(dict(avatar=avatar)))
            assert status == 404 and b'SECRET' not in raw and raw != wkfix.TEXT
        status, _, raw = request('GET', '/wekan/avatars?root=0&domain=one.example&avatar=a2&sessionId=' + local,
                                 host='localhost')
        assert status in (401, 403) and raw != wkfix.PNG
        status, headers, raw = file('a1')
        assert status == 200 and raw == wkfix.TEXT, (status, raw)
        assert headers['Content-Disposition'].startswith('attachment;') and headers['Content-Type'] == 'application/octet-stream'
        status, headers, raw = file('a2', preview='1')
        assert status == 200 and raw == wkfix.PNG and headers['Content-Type'] == 'image/png'
        assert headers['Content-Disposition'].startswith('inline;')
        status, _, raw = file('a1', view='1')
        assert status == 200 and b'<pre style="white-space:pre-wrap;word-wrap:break-word">Garden notes\nline two &amp; &lt;tags&gt;\n</pre>' in raw, raw
        status, _, raw = file('a2', view='1')
        assert status == 200 and b'src="/wekan/file?' in raw and b'preview=1' in raw
        status, _, raw = file('a6', card='c2', view='1')
        assert status == 200 and b'gridfs' in raw
        if env.get('WELITE_TEST_GRID_FIXTURE') == '1':
            assert b'>Download</a>' in raw
            status, headers, downloaded = file('a6', card='c2')
            assert status == 200 and downloaded == wkfix.GRID_BYTES and headers['Content-Disposition'].startswith('attachment;')
            if large_fixture:
                status, headers, (size, actual_digest) = file('large-grid', card='c2', hash_body=True)
                assert status == 200 and headers['Content-Disposition'].startswith('attachment;')
                assert size == wkfix.LARGE_GRID_FULL_CHUNKS * wkfix.LARGE_GRID_CHUNK + len(wkfix.LARGE_GRID_TAIL)
                assert headers["Content-Length"] == str(size)
                digest = hashlib.sha256()
                for chunk in wkfix.large_grid_chunks():
                    digest.update(chunk)
                assert actual_digest == digest.digest()
        if wkfix.object_provider():
            object_args = dict(root='0', domain='one.example', board='b2', card='c5', file='a9', sessionId=admin)
            object_url = '/wekan/file?' + urlencode(object_args)
            status, headers, payload = request('GET', object_url)
            assert status == 200 and payload == b'old' and headers['Content-Disposition'].startswith('attachment;'), (status, payload)
            status, _, detail = request('GET', object_url + '&view=1')
            assert status == 200 and b'>Download</a>' in detail
            avatar_base = '/wekan/avatars?' + urlencode(dict(root='0', domain='one.example', sessionId=admin))
            status, _, listing = request('GET', avatar_base)
            assert status == 200 and b'avatar=object-avatar' in listing
            status, _, payload = request('GET', avatar_base + '&avatar=object-avatar')
            assert status == 200 and payload == wkfix.PNG

        # NEGATIVE: path traversal, symlinks and ids that do not belong together.
        for fid, cid in [('a3', 'c1'), ('../../secret', 'c1'), ('a5', 'c2'), ('a6', 'c1'), ('a1', 'c2'), ('a7', 'c1'),
                         ('a9', 'c1'), ('a9', 'c5'), ('missing', 'c1'), ('../../../etc/passwd', 'c1')]:
            status, _, raw = file(fid, card=cid)
            assert status == 404 and b'SECRET' not in raw and b'root:' not in raw, (fid, cid, status, raw[:200])
        for query in [dict(domain='../weddy/domains/one.example'), dict(domain='one.example/../two.example'),
                      dict(domain='link.example'), dict(domain='Bad_Name'), dict(root='99'), dict(root='-1'),
                      dict(db='../wekan'), dict(db='wekan.sqlite'), dict(db='local'), dict(board='tb'),
                      dict(board='../b1')]:
            args = dict(dict(root='0', domain='one.example', board='b1', card='c1', file='a1'), **query)
            status, _, raw = request('GET', '/wekan/file?' + urlencode(dict(args, sessionId=admin)))
            assert status == 404 and raw != wkfix.TEXT, (query, status)
            status, _, raw = request('GET', '/wekan/board?' + urlencode(dict(args, sessionId=admin)))
            assert status == 404 and b'Garden' not in raw, (query, status)
        status, _, raw = page('/wekan/card', root='0', domain='one.example', board='b1', card='c5')
        assert status == 404 and 'Old card' not in raw
        # NEGATIVE: malformed and missing databases.
        for domain in ['broken.example', 'corrupt.example', 'plain.example', 'nodb.example', 'absent.example']:
            status, _, raw = page('/wekan/boards', root='0', domain=domain)
            assert status == 404 and ('No readable WeKan database was found.' in raw), (domain, status)
        # The other roots: Docker-style WRITABLE_PATH and the Snap files folder.
        for root in ['1', '2']:
            status, _, raw = page('/wekan/board', root=root, domain='', board='tb')
            assert status == 200 and 'Only card in two' in raw and 'Backlog (1)' in raw, (root, raw)
        assert request('GET', '/wekan/card?' + urlencode(dict(root='0', domain='one.example', board='b1', card='c1',
                                                              sessionId=admin, lang='ar')))[0] == 200
        if os.environ.get('WELITE_WKDIR_DILLO') == '1' and backend == 'linked':
            from dillo import check_data_pages
            first_path = '/wekan?' + urlencode(dict(sessionId=admin, lang='en'))
            routes = [
                ('/wekan/boards', {'root': '0', 'domain': 'one.example'}, b'Garden &lt;b&gt;'),
                ('/wekan/board', {'board': 'b1'}, b'wekan-kanban'),
                ('/wekan/card', {'card': 'c1'}, b'Plant &lt;seeds&gt;'),
                ('/wekan/file', {'file': 'a1', 'view': '1'}, b'Garden notes'),
            ]
            base = f'http://127.0.0.1:{listen}'
            check_data_pages(base, first_path, routes)
            if os.environ.get('WELITE_NETSURF') == '1':
                check_data_pages(base, first_path, routes, 'NetSurf')
        if os.environ.get('WELITE_WKDIR_PLAYWRIGHT'):
            browser_path = '/wekan?' + urlencode(dict(sessionId=admin, lang='ar'))
            subprocess.run(['node', str(ROOT / 'tests/wkdir/browser.cjs'),
                            f'http://127.0.0.1:{listen}' + browser_path], check=True)
        print('PASS: WeKan data pages over HTTP (%s SQLite)' % backend)
    finally:
        proc.terminate()
        proc.wait(20)
        log.close()


def unavailable_sidecars_checks(tmp, builds, base_env):
    cases = [
        ('missing-shm', ('wekan.wal',)),
        ('missing-wal', ('wekan.sqlite-shm',)),
        ('rollback', ('wekan.nal',)),
        ('mixed', ('wekan.sqlite-wal', 'wekan.sqlite-shm', 'wekan.wal', 'wekan.shm')),
    ]
    for name, sidecars in cases:
        files = tmp / name / 'files'
        wkfix.write_from_dump('two', files / 'db')
        for sidecar in sidecars:
            (files / 'db' / sidecar).touch()
        before = snapshot(files)
        env = dict(base_env, WELITE_WEKAN_ROOTS=str(files))
        for build in builds.values():
            result = subprocess.run(command(build / 'harness/wkdir', 'open', '0', '', 'wekan', 'boards'),
                                    env=env, capture_output=True, text=True)
            assert result.returncode == 3 and result.stdout.startswith('unreadable|'), (name, result)
        assert snapshot(files) == before, name
    print('PASS: incomplete and conflicting sidecars and short rollback journals are refused')


@contextmanager
def object_fixture(tmp):
    provider = wkfix.object_provider()
    if not provider:
        yield {}
        return
    assert shutil.which('rclone'), 'The object fixture needs rclone'
    s3 = os.environ.get('WELITE_TEST_OBJECTS') == 's3'
    objects = tmp / 'object-root/fixtures' if s3 or provider == 'gcs' else tmp / 'objects'
    objects.mkdir(parents=True)
    archived = objects / 'archives/2026/a9-original-old.txt'
    archived.parent.mkdir(parents=True)
    archived.write_bytes(b'old')
    (objects / 'object-avatar-original-remote.png').write_bytes(wkfix.PNG)
    env = {'WELITE_WEKAN_OBJECT_REMOTES': json.dumps({'0': {'one.example': {provider: 'welitetest:'}}})}
    if provider == 's3' and not s3:
        env.update(RCLONE_CONFIG_WELITETEST_TYPE='alias', RCLONE_CONFIG_WELITETEST_REMOTE=str(objects))
        yield env
        return

    listen = port()
    if s3:
        server_env = os.environ
        args = ['rclone', 'serve', 's3', str(objects.parent), '--read-only', '--addr', f'127.0.0.1:{listen}',
                '--auth-key', 'fixture,local-fixture-only']
        env.update(RCLONE_CONFIG_WELITETEST_TYPE='s3',
                   RCLONE_CONFIG_WELITETEST_PROVIDER='Other',
                   RCLONE_CONFIG_WELITETEST_ENDPOINT=f'http://127.0.0.1:{listen}',
                   RCLONE_CONFIG_WELITETEST_ACCESS_KEY_ID='fixture',
                   RCLONE_CONFIG_WELITETEST_SECRET_ACCESS_KEY='local-fixture-only',
                   RCLONE_CONFIG_WELITETEST_FORCE_PATH_STYLE='true')
        env['WELITE_WEKAN_OBJECT_REMOTES'] = json.dumps({'0': {'one.example': {provider: 'welitetest:fixtures'}}})
    elif provider == 'gcs':
        emulator = os.environ.get('FAKE_GCS_SERVER', 'fake-gcs-server')
        endpoint = f'http://127.0.0.1:{listen}'
        server_env = os.environ
        args = [emulator, '-scheme', 'http', '-host', '127.0.0.1', '-port', str(listen),
                '-backend', 'memory', '-data', str(objects.parent), '-external-url', endpoint]
        env.update(RCLONE_CONFIG_WELITETEST_TYPE='google cloud storage',
                   RCLONE_CONFIG_WELITETEST_ANONYMOUS='true',
                   RCLONE_CONFIG_WELITETEST_ENDPOINT=endpoint + '/storage/v1/')
        remote = 'welitetest:fixtures'
        env['WELITE_WEKAN_OBJECT_REMOTES'] = json.dumps({'0': {'one.example': {provider: 'welitetest:fixtures'}}})
    elif provider == 'azure':
        azurite = os.environ.get('AZURITE_BLOB', 'azurite-blob')
        account = 'devstoreaccount1'  # Azurite and rclone's built-in local emulator account.
        server_env = dict(os.environ)
        server_env.pop('AZURITE_ACCOUNTS', None)
        args = [azurite, '--blobHost', '127.0.0.1', '--blobPort', str(listen),
                '--location', str(tmp / 'azurite'), '--skipApiVersionCheck']
        env.update(RCLONE_CONFIG_WELITETEST_TYPE='azureblob',
                   RCLONE_CONFIG_WELITETEST_USE_EMULATOR='true',
                   RCLONE_CONFIG_WELITETEST_ENDPOINT=f'http://127.0.0.1:{listen}/{account}')
        remote = 'welitetest:fixtures'
        env['WELITE_WEKAN_OBJECT_REMOTES'] = json.dumps({'0': {'one.example': {provider: remote}}})
    else:
        server_env = os.environ
        args = ['rclone', 'serve', 'webdav', str(objects), '--read-only', '--addr', f'127.0.0.1:{listen}']
        env.update(RCLONE_CONFIG_WELITETEST_TYPE='webdav',
                   RCLONE_CONFIG_WELITETEST_URL=f'http://127.0.0.1:{listen}',
                   RCLONE_CONFIG_WELITETEST_VENDOR='other')

    with (tmp / f'{provider}.log').open('w+') as log:
        server = subprocess.Popen(args, env=server_env, stdout=log, stderr=log)
        try:
            for _ in range(100):
                if server.poll() is not None:
                    log.seek(0)
                    raise AssertionError(log.read())
                try:
                    with socket.create_connection(('127.0.0.1', listen), timeout=1):
                        break
                except OSError:
                    time.sleep(.05)
            else:
                raise AssertionError(f'{provider} test server did not start')
            if provider in ('azure', 'gcs'):
                rclone_env = dict(os.environ, **{k: v for k, v in env.items() if k.startswith('RCLONE_')})
                if provider == 'azure':
                    subprocess.run(['rclone', 'copy', str(objects), remote], env=rclone_env, check=True, timeout=30)
            else:
                before = snapshot(objects)
            yield env
            if provider in ('azure', 'gcs'):
                files = {item.relative_to(objects).as_posix(): item for item in objects.rglob('*') if item.is_file()}
                for key, item in files.items():
                    actual = subprocess.check_output(['rclone', 'cat', remote + '/' + key], env=rclone_env, timeout=30)
                    assert actual == item.read_bytes(), key
                after = subprocess.check_output(['rclone', 'lsf', '--recursive', '--files-only', remote],
                                                env=rclone_env, text=True, timeout=30)
                assert sorted(after.splitlines()) == sorted(files)
            else:
                assert snapshot(objects) == before, f'Object downloads changed {provider} storage'
        finally:
            server.terminate()
            server.wait(timeout=10)


def main():
    tmpdir = os.environ.get('TMPDIR')
    assert tmpdir, 'Set TMPDIR to a directory under the parent .tools/tmp'
    ferret = wkfix.ferretdb()
    if wkfix.SHORT_SIDECARS or wkfix.object_provider() or os.environ.get('WELITE_TEST_LARGE_GRID') in ('1', 'wide'):
        assert ferret, 'The selected fixture requires a FerretDB binary'
    with tempfile.TemporaryDirectory(prefix='wkdir-', dir=tmpdir) as directory:
        with object_fixture(Path(directory)) as object_env:
            run_fixture(Path(directory), ferret, object_env)


def run_fixture(tmp, ferret, object_env):
    roots, running = make_tree(tmp, ferret)
    env = dict(os.environ, WELITE_WEKAN_ROOTS=';'.join(map(str, roots)),
               WELITE_TEST_GRID_FIXTURE='1' if ferret else '0')
    env.pop('WELITE_SHORT_NAMES', None)
    env.update(object_env)
    builds = {}
    for backend, flags in [('linked', []), ('cli', ['-dWLDB_CLI'])]:
        compile_program(ROOT / 'tests/wkdir.lpr', tmp / 'build' / backend / 'harness', flags)
        compile_program(ROOT / 'src/wlhttp.lpr', tmp / 'build' / backend / 'server', flags)
        builds[backend] = tmp / 'build' / backend
    before = snapshot(*roots)
    try:
        if running:
            dbdir = roots[0] / 'domains/one.example/files/db'
            sidecars = ('wekan.wal', 'wekan.shm') if wkfix.SHORT_SIDECARS else ('wekan.sqlite-wal', 'wekan.sqlite-shm')
            assert all((dbdir / name).is_file() for name in sidecars), 'FerretDB keeps a WAL'
            for backend in builds:
                harness_checks(builds[backend] / 'harness/wkdir', env, live=True)
                http_checks(builds[backend] / 'server/wlhttp', roots, tmp, backend + '-live', env)
            live_after = snapshot(*roots)
            assert live_after == before, set(live_after.items()) ^ set(before.items())
    finally:
        if running:
            wkfix.stop(*running)
    before = snapshot(*roots)
    for backend in builds:
        harness_checks(builds[backend] / 'harness/wkdir', env, live=False)
        http_checks(builds[backend] / 'server/wlhttp', roots, tmp, backend, env)
    after = snapshot(*roots)
    assert after == before, set(after.items()) ^ set(before.items())
    print('PASS: no file in the WeKan data folders was created, changed or removed')
    unavailable_sidecars_checks(tmp, builds, env)
    if not ferret:
        print('NOTE: FerretDB not found; databases were loaded from the FerretDB-written dumps in tests/wkdir/')


if __name__ == '__main__':
    main()
