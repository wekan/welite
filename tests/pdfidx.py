"""Check Unix PDF extractor selection and the output limit."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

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
    extractor('pdftotext', "printf 'partial text\n'\nexit 1\n")
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    extractor('pdftotext', 'exit 0\n')
    subprocess.run([work / 'probe', 'fallback'], env=env, check=True)
    (second / 'pdftotext').unlink()
    (second / 'mutool').unlink()
    subprocess.run([work / 'probe', ''], env=env, check=True)
    if sys.platform == 'darwin':
        def sample_pdf():
            text = b'BT /F1 14 Tf 50 100 Td (PDF indexed quartz) Tj ET'
            objects = [
                b'<< /Type /Catalog /Pages 2 0 R >>',
                b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
                b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] '
                b'/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
                b'<< /Length %d >>\nstream\n' % len(text) + text + b'\nendstream',
                b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
            ]
            pdf = bytearray(b'%PDF-1.4\n')
            offsets = []
            for number, body in enumerate(objects, 1):
                offsets.append(len(pdf))
                pdf.extend(b'%d 0 obj\n' % number + body + b'\nendobj\n')
            xref = len(pdf)
            pdf.extend(b'xref\n0 6\n0000000000 65535 f \n')
            for offset in offsets:
                pdf.extend(b'%010d 00000 n \n' % offset)
            pdf.extend(b'trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' % xref)
            return bytes(pdf)
        pdf = work / 'text.pdf'
        pdf.write_bytes(sample_pdf())
        subprocess.run([work / 'probe', 'PDF indexed quartz', pdf], env=env, check=True)
    extractor('mutool', "printf 'fallback\n'")
    decoy = work / 'pdftotext'
    decoy.write_text("#!/bin/sh\nprintf 'wrong extractor\n'\n")
    decoy.chmod(0o700)
    subprocess.run([work / 'probe', 'fallback'], cwd=work,
                   env=dict(env, PATH=os.pathsep + env['PATH']), check=True)
    print('PASS: Unix PDF extractor selection, output limit and failure handling')
