"""PDFs with searchable text for attachment tests."""


def sample_pdf(*pages, win_ansi=False, preamble=b''):
    pages = pages or (b'PDF indexed quartz',)
    kids = b' '.join(b'%d 0 R' % (4 + 2 * index) for index in range(len(pages)))
    encoding = b' /Encoding /WinAnsiEncoding' if win_ansi else b''
    objects = [
        b'<< /Type /Catalog /Pages 2 0 R >>',
        b'<< /Type /Pages /Kids [%s] /Count %d >>' % (kids, len(pages)),
        b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica' + encoding + b' >>',
    ]
    for page in pages:
        content = len(objects) + 2
        text = b'BT /F1 14 Tf 50 100 Td (%s) Tj ET' % page
        objects.extend([
            b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] '
            b'/Resources << /Font << /F1 3 0 R >> >> /Contents %d 0 R >>' % content,
            b'<< /Length %d >>\nstream\n' % len(text) + text + b'\nendstream',
        ])
    return encode_pdf(objects, preamble)


def image_only_pdf():
    image = b'q 40 0 0 40 50 100 cm BI /W 1 /H 1 /CS /RGB /BPC 8 ID \xff\x00\x00 EI Q'
    return encode_pdf([
        b'<< /Type /Catalog /Pages 2 0 R >>',
        b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Contents 4 0 R >>',
        b'<< /Length %d >>\nstream\n' % len(image) + image + b'\nendstream',
    ])


def encode_pdf(objects, preamble=b''):
    pdf = bytearray(preamble + b'%PDF-1.4\n')
    offsets = []
    for number, body in enumerate(objects, 1):
        offsets.append(len(pdf))
        pdf.extend(b'%d 0 obj\n' % number + body + b'\nendobj\n')
    xref = len(pdf)
    pdf.extend(b'xref\n0 %d\n0000000000 65535 f \n' % (len(objects) + 1))
    for offset in offsets:
        pdf.extend(b'%010d 00000 n \n' % offset)
    pdf.extend(b'trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' % (len(objects) + 1, xref))
    return bytes(pdf)
