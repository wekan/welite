const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(process.argv[3] || path.join(__dirname, '../../../..'));
const wekan = require('node:module').createRequire(path.join(root, 'package.json'));
const { TRIGGER_PALETTE, ACTION_PALETTE, RULE_FIELDS } = wekan('./models/lib/rulesWorkflowPalette');
const { exportPreferences } = wekan('./models/lib/exportPreferences');
const { maxTimezoneLength } = wekan('./models/lib/core/validation.json');
const { ruleActionIds, MAX_EXTRA_RULE_PARTS } = wekan('./models/lib/ruleParts');
const { NOTIFICATION_ACTIVITY_GROUPS, notificationGroupOf } = wekan('./models/lib/notificationActivityGroups');
const rules = [{}, { actionId: 7 }, { actionId: 'a', extraActionIds: 'b' },
  { actionId: 'a', extraActionIds: ['a', '', 'A', 'b', null, 3, 'b'] },
  { extraActionIds: ['c', 'd', 'c'] }];
const activities = Object.values(NOTIFICATION_ACTIVITY_GROUPS).flat().concat(['', 'unknown', 'ADDLABEL']);
const cases = activities.map((activityType, i) => ({ activityType, ...rules[i % rules.length] }));
const base = cases.length;
for (const tz of [undefined, null, 2, 'Europe/Helsinki', 'a'.repeat(maxTimezoneLength),
  'a'.repeat(maxTimezoneLength + 1), '🟢'.repeat(Math.floor(maxTimezoneLength / 2)),
  '🟢'.repeat(Math.floor(maxTimezoneLength / 2) + 1)]) {
  for (const profile of [{}, { language: 'fi', dateFormat: 'MM-DD-YYYY' }]) {
    for (const query of [{ tz }, { lang: 'sv', tz, dateFormat: 'DD-MM-YYYY' }, { tz, dateFormat: 'unknown' }])
      cases.push({ query, profile });
  }
}
for (const parts of [null, {}, 'invalid', [], Array(MAX_EXTRA_RULE_PARTS).fill('a'),
  Array(MAX_EXTRA_RULE_PARTS + 1).fill('b')]) cases.push({ parts });
const result = spawnSync(process.argv[2], [], { encoding: 'utf8',
  input: cases.map(item => JSON.stringify(item)).join('\n') + '\n' });
if (result.error) throw result.error;
assert.equal(result.status, 0, result.stderr);
const [catalog, ...actual] = result.stdout.trim().split('\n').map(line => JSON.parse(line));
assert.deepEqual(catalog.fields, Object.fromEntries(Object.entries(RULE_FIELDS).map(([k, v]) => [k, v.labelKey])));
assert.deepEqual(catalog.triggers, TRIGGER_PALETTE);
assert.deepEqual(catalog.actions, ACTION_PALETTE);
assert.deepEqual(actual, cases.map(row => {
  const expected = { ids: ruleActionIds(row), group: notificationGroupOf(row.activityType) || '' };
  if (row.query) expected.preferences = exportPreferences(row, { profile: row.profile });
  if ('parts' in row) expected.valid = Array.isArray(row.parts) && row.parts.length <= MAX_EXTRA_RULE_PARTS;
  return expected;
}));
console.log('Workflow palettes, field labels and ' + base + ' activity and rule cases, ' +
  (cases.length - base) + ' preference and limit cases agree');
