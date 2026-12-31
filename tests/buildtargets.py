"""Guard the local cross-build entry points and platform matrices."""
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
shell = (ROOT / 'build.sh').read_text(encoding='utf-8')
batch = (ROOT / 'build.bat').read_text(encoding='utf-8')
amiga = (ROOT / 'build.ami').read_text(encoding='utf-8')

for label in ('Amiga m68k', 'AmigaOS 4.1 PPC', 'MorphOS', 'AROS x86', 'AROS amd64'):
    assert label in shell and label in batch, label

assert 'all|--all' in shell
assert 'build_all' in shell and '[ "$fail" -eq 0 ]' in shell
assert 'if /I "%~1"=="all" goto allcli' in batch
assert 'goto allcli' in batch and 'set "N=27"' in batch
assert '$OUTDIR/all/$code' in shell
assert '%OUTDIR%' + chr(92) + 'all' + chr(92) in batch
assert 'cross-build-report.txt' in shell

for target in ('ami68k', 'amios4', 'morphos', 'arosx86', 'arosx64', 'arosppc'):
    assert target in shell and target in batch and target in amiga, target

for platform in ('freebsd', 'netbsd', 'openbsd'):
    assert platform in shell and platform in batch and platform in amiga, platform

for script in (shell, batch, amiga):
    assert '-dWLDB_CLI' in script

print('PASS: build.sh, build.bat and build.ami expose the Amiga, AROS and BSD all-target matrices')
