const crypto = require('crypto');

const signedMediumIntMax = 8_388_607;

function generateAccountCode() {
  return crypto.randomInt(1, signedMediumIntMax + 1);
}

module.exports = { generateAccountCode };
