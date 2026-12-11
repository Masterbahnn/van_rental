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
  createResendTransporter,
  sendEmail,
  sendEmailInBackground,
};
