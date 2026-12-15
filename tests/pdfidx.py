"""Check Unix PDF extractor selection and the output limit."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from pdffixture import sample_pdf

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='pdfidx-', dir=os.environ['TMPDIR']) as directory:
    work = Path(directory)
    source = work / 'probe.lpr'
    source.write_text("""program probe;
{$mode objfpc}{$H+}
uses Classes, SysUtils, wlpdfidx;
var Input: TStream;
begin
  {$IFDEF DARWIN}
  if ParamStr(1) = '--extract-pdfkit' then
  begin
    Write(ExtractPdfWithPDFKit(ParamStr(2), StrToInt(ParamStr(3))));
    Halt;
  end;
  {$ENDIF}
  if ParamCount > 1 then
    Input := TFileStream.Create(ParamStr(2), fmOpenRead)
  else Input := TStringStream.Create('%PDF-1.4' + LineEnding);
  try
    if Trim(ReadPdfSearchText(Input, 1024)) <> ParamStr(1) then Halt(1);
    if ReadPdfSearchText(Input, 3) <> '' then Halt(2);
  finally Input.Free;end;
end.
""")
    subprocess.run([os.environ.get('FPC', 'fpc'), '-B', '-Fu' + str(root / 'src'),
                    '-FU' + str(work), '-FE' + str(work), str(source)], check=True)
    first, second = work / 'first', work / 'second'
    first.mkdir()
    second.mkdir()
    (first / 'pdftotext').write_text('not executable')

    def extractor(name, script):
        path = second / name
        path.write_text('#!/bin/sh\n' + script)
        path.chmod(0o700)

    extractor('mutool', """[ "$#" = 6 ] && [ "$1 $2 $3 $4" = 'draw -q -F txt' ] && [ "$6" = 1-200 ] || exit 1
IFS= read -r line < "$5" || exit 2
[ "$line" = '%PDF-1.4' ] || exit 3
printf 'fallback\n'
""")
    env = dict(os.environ, PATH=os.pathsep.join(map(str, (first, second))))
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', """[ "$1" = -q ] || exit 1
printf 'preferred\n'
""")
    subprocess.run([work / 'probe', 'preferred'], env=env, check=True)
    invalid_pdf = work / 'not-a-pdf.pdf'
    invalid_pdf.write_bytes(b'This file is not a PDF.')
    subprocess.run([work / 'probe', '', invalid_pdf], env=env, check=True)
    oversized_pdf = work / 'oversized.pdf'
    with oversized_pdf.open('wb') as pdf:
        pdf.write(sample_pdf())
        pdf.truncate(64 * 1024 * 1024 + 1)
    subprocess.run([work / 'probe', '', oversized_pdf], env=env, check=True)
    extractor('pdftotext', "printf 'partial text\n'\nexit 1\n")
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', "printf '%01025d' 0\n")
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', "printf 'partial text\n'\nexec /bin/sleep 30\n")
    with tempfile.TemporaryDirectory(prefix='pdf-timeout-', dir=work) as scratch:
        subprocess.run([work / 'probe', 'fallback'], env=dict(env, TMPDIR=scratch), check=True, timeout=25)
        assert not list(Path(scratch).iterdir())
    extractor('mutool', "printf 'partial text\n'\nexec /bin/sleep 30\n")
    with tempfile.TemporaryDirectory(prefix='pdf-all-timeout-', dir=work) as scratch:
        subprocess.run([work / 'probe', ''], env=dict(env, TMPDIR=scratch), check=True, timeout=15)
        assert not list(Path(scratch).iterdir())
    extractor('mutool', "printf 'fallback\n'")
    extractor('pdftotext', "printf ' \t\n\f'\n")
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', r"printf '\302\240\343\200\200\n'")
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    for invalid in (r'abc\000def', r'abc\377def'):
        extractor('pdftotext', "printf '" + invalid + "'\n")
        subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', 'exit 0\n')
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    (second / 'pdftotext').unlink()
    (second / 'mutool').unlink()
    subprocess.run([work / 'probe', ''], env=env, check=True)
    if sys.platform == 'darwin':
        pdf = work / 'text.pdf'
        pdf.write_bytes(sample_pdf())
        subprocess.run([work / 'probe', 'PDF indexed quartz', pdf], env=env, check=True)
        prefixed = work / 'prefixed.pdf'
        prefixed.write_bytes(sample_pdf(preamble=b' ' * 128 + b'\n'))
        subprocess.run([work / 'probe', 'PDF indexed quartz', prefixed], env=env, check=True)
        for name in ('pdftotext', 'mutool'):
            extractor(name, "printf ' \t\n\f'\n")
        subprocess.run([work / 'probe', 'PDF indexed quartz', pdf], env=env, check=True)
        for name in ('pdftotext', 'mutool'):
            extractor(name, "printf 'partial text\n'\nexec /bin/sleep 30\n")
        subprocess.run([work / 'probe', 'PDF indexed quartz', pdf], env=env, check=True, timeout=25)
        for name in ('pdftotext', 'mutool'):
            (second / name).unlink()
        expected = b'PDF indexed quartz'
        for limit, output in [(len(expected), expected), (len(expected) - 1, b'')]:
            result = subprocess.run([work / 'probe', '--extract-pdfkit', pdf, str(limit)],
                                    env=env, check=True, stdout=subprocess.PIPE)
            assert result.stdout == output, result.stdout
        pdf.write_bytes(sample_pdf(rb'Caf\351', rb'\240\240', b'', rb'R\351sum\351', win_ansi=True))
        expected = 'Café\nRésumé'.encode()
        for limit, output in [(len(expected), expected), (len(expected) - 1, b'')]:
            result = subprocess.run([work / 'probe', '--extract-pdfkit', pdf, str(limit)],
                                    env=env, check=True, stdout=subprocess.PIPE)
            assert result.stdout == output, result.stdout
        pages = [b'Page %03d' % number for number in range(1, 202)]
        pdf.write_bytes(sample_pdf(*pages))
        expected = b'\n'.join(pages[:200])
        for limit, output in [(len(expected), expected), (len(expected) - 1, b'')]:
            result = subprocess.run([work / 'probe', '--extract-pdfkit', pdf, str(limit)],
                                    env=env, check=True, stdout=subprocess.PIPE)
            assert result.stdout == output, result.stdout
        print('PASS: PDFKit preserves page order and stops at 200 pages')
        print('PASS: PDFKit extracts text without command-line tools and honors the exact byte limit')
    extractor('mutool', "printf 'fallback\n'")
    decoy = work / 'pdftotext'
    decoy.write_text("#!/bin/sh\nprintf 'wrong extractor\n'\n")
    decoy.chmod(0o700)
    subprocess.run([work / 'probe', 'fallback'], cwd=work,
                   env=dict(env, PATH=os.pathsep + env['PATH']), check=True)
    subprocess.run([work / 'probe', 'fallback'], cwd=work,
                   env=dict(env, PATH='.' + os.pathsep + env['PATH']), check=True)
    print('PASS: Unix PDF extractor selection, output limit and failure handling')
