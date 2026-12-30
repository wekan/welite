"""Check the generated tables and compare native functions with the matching WeKan checkout."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('wekan', nargs='?', type=Path, default=ROOT.parents[2])
wekan = parser.parse_args().wekan.resolve()
node = shutil.which(os.environ.get('NODE', 'node'))
if not node:
    raise SystemExit('Set NODE or put node on PATH')
env = dict(os.environ, NODE=node, WEKAN=str(wekan), PATH=str(Path(node).parent)+os.pathsep+os.environ['PATH'])
tmp = Path(env.get('TMPDIR') or ROOT/'.tools/tmp').resolve()
tmp.mkdir(parents=True, exist_ok=True)
env['TMPDIR'] = str(tmp)


def run(*args):
    subprocess.run(args, env=env, cwd=ROOT, check=True)


for script in ('gencardst', 'genprefs'):
    run(sys.executable, '-IB', 'releases/'+script+'.py', wekan, '--check')
run(node, 'releases/depgen.mjs', wekan, '--check')
run(node, 'releases/reactgen.mjs', wekan, '--check')
run(node, 'releases/boardset.cjs', wekan, '--check')
run(sys.executable, '-IB', 'tests/datefmt.py')
with tempfile.TemporaryDirectory(dir=tmp, prefix='corecmp-') as name:
    for unit, script in [('cardcore', 'cardcmp'), ('transcmp', 'transcmp'), ('presets', 'presets'), ('reactcmp', 'reactcmp'), ('depcmp', 'depcmp')]:
        run(env.get('FPC', 'fpc'), '-B', '-Cr', '-Co', '-Fusrc', '-FU'+name, '-FE'+name, 'tests/'+unit+'.lpr')
        exe = Path(name)/(unit+'.exe' if os.name == 'nt' else unit)
        if unit == 'cardcore':
            run(exe)
        run(node, 'tests/'+script+'.cjs', exe, wekan)
