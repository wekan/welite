const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { spawnSync } = require('node:child_process');

async function compare() {
  const { SHORTCODES, reactionCodepoint, importedReactions } = await import(
    pathToFileURL(path.resolve(process.argv[3], 'models/lib/importedReactions.js')));
  const cases = Object.keys(SHORTCODES).map(key => ({ name: ' :' + key.toUpperCase() + ': ' }));
  for (const emoji of ['👍', '❤️', '❤︎', '👍🏾', '🇫🇮', '⭐', '️', 'a', 'ab', null, 2,
    ...[999, 1000, 999999, 1000000].map(n => String.fromCodePoint(n))]) cases.push({ emoji });
  for (const stored of ['&#123;', '&#0001;', '&#55296;', '&#1114111;', '&#x2705;', '<b>', '&#10084;!'])
    cases.push({ stored });
  cases.push({ members: { a: 'u1', b: 'u2', A: 'u3', 7: 'u1' }, reactions: [
    { name: 'thumbsup', authors: ['a', 'b', 'missing', 7, '', null] },
    { emoji: '👍', authors: ['A', 'a'] }, { emoji: '❤️', authors: ['b'], count: 4 },
    { name: 'invalid', count: 5 }, { emoji: '🇫🇮', authors: ['a'] }, { emoji: '✅', authors: [] }, null,
  ] });
  const result = spawnSync(process.argv[2], [], { encoding: 'utf8',
    input: cases.map(row => JSON.stringify(row)).join('\n') + '\n' });
  assert.equal(result.status, 0, result.stderr);
  const output = result.stdout.trim().split('\n').map(line => JSON.parse(line));
  assert.equal(output.length, cases.length);
  cases.forEach((row, i) => {
    const code = reactionCodepoint(row) || '';
    const emoji = code ? String.fromCodePoint(Number(code.slice(2, -1))) : '';
    assert.deepEqual(output[i], { code, emoji, result: importedReactions(row.reactions, row.members) });
  });
  console.log(cases.length + ' matching reaction conversions, author mappings and validation cases');
}
compare().catch(error => { console.error(error); process.exitCode = 1; });
