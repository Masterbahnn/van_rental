function createResendTransporter(apiKey, fetchFn = fetch) {
  return {
    async sendMail(message) {
      const recipients = Array.isArray(message.to)
        ? message.to
        : String(message.to || '')
            .split(',')
            .map((recipient) => recipient.trim())
            .filter(Boolean);
      const payload = {
        from: message.from,
        to: recipients,
        subject: message.subject,
        ...(message.text ? { text: message.text } : {}),
        ...(message.html ? { html: message.html } : {}),
        ...(message.replyTo ? { reply_to: message.replyTo } : {}),
      };
      const response = await fetchFn('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
        signal: AbortSignal.timeout(15000),
      });

      let result;
      try {
        result = await response.json();
      } catch (_error) {
        result = null;
      }
      if (!response.ok) {
        throw Object.assign(
          new Error(
            typeof result?.message === 'string'
              ? result.message
              : `Email provider returned HTTP ${response.status}.`,
          ),
          { code: `RESEND_HTTP_${response.status}` },
        );
      }
      return result;
    },
  };
}

function createGmailApiTransporter({
  clientId,
  clientSecret,
  refreshToken,
  fetchFn = fetch,
}) {
  let cachedAccessToken = '';
  let accessTokenExpiresAt = 0;

  async function getAccessToken() {
    if (cachedAccessToken && Date.now() < accessTokenExpiresAt - 60_000) {
      return cachedAccessToken;
    }

    const response = await fetchFn('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: clientSecret,
        refresh_token: refreshToken,
        grant_type: 'refresh_token',
      }),
      signal: AbortSignal.timeout(15000),
    });
    let result;
    try {
      result = await response.json();
    } catch (_error) {
      result = null;
    }
    if (!response.ok || typeof result?.access_token !== 'string') {
      throw Object.assign(
        new Error(
          result?.error_description ||
            result?.error?.message ||
            result?.error ||
            `Google OAuth returned HTTP ${response.status}.`,
        ),
        { code: `GOOGLE_OAUTH_HTTP_${response.status}` },
      );
    }

    cachedAccessToken = result.access_token;
    accessTokenExpiresAt =
      Date.now() + Math.max(0, Number(result.expires_in) || 3600) * 1000;
    return cachedAccessToken;
  }

  return {
    async sendMail(message) {
      const recipients = Array.isArray(message.to)
        ? message.to
        : String(message.to || '')
            .split(',')
            .map((recipient) => recipient.trim())
            .filter(Boolean);
      const from = String(message.from || '');
      const replyTo = message.replyTo
        ? String(message.replyTo)
        : '';
      if (/[\r\n]/.test(from) || /[\r\n]/.test(replyTo) ||
          recipients.some((recipient) => /[\r\n]/.test(recipient))) {
        throw Object.assign(new Error('Invalid email header.'), {
          code: 'INVALID_EMAIL_HEADER',
        });
      }

      const body = Buffer.from(String(message.text || ''), 'utf8')
        .toString('base64')
        .match(/.{1,76}/g)
        ?.join('\r\n') || '';
      const headers = [
        `From: ${from}`,
        `To: ${recipients.join(', ')}`,
        `Subject: =?UTF-8?B?${Buffer.from(String(message.subject || ''), 'utf8').toString('base64')}?=`,
        ...(replyTo ? [`Reply-To: ${replyTo}`] : []),
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=UTF-8',
        'Content-Transfer-Encoding: base64',
      ];
      const raw = Buffer.from(
        `${headers.join('\r\n')}\r\n\r\n${body}\r\n`,
        'utf8',
      ).toString('base64url');
      const accessToken = await getAccessToken();
      const response = await fetchFn(
        'https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${accessToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({ raw }),
          signal: AbortSignal.timeout(15000),
        },
      );
      let result;
      try {
        result = await response.json();
      } catch (_error) {
        result = null;
      }
      if (!response.ok) {
        throw Object.assign(
          new Error(
            result?.error?.message ||
              `Gmail API returned HTTP ${response.status}.`,
          ),
          { code: `GMAIL_API_HTTP_${response.status}` },
        );
      }
      return result;
    },
  };
}

function sendEmail(transporter, message, label, logger = console) {
  return Promise.resolve()
    .then(() => transporter.sendMail(message))
    .then(
      (result) => {
        logger.info(`${label} email sent.`);
        return result;
      },
      (error) => {
        logger.error(
          `${label} email failed:`,
          error?.code || error?.name || 'UnknownError',
          error?.message || String(error),
        );
        throw error;
      },
    );
}

function sendEmailInBackground(transporter, message, label, logger = console) {
  void sendEmail(transporter, message, label, logger).catch(() => {});
}

module.exports = {
  createGmailApiTransporter,
  createResendTransporter,
  sendEmail,
  sendEmailInBackground,
};
