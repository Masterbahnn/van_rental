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

module.exports = { sendEmail, sendEmailInBackground };
