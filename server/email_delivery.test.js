const assert = require('node:assert/strict');
const { test } = require('node:test');

const { sendEmail, sendEmailInBackground } = require('./email_delivery');

test('email delivery resolves only after the provider confirms delivery', async () => {
  let finishDelivery;
  const sentLogs = [];
  const transporter = {
    sendMail: () =>
      new Promise((resolve) => {
        finishDelivery = resolve;
      }),
  };
  const logger = {
    info: (...args) => sentLogs.push(args),
    error: () => assert.fail('successful delivery should not log an error'),
  };

  const delivery = sendEmail(transporter, {}, 'Test', logger);
  await new Promise((resolve) => setImmediate(resolve));
  assert.deepEqual(sentLogs, []);

  finishDelivery({ messageId: 'message-id' });
  assert.deepEqual(await delivery, { messageId: 'message-id' });
  assert.deepEqual(sentLogs, [['Test email sent.']]);
});

test('email delivery rejects after logging provider failures', async () => {
  const errorLogs = [];
  const failure = Object.assign(new Error('SMTP unavailable'), {
    code: 'ETIMEDOUT',
  });
  const transporter = {
    sendMail: async () => {
      throw failure;
    },
  };
  const logger = {
    info: () => assert.fail('failed delivery should not log success'),
    error: (...args) => errorLogs.push(args),
  };

  await assert.rejects(sendEmail(transporter, {}, 'Test', logger), failure);
  assert.deepEqual(errorLogs, [
    ['Test email failed:', 'ETIMEDOUT', 'SMTP unavailable'],
  ]);
});

test('email dispatch returns before delivery finishes', async () => {
  let finishDelivery;
  let deliveryStarted = false;
  const sentLogs = [];
  const transporter = {
    sendMail: () => {
      deliveryStarted = true;
      return new Promise((resolve) => {
        finishDelivery = resolve;
      });
    },
  };
  const logger = {
    info: (...args) => sentLogs.push(args),
    error: () => assert.fail('successful delivery should not log an error'),
  };

  const result = sendEmailInBackground(transporter, {}, 'Test', logger);

  assert.equal(result, undefined);
  await new Promise((resolve) => setImmediate(resolve));
  assert.equal(deliveryStarted, true);

  finishDelivery();
  await new Promise((resolve) => setImmediate(resolve));

  assert.deepEqual(sentLogs, [['Test email sent.']]);
});

test('email dispatch logs delivery failures', async () => {
  let failDelivery;
  const errorLogs = [];
  const transporter = {
    sendMail: () =>
      new Promise((_resolve, reject) => {
        failDelivery = reject;
      }),
  };
  const logger = {
    info: () => assert.fail('failed delivery should not log success'),
    error: (...args) => errorLogs.push(args),
  };

  sendEmailInBackground(transporter, {}, 'Test', logger);
  await new Promise((resolve) => setImmediate(resolve));

  const failure = Object.assign(new Error('SMTP unavailable'), {
    code: 'ETIMEDOUT',
  });
  failDelivery(failure);
  await new Promise((resolve) => setImmediate(resolve));

  assert.deepEqual(errorLogs, [
    ['Test email failed:', 'ETIMEDOUT', 'SMTP unavailable'],
  ]);
});
