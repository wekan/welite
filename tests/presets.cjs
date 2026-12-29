const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(process.argv[3] || path.join(__dirname, '../../../..'));
const wekan = require('node:module').createRequire(path.join(root, 'package.json'));
const { TRIGGER_PALETTE, ACTION_PALETTE, RULE_FIELDS } = wekan('./models/lib/rulesWorkflowPalette');
const { ruleActionIds } = wekan('./models/lib/ruleParts');
const { NOTIFICATION_ACTIVITY_GROUPS, notificationGroupOf } = wekan('./models/lib/notificationActivityGroups');
const rules = [{}, { actionId: 7 }, { actionId: 'a', extraActionIds: 'b' },
  { actionId: 'a', extraActionIds: ['a', '', 'A', 'b', null, 3, 'b'] },
  { extraActionIds: ['c', 'd', 'c'] }];
const activities = Object.values(NOTIFICATION_ACTIVITY_GROUPS).flat().concat(['', 'unknown', 'ADDLABEL']);
const cases = activities.map((activityType, i) => ({ activityType, ...rules[i % rules.length] }));
const result = spawnSync(process.argv[2], [], { encoding: 'utf8',
  input: cases.map(item => JSON.stringify(item)).join('\n') + '\n' });
if (result.error) throw result.error;
assert.equal(result.status, 0, result.stderr);
const [catalog, ...actual] = result.stdout.trim().split('\n').map(line => JSON.parse(line));
assert.deepEqual(catalog.fields, Object.fromEntries(Object.entries(RULE_FIELDS).map(([k, v]) => [k, v.labelKey])));
assert.deepEqual(catalog.triggers, TRIGGER_PALETTE);
assert.deepEqual(catalog.actions, ACTION_PALETTE);
assert.deepEqual(actual, cases.map(row => ({ ids: ruleActionIds(row), group: notificationGroupOf(row.activityType) || '' })));
console.log('Workflow palettes, field labels and ' + cases.length + ' activity and rule cases agree');
