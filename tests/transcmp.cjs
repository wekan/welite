// The transfer and validation examples from tests/sharedCore.test.cjs plus boundary cases.
const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { spawnSync } = require('node:child_process');
const root = path.resolve(process.argv[3] || path.join(__dirname, '../../../..'));
const { requiredText, optionalText, plainObject } = require(path.join(root, 'models/lib/inputValidation'));

async function compare() {
  const { isoDate, csvDay } = await import(pathToFileURL(path.join(root, 'models/lib/transferDates.js')));
  const { decodeXml, decodeHtml } = await import(pathToFileURL(path.join(root, 'models/lib/importEntities.js')));
  const entities = ['', 'ä日本🟢', '&amp;&lt;&gt;&quot;&apos;&nbsp;', '&AMP;&lT;&Gt;&QuOt;&APOS;&NBSP;',
    '&#39;&#10;&#xD;&#X1f7e2;', '&amp;lt; &#38;#39; &amp;amp;', '&&#65;&unknown;&constructor;',
    '&#0;&#x0;&#1114112;&#x110000;', '&#xD7FF;&#xE000;&#x10ffff;', '&#; &#x; &#12A; &#-1; &amp',
    '&#' + '9'.repeat(1000) + ';', '&#x' + '0'.repeat(1000) + '41;', '&lt;script&gt;ä&#xE4;&'];
  const dates = [undefined, null, '', 'invalid', 0, -1, 1, 1700000000000, 8640000000000001,
    '2026-03-01T01:00:00+02:00', '2026-12-31T23:59:59.999-02:00', '2024-02-29',
    '2026-01-02T03:04:05.001Z', '2026-01-01T00:00:00Z'];
  const values = [undefined, null, '', '  ok ', 'abc\0', 'abcdef', 'abcde', '  abc ', 'äöå', '🟢abc',
    '🟢abcd', '\uFEFFok\u00A0', '\u0001', 42, true, [], {}, { title: 'a' }, { extra: 1 }, { Title: 'a' }];
  const cases = dates.map(value => ({ date: true, value })).concat(values.map(value => ({ value })),
    entities.map(value => ({ entity: true, value })));
  const result = spawnSync(process.argv[2], [], { encoding: 'utf8',
    input: cases.map(entry => JSON.stringify(entry)).join('\n') + '\n' });
  if (result.error) throw result.error;
  assert.equal(result.status, 0, result.stderr);
  const output = result.stdout.trim().split('\n').map(line => JSON.parse(line));
  assert.equal(output.length, cases.length);
  for (const [i, { entity, date, value }] of cases.entries()) {
    const expected = {};
    if (entity) {
      expected.xml = decodeXml(value);
      expected.html = decodeHtml(value);
    } else if (date) {
      const iso = isoDate(value);
      if (iso !== undefined) expected.iso = iso;
      expected.day = csvDay(value);
    } else {
      for (const [key, fn] of [['required', requiredText], ['optional', optionalText]]) {
        try { expected[key] = fn(value, 5); } catch { /* Invalid input omits the result. */ }
      }
      try { plainObject(value, ['title']); expected.plain = true; } catch { expected.plain = false; }
    }
    assert.deepEqual(output[i], expected, JSON.stringify({ value, actual: output[i], expected }));
  }
  console.log(dates.length + ' matching transfer dates and ' + values.length + ' validation cases, ' + entities.length + ' XML/HTML cases');
}
compare().catch(error => { console.error(error); process.exitCode = 1; });
