'use strict';

const assert = require('node:assert/strict');
const path = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');
const db = require(path.join(process.env.WEDDY_WEKAN_TESTS, 'tests/playwright/helpers/db'));

const sprintId = 'restart-rollover';
const batchId = 'scrum-close-' + sprintId + '-2';

async function main() {
  if (process.argv[2] === 'seed') {
    const owner = db.seedUser();
    const { boardId } = db.seedBoard({ ownerId: owner.id, cardTitlesPerList: [['Pending card']] });
    const [card] = db.find('cards', { boardId });
    const before = { sprintId };
    const after = { sprintId: null, pastSprintIds: [sprintId] };
    db.updateOne('cards', { _id: card._id }, { $set: { scrum: before, scrumRevision: 1 } });
    db.insertOne('scrumSprints', {
      _id: sprintId, boardId, state: 'closed', revision: 3, closedFromRevision: 2,
      rolloverPending: true, rolloverTotal: 2001, rolloverDone: 2000, updatedBy: owner.id,
      rolloverLease: { owner: 'previous-server', until: new Date(0) },
    });
    db.insertOne('scrumRolloverRows', {
      _id: sprintId + ':rollover:1', boardId, sprintId, chunk: 1,
      rows: [{ cardId: card._id, revision: 1, before, after }],
    });
    return;
  }
  assert.equal(process.argv[2], 'verify');
  const deadline = Date.now() + 20000;
  let sprint;
  do {
    sprint = db.findOne('scrumSprints', { _id: sprintId });
    if (!sprint.rolloverPending) break;
    assert.equal(sprint.rolloverError, undefined);
    await delay(250);
  } while (Date.now() < deadline);

  assert.equal(sprint.rolloverPending, undefined);
  assert.equal(sprint.rolloverLease, undefined);
  assert.equal(db.countDocuments('scrumRolloverRows', { sprintId }), 0);
  const card = db.findOne('cards', { boardId: sprint.boardId });
  assert.equal(card.scrumRevision, 2);
  assert.deepEqual(card.scrum, { sprintId: null, pastSprintIds: [sprintId] });
  const rows = db.find('changeHistory', { boardId: sprint.boardId, batchId });
  assert.equal(rows.length, 1);
  assert.equal(rows[0].newContent.records[0].id, card._id);
  process.stdout.write('WeLite startup resumed the pending rollover and recorded its card move.\n');
}

main().catch(error => {
  process.stderr.write(error.stack + '\n');
  process.exitCode = 1;
});
