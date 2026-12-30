'use strict';

// WeLite comparison model. Only trusted, normalized server facts belong here.
function decideBoard(operation, facts) {
  if (!facts || typeof facts !== 'object' || Array.isArray(facts)) return 0;
  const yes = key => Object.hasOwn(facts, key) && facts[key] === true;
  if (!yes('enabled')) return 0;
  const manages = yes('liveBoard') && (yes('siteAdmin') || yes('boardAdmin'));
  switch (operation) {
    case 'createBoard':
    case 'cloneBoard':
      if (operation === 'cloneBoard' && !manages) return 0;
      if (!yes('siteAdmin') && !yes('creationOpen')) return 0;
      return yes('privateRequest') || yes('visibilityOpen') ? 1 : 2;
    case 'changeVisibility':
      return Number(manages && (yes('privateRequest') ||
        (yes('visibilityOpen') && yes('ordersClear'))));
    case 'saveTemplate':
      return Number(yes('liveBoard') && yes('boardAdmin') && yes('templateContainer') &&
        yes('profileMatches') && yes('laneBelongs') && yes('liveTemplateLane'));
    default: return 0;
  }
}

module.exports = { decideBoard };
