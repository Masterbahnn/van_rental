const assert = require('node:assert/strict');
const { test } = require('node:test');

const {
  createGmailApiTransporter,
  createResendTransporter,
  sendEmail,
  sendEmailInBackground,
} = require('./email_delivery');

test('Gmail API transporter refreshes OAuth and sends a base64url message', async () => {
  const requests = [];
  const transporter = createGmailApiTransporter({
    clientId: 'oauth-client-id',
    clientSecret: 'oauth-client-secret',
    refreshToken: 'oauth-refresh-token',
    fetchFn: async (url, options) => {
      requests.push({ url, options });
      if (url === 'https://oauth2.googleapis.com/token') {
        return {
          ok: true,
          status: 200,
          json: async () => ({ access_token: 'oauth-access-token', expires_in: 3600 }),
        };
      }
      return {
        ok: true,
        status: 200,
        json: async () => ({ id: 'gmail-message-id' }),
      };
    },
  });

  const result = await transporter.sendMail({
    from: 'Van Rental <ibitsweb@gmail.com>',
    to: 'customer@example.com',
    replyTo: 'support@example.com',
    subject: 'Reset your password',
    text: 'Your code is 123456.',
  });

  assert.equal(requests.length, 2);
  assert.equal(requests[0].url, 'https://oauth2.googleapis.com/token');
  assert.equal(
    requests[0].options.headers['Content-Type'],
    'application/x-www-form-urlencoded',
  );
  assert.equal(
    requests[1].url,
    'https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
  );
  assert.equal(
    requests[1].options.headers.Authorization,
    'Bearer oauth-access-token',
  );

  const raw = Buffer.from(
    JSON.parse(requests[1].options.body).raw,
    'base64url',
  ).toString('utf8');
  assert.match(raw, /From: Van Rental <ibitsweb@gmail\.com>/);
  assert.match(raw, /To: customer@example\.com/);
  assert.match(raw, /Reply-To: support@example\.com/);
  assert.match(raw, /Subject: =\?UTF-8\?B\?/);
  const encodedBody = raw.split('\r\n\r\n')[1].trim();
  assert.equal(
    Buffer.from(encodedBody, 'base64').toString('utf8'),
    'Your code is 123456.',
  );
  assert.deepEqual(result, { id: 'gmail-message-id' });
});

test('Gmail API transporter rejects invalid headers before making requests', async () => {
  let requestCount = 0;
  const transporter = createGmailApiTransporter({
    clientId: 'oauth-client-id',
    clientSecret: 'oauth-client-secret',
    refreshToken: 'oauth-refresh-token',
    fetchFn: async () => {
      requestCount++;
      throw new Error('fetch should not be called');
    },
  });

  await assert.rejects(
    transporter.sendMail({
      from: 'sender@example.com',
      to: 'customer@example.com',
      subject: 'Subject',
      text: 'Body',
      replyTo: 'support@example.com\r\nBcc: other@example.com',
    }),
    { code: 'INVALID_EMAIL_HEADER' },
  );
  assert.equal(requestCount, 0);
});

test('Gmail API transporter reports OAuth refresh failures safely', async () => {
  const transporter = createGmailApiTransporter({
    clientId: 'oauth-client-id',
    clientSecret: 'oauth-client-secret',
    refreshToken: 'revoked-refresh-token',
    fetchFn: async () => ({
      ok: false,
      status: 400,
      json: async () => ({
        error: 'invalid_grant',
        error_description: 'The refresh token is invalid.',
      }),
    }),
  });

  await assert.rejects(
    transporter.sendMail({
      from: 'sender@example.com',
      to: 'customer@example.com',
      subject: 'Reset your password',
      text: 'Your code is 123456.',
    }),
    {
      code: 'GOOGLE_OAUTH_HTTP_400',
      message: 'The refresh token is invalid.',
    },
  );
});

test('Resend transporter sends supported email fields through HTTPS', async () => {
  let requestUrl;
  let requestOptions;
  const transporter = createResendTransporter(
    'test-api-key',
    async (url, options) => {
      requestUrl = url;
      requestOptions = options;
      return {
        ok: true,
        status: 200,
        json: async () => ({ id: 'email-id' }),
      };
    },
  );

  const result = await transporter.sendMail({
    from: 'Van Rental <mail@example.com>',
    to: 'one@example.com,two@example.com',
    replyTo: 'reply@example.com',
    subject: 'Reset your password',
    text: 'Your code is 123456.',
  });

  assert.equal(requestUrl, 'https://api.resend.com/emails');
  assert.equal(requestOptions.method, 'POST');
  assert.equal(requestOptions.headers.Authorization, 'Bearer test-api-key');
  assert.deepEqual(JSON.parse(requestOptions.body), {
    from: 'Van Rental <mail@example.com>',
    to: ['one@example.com', 'two@example.com'],
    subject: 'Reset your password',
    text: 'Your code is 123456.',
    reply_to: 'reply@example.com',
  });
  assert.deepEqual(result, { id: 'email-id' });
});

test('Resend transporter reports API errors as delivery failures', async () => {
  const transporter = createResendTransporter(
    'test-api-key',
    async () => ({
      ok: false,
      status: 422,
      json: async () => ({ message: 'Sender domain is not verified.' }),
    }),
  );

  await assert.rejects(
    transporter.sendMail({
      from: 'mail@example.com',
      to: 'user@example.com',
      subject: 'Test',
      text: 'Test email',
    }),
    {
      code: 'RESEND_HTTP_422',
      message: 'Sender domain is not verified.',
    },
  );
});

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
