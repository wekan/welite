#!/usr/bin/env python3
"""Build a native Lazarus controller next to the embedded SQLite server."""
import argparse
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def tray(work, language):
    catalog = ROOT / 'i18n/data'
    strings = json.loads((catalog / 'en.jsn').read_text(encoding='utf8'))
    locale = catalog / (language + '.jsn')
    if locale.parent != catalog:
        raise ValueError('Invalid language tag')
    strings.update(json.loads(locale.read_text(encoding='utf8')))

    def quote(key):
        return "'" + strings[key].replace("'", "''") + "'"

    icon = (ROOT / 'public/achr192.png').read_bytes()
    with (work / 'tray.inc').open('w', encoding='utf8') as out:
        print('const TrayImage: array[1..%d] of Byte = (' % len(icon), file=out)
        for pos in range(0, len(icon), 32):
            print(','.join(map(str, icon[pos:pos+32])),
                  ',' if pos+32 < len(icon) else ');', sep='', file=out)
        print('DashboardTitle = '+quote('board-view-dashboard')+';', file=out)
        for key in ('view', 'server', 'settings', 'login', 'logout', 'username', 'password', 'refresh', 'boards', 'error'):
            print('Desk'+key+' = '+quote(key)+';', file=out)
        actions = [quote('open'), quote('start'), quote('stop'),
                   quote('stop')+"+' → '+"+quote('start'), quote('path'),
                   quote('blockly-SHORTCUTS_ESCAPE')]
        states = ['bots-status-stopped', 'loading', 'running', 'stop', 'error']
        print('ActionTitles: array[0..5] of string = ('+','.join(actions)+');', file=out)
        print('StateTitles: array[0..4] of string = ('+','.join(map(quote, states))+');', file=out)


def build(args, work):
    fpc = os.environ.get('FPC', 'fpc')
    gui = os.environ.get('DESKTOP_FPC', fpc)
    laz = Path(os.environ['LAZARUS_DIR']).resolve()
    lcl = laz / 'lcl'
    widget = {'darwin': 'cocoa', 'win32': 'win32'}.get(sys.platform, 'gtk2')
    if not (lcl / 'interfaces' / widget).is_dir():
        raise SystemExit('Set LAZARUS_DIR to the Lazarus source directory')
    paths = [lcl / 'interfaces' / widget, lcl / 'interfaces', lcl,
             lcl / 'nonwin32', lcl / 'forms', lcl / 'widgetset',
             laz / 'packager/registration', laz / 'components/lazutils',
             laz / 'components/freetype']
    flags = ['-MObjFPC', '-Scghi', '-O2', '-d'+widget, '-Fi'+str(lcl / 'include'),
             '-Fi'+str(work), '-FU'+str(work), '-FE'+str(work), '-Fusrc']
    if widget == 'cocoa':
        flags.append('-WM10.15')
    tray(work, args.language)
    subprocess.run([gui, *flags, *('-Fu'+str(p) for p in paths),
                    '-owdesk.exe', 'src/wdesk.lpr'], check=True, cwd=ROOT)
    files = ['wdesk.exe', 'wcurrent.exe']
    if args.tests:
        subprocess.run([gui, *flags, '-odeskctrl.exe', 'tests/deskctrl.lpr'],
                       check=True, cwd=ROOT)
        files.append('deskctrl.exe')
    server = work / 'server'
    server.mkdir()
    subprocess.run([sys.executable, '-IB', 'releases/genasset.py',
                    server / 'wlassets.pas', server / 'wlpublic.rc'], check=True, cwd=ROOT)
    subprocess.run([os.environ.get('FPCRES', 'fpcres'), 'wlpublic.rc', '-o',
                    'wlpublic.res', '-of', 'res'], check=True, cwd=server)
    subprocess.run([fpc, '-O1', '-dWLEMBED', '-Fu'+str(server), '-FU'+str(server),
                    '-FE'+str(work), '-owcurrent.exe', 'src/wlhttp.lpr'], check=True, cwd=ROOT)
    dest = args.output.resolve()
    if widget == 'cocoa':
        contents = dest / 'WeLite.app/Contents'
        contents.mkdir(parents=True, exist_ok=True)
        (contents / 'Info.plist').write_bytes(plistlib.dumps(dict(
            CFBundleExecutable='wdesk.exe', CFBundleName='WeLite',
            CFBundleIdentifier='fi.wekan.welite', CFBundlePackageType='APPL',
            NSHighResolutionCapable=True)))
        dest = contents / 'MacOS'
    dest.mkdir(parents=True, exist_ok=True)
    for name in files:
        shutil.copy2(work / name, dest / name)
    print('Built', dest / 'wdesk.exe')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--language', default='en')
    parser.add_argument('--output', type=Path, default=ROOT / 'build/desktop')
    parser.add_argument('--tests', action='store_true', help='include the controller test runner')
    args = parser.parse_args()
    if not os.environ.get('LAZARUS_DIR'):
        parser.error('Set LAZARUS_DIR to the Lazarus source directory')
    scratch = Path(os.environ.get('TMPDIR') or ROOT / 'build/tmp').resolve()
    scratch.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as work:
        build(args, Path(work))
