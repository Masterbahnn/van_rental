const assert = require('node:assert/strict');
const test = require('node:test');

const { generateAccountCode } = require('./account-code');

test('generated account codes fit a signed MEDIUMINT column', () => {
  for (let index = 0; index < 1000; index++) {
    const accountCode = generateAccountCode();
    assert.ok(Number.isInteger(accountCode));
    assert.ok(accountCode >= 1);
    assert.ok(accountCode <= 8_388_607);
  }
});
