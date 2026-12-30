"""Read real board, card and multi-board downloads on both SQLite drivers."""
import io
import json
from pathlib import Path
import re
import sqlite3
from urllib.parse import urlencode
import zipfile

import view


def run(request, auth, board_id, lane, list_id, card_id, db_path, cookie_value):
    board = '/api/boards/' + board_id
    card = board + '/lists/' + list_id + '/cards/' + card_id
    start = '2026-03-29T00:59:00.000Z'
    due = '2026-03-29T01:00:00.000Z'
    end = '2026-07-14T22:30:00.000Z'
    with sqlite3.connect(db_path) as db:
        db.execute('UPDATE cards SET startAt=?,dueAt=?,endAt=? WHERE id=?', (start, due, end, card_id))
        db.execute("UPDATE users SET profile_json=? WHERE username='owner'",
                   (json.dumps(dict(language='fi', dateFormat='MM-DD-YYYY')),))
    fi = json.loads((Path(__file__).resolve().parents[1]/'i18n/data/fi.jsn').read_text())
    prefs = dict(tz='Europe/Helsinki', dateFormat='DD-MM-YYYY', lang='en')

    def get(path, **options):
        code, _, data, _ = request('GET', path+'?'+urlencode(options), headers=auth)
        assert code == 200, (code, path, data[:150])
        return data

    def workbook(path, **options):
        with zipfile.ZipFile(io.BytesIO(get(path, **options))) as archive:
            return '\n'.join(archive.read(k).decode() for k in archive.namelist()
                             if k.startswith('xl/worksheets/') and k.endswith('.xml'))

    def expect_dates(text):
        for value in ('29-03-2026 02:59', '29-03-2026 04:00', '15-07-2026 01:30'):
            assert value in text, (value, text[:1400])
        assert start not in text and due not in text and end not in text

    for url in (board, card):
        excel = workbook(url+'/exportExcel', **prefs)
        expect_dates(excel)
        assert fi['card-due'] in excel and fi['title'] in excel
        pdf = get(url+'/exportPDF', **prefs)
        assert pdf.startswith(b'%PDF')
        text = '\n'.join(bytes.fromhex(run.decode()).decode('cp1252', 'replace')
                         for run in re.findall(rb'<([0-9A-Fa-f]+)>\s*Tj', pdf))
        expect_dates(text)
    expect_dates(workbook('/api/export-all-boards/excel', boardIds=board_id, **prefs))
    for chart in ('leadTime', 'controlChart'):
        report = workbook(board+'/charts/'+chart+'/exportExcel', **prefs)
        assert '15-07-2026 01:30' in report and end not in report, (chart, report[:1400])
    assert fi['board-view-time'] in workbook(board+'/charts/time/exportExcel', **prefs)
    table = workbook(board+'/exportExcel', fields='dates', **prefs)
    expect_dates(table)
    print('PASS: translated XLSX and PDF dates across DST, midnight, card and multi-board exports')

    # Query format wins when valid. An invalid override keeps the saved format.
    path = board+'/exportExcel'
    assert '03-29-2026 00:59 UTC' in workbook(path, dateFormat='unknown', tz='No/SuchZone')
    assert '03-29-2026 00:59 UTC' in workbook(path, tz='z'*65)
    day = workbook(path, dateFormat='DD-MM-YYYY-date-only', tz='Europe/Helsinki')
    assert '15-07-2026' in day and '15-07-2026 01:30' not in day
    with sqlite3.connect(db_path) as db:
        db.execute("UPDATE users SET profile_json='{}' WHERE username='owner'")
    assert fi['card-due'] in workbook(path, lang='fi')
    assert '2026-03-28 20:59' in workbook(path, tz='America/New_York')
    assert '2026-03-29 06:44' in workbook(path, tz='Asia/Kathmandu')
    assert '2026-03-29 00:59 UTC' in workbook(path)
    print('PASS: request and profile precedence, date-only formatting, fractional offsets and UTC fallback')

    for suffix in ('/export', '/export/csv'):
        data = get(board+suffix, **prefs)
        for value in (start, due, end):
            assert value.encode() in data, (suffix, value, data[:200])
    print('PASS: CSV and JSON retain original timestamps')

    with sqlite3.connect(db_path) as db:
        db.execute("UPDATE cards SET startAt=?,dueAt=?,endAt=? WHERE id=?",
                   ('2026-10-25T03:30:00+03:00', '2026-10-25T03:30:00+02:00', '2026-07-14', card_id))
        today = db.execute("SELECT strftime('%d-%m-%Y','now')").fetchone()[0]
    autumn = workbook(path, **prefs)
    assert autumn.count('25-10-2026 03:30') >= 2
    west = workbook(path, tz='America/New_York', dateFormat='MM-DD-YYYY')
    assert '07-14-2026' in west and '07-13-2026' not in west
    daily = workbook(board+'/charts/burndown/exportExcel', tz='America/New_York', dateFormat='DD-MM-YYYY')
    assert today in daily
    print('PASS: fall DST overlap, date-only values and chart calendar days')


if __name__ == '__main__':
    view.main(run)
