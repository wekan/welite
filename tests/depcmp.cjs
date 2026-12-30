const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { spawnSync } = require('node:child_process');

async function compare() {
  const model = await import(pathToFileURL(path.resolve(process.argv[3], 'models/metadata/dependencies.js')));
  const colors = ['#abcdef', '#ABCdef', '#000000', '#ffffff', '#abc', '123456', '#12345Z',
    '#123456;', '#123456\n', ' #123456', 'red', 'invalid', '', '#123456\x00tail'];
  const icons = [...model.DEPENDENCY_ICON_CHOICES, 'custom', 'LINK', ' link', 'link ', 'fa-link',
    'link extra', 'link"', 'link\x00tail', ''];
  const cases = colors.flatMap(color => icons.map(icon => ({ color, icon })));
  const result = spawnSync(process.argv[2], [], { encoding: 'utf8',
    input: cases.map(row => JSON.stringify(row)).join('\n') + '\n' });
  assert.equal(result.status, 0, result.stderr);
  const output = result.stdout.trim().split('\n').map(line => JSON.parse(line));
  assert.equal(output.length, cases.length);
  cases.forEach((row, i) => {
    const { color, icon } = model.normalizeDependency({ cardId: 'target', ...row });
    const native = output[i];
    assert.equal(native.color, color);
    assert.equal(native.icon, icon);
    assert.ok(native.svg.includes('stroke:' + color + ';stroke-width:2'));
    assert.ok(native.vml.includes('strokecolor="' + color + '"'));
  });
  console.log(cases.length + ' matching dependency colors, icons, SVG and VML connectors');
}

compare().catch(error => { console.error(error); process.exitCode = 1; });
