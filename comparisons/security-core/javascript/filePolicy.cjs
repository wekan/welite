'use strict';

function canReadAvatar(op, facts) {
  if (!facts || typeof facts !== 'object' || Array.isArray(facts)) return false;
  const yes = key => Object.hasOwn(facts, key) && facts[key] === true;
  if (op === 'readLegacyAvatar') return yes('signedIn');
  return op === 'readAvatar' && (yes('signedIn') ||
    (yes('knownOwner') && yes('namedPublicBoard') && yes('activeMember')));
}

function inlineRaster(mime) {
  return ['image/png', 'image/jpeg', 'image/pjpeg', 'image/gif',
    'image/webp', 'image/bmp'].includes(mime);
}

module.exports = { canReadAvatar, inlineRaster };
