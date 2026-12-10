"""Check String Template replacement with and without a loadable PCRE2."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = root / 'src/wlregex.pas'
with tempfile.TemporaryDirectory(prefix='wlstrregex-', dir=os.environ['TMPDIR']) as directory:
    for mode in ('normal', 'portable'):
        out = Path(directory) / mode
        out.mkdir()
        unit_dir = source.parent
        if mode == 'portable':
            # Use a private copy of the unit and replace every library candidate.
            text = source.read_text()
            text, count = re.subn(r"LoadLibrary\('[^']+'\)",
                                  "LoadLibrary('welite-test-pcre2-missing')", text)
            assert count > 0
            (out / source.name).write_text(text)
            unit_dir = out
        subprocess.run(
            [os.environ.get('FPC', 'fpc'), '-B', '-Cr', '-Co', '-Ci',
             '-Fu' + str(unit_dir), '-FU' + str(out), '-FE' + str(out),
             str(root / 'tests/strregex.lpr')],
            cwd=out, check=True,
        )
        executable = out / ('strregex.exe' if os.name == 'nt' else 'strregex')
        subprocess.run([str(executable), mode], cwd=out, check=True)
