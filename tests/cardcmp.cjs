// Pass identical board settings to Meteor's pure helpers and the Pascal server unit.
const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(process.argv[3] || path.join(__dirname, '../../../..'));
const wekan = require('node:module').createRequire(path.join(root, 'package.json'));
const fields = wekan('./models/lib/cardFieldOrder');
const { rowsForSide } = wekan('./models/lib/cardSettingsRows');
const { SECTION_IDS, sectionOrder, normaliseHiddenSections } = wekan('./models/lib/cardSettingsSections');
const { rows } = wekan('./releases/core/card-settings.cjs').cardSettings();
const inputs = [], expected = [];
for (const side of ['card', 'minicard']) {
  const card = side === 'card';
  const layout = card ? fields.CARD_LAYOUT : fields.MINICARD_LAYOUT;
  const apply = card ? fields.applyCardOrder : fields.applyMinicardOrder;
  const native = card ? ['atRisk', 'forecast']
    : ['atRisk', 'forecast', 'blocked', 'classOfService', 'moscow', 'wsjf', 'cardButtons'];
  const order = side + 'FieldOrder';
  const sections = side + 'SettingsSectionOrder';
  const hidden = 'cardSettingsHiddenOn' + (card ? 'Card' : 'Minicard');
  const keys = apply([]);
  const groups = layout.sections.map(s => s.key);
  const variants = [[], keys, [...keys].reverse(), Object.keys(layout.legacy), Object.keys(layout.aliases),
    groups.reverse(), [...native, ...keys], ['endDate', 'dependencies', 'dueDate', 'dependencies', 'unknown'],
    ...keys.map(k => [k]), ...Object.keys(layout.aliases).map(k => [k])];
  for (const [i, values] of variants.entries()) {
    const enabled = i % 2 === 0;
    const board = {}, scrum = {};
    for (const row of rows) {
      const spec = row[side];
      if (!spec || spec.needsCard) continue;
      if (spec.kind === 'board') board[spec.field] = enabled;
      if (spec.kind === 'scrum') scrum[spec.scrum] = enabled;
    }
    const ids = SECTION_IDS.filter((_, n) => (n + i) % 3).reverse();
    const settings = { ...board, [order]: values, [sections]: [...ids, 'unknown', ...ids], [hidden]: [...ids, ...ids] };
    inputs.push({ side, settings, enabled });
    const stored = apply(values);
    const display = rowsForSide(side, stored).map(r => r.key).filter(k => stored.includes(k) || native.includes(k));
    expected.push({ ...board, [order]: stored, [sections]: sectionOrder(settings[sections], side),
      [hidden]: normaliseHiddenSections(settings[hidden]), display, board, scrum });
  }
}
const result = spawnSync(process.argv[2], ['--compare'], {
  input: inputs.map(v => JSON.stringify(v)).join('\n') + '\n', encoding: 'utf8', maxBuffer: 8 * 1024 * 1024,
});
if (result.error) throw result.error;
assert.equal(result.status, 0, result.stderr);
const actual = result.stdout.trim().split('\n').map(line => JSON.parse(line));
assert.equal(actual.length, expected.length);
for (const [i, value] of actual.entries()) {
  try { assert.deepEqual(value, expected[i]); }
  catch (error) { console.error(inputs[i].side, i); throw error; }
}
console.log(inputs.length + ' matching board writes, visibility columns and field layouts');
