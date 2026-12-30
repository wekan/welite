'use strict';

const { allows } = require('./securityCore');
const actions = ['unknown', 'readBoard', 'writeBoard', 'readCard', 'editCard',
  'moveCard', 'deleteCard', 'deleteList', 'exportBoard', 'manageMembers', 'grantDomain'];
const roles = ['none', 'reader', 'assignedReader', 'assignedEditor', 'editor', 'manager'];
const flags = ['liveBoard', 'activeGrant', 'visibleBoard', 'assigned',
  'cardPermission', 'sourceListPermission', 'destinationListPermission',
  'allCardsAllowed', 'verifiedEmail', 'domainMatches'];
const results = [];
for (const action of actions) {
  for (const role of roles) {
    for (let mask = 0; mask < 1 << flags.length; ++mask) {
      const facts = { role };
      flags.forEach((key, index) => { facts[key] = Boolean(mask & (1 << index)); });
      results.push(allows(action, facts) ? '1' : '0');
    }
  }
}
const { decideBoard } = require('./boardPolicy.cjs');
const boardFlags = ['enabled', 'siteAdmin', 'creationOpen', 'visibilityOpen', 'privateRequest',
  'liveBoard', 'boardAdmin', 'ordersClear', 'templateContainer', 'profileMatches',
  'laneBelongs', 'liveTemplateLane'];
for (const operation of ['unknown', 'createBoard', 'cloneBoard', 'changeVisibility', 'saveTemplate']) {
  for (let mask = 0; mask < 1 << boardFlags.length; ++mask) {
    const facts = {};
    boardFlags.forEach((key, index) => { facts[key] = Boolean(mask & (1 << index)); });
    results.push(String(decideBoard(operation, facts)));
  }
}
const { canReadAvatar, inlineRaster } = require('./filePolicy.cjs');
const avatarFlags = ['signedIn', 'knownOwner', 'namedPublicBoard', 'activeMember'];
for (const op of ['unknown', 'readAvatar', 'readLegacyAvatar']) {
  for (let mask = 0; mask < 16; ++mask) {
    const facts = {};
    avatarFlags.forEach((key, index) => { facts[key] = Boolean(mask & (1 << index)); });
    results.push(canReadAvatar(op, facts) ? '1' : '0');
  }
}
for (const mime of process.argv.slice(2)) results.push(inlineRaster(mime) ? '1' : '0');
process.stdout.write(results.join(''));
