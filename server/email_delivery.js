function sendEmailInBackground(transporter, message, label, logger = console) {
  void Promise.resolve()
    .then(() => transporter.sendMail(message))
    .then(
      () => logger.info(`${label} email sent.`),
      (error) =>
        logger.error(
          `${label} email failed:`,
          error?.code || error?.name || 'UnknownError',
          error?.message || String(error),
        ),
    );
}

module.exports = { sendEmailInBackground };
