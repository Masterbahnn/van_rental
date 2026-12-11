const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });

const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const jwt = require('jsonwebtoken');
const mysql = require('mysql2/promise');
const multer = require('multer');
const { v2: cloudinary } = require('cloudinary');
const nodemailer = require('nodemailer');
const { generateAccountCode } = require('./account-code');
const {
  createGmailApiTransporter,
  createResendTransporter,
  sendEmail,
  sendEmailInBackground,
} = require('./email_delivery');

const app = express();
app.use(cors());
app.use(express.json({ limit: '100kb' }));

const port = Number(process.env.PORT || process.env.NOTIFICATION_PORT || 3000);
const jwtSecret = process.env.API_JWT_SECRET;
const gmailAddress = process.env.GMAIL_ADDRESS || '';
const gmailAppPassword = (process.env.GMAIL_APP_PASSWORD || '').replace(/\s/g, '');
const gmailOAuthClientId = process.env.GMAIL_OAUTH_CLIENT_ID || '';
const gmailOAuthClientSecret = process.env.GMAIL_OAUTH_CLIENT_SECRET || '';
const gmailOAuthRefreshToken = process.env.GMAIL_OAUTH_REFRESH_TOKEN || '';
const hasGmailOAuthSettings = Boolean(
  gmailOAuthClientId || gmailOAuthClientSecret || gmailOAuthRefreshToken,
);
const gmailOAuthConfigured = Boolean(
  gmailOAuthClientId && gmailOAuthClientSecret && gmailOAuthRefreshToken,
);
const resendApiKey = process.env.RESEND_API_KEY || '';
const emailFrom = process.env.EMAIL_FROM ||
  (gmailAddress ? `Van Rental System <${gmailAddress}>` : '');
const imageUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (_request, file, callback) => {
    if (!['image/jpeg', 'image/jpg', 'image/png', 'image/webp'].includes(file.mimetype)) {
      const error = Object.assign(
        new Error(
          `Unsupported image type (${file.mimetype || 'unknown'}). Use JPEG, PNG, or WebP.`,
        ),
        { status: 415 },
      );
      callback(error);
      return;
    }
    callback(null, true);
  },
});

if (!jwtSecret || jwtSecret.length < 32) {
  throw new Error('API_JWT_SECRET must contain at least 32 characters.');
}

cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
  secure: true,
});

function createPool() {
  const uri = process.env.MYSQL_URL || process.env.DATABASE_URL;
  const mysqlSslCa = process.env.MYSQL_SSL_CA?.replace(/\\n/g, '\n').trim();
  const ssl =
    process.env.MYSQL_SSL === 'true'
      ? mysqlSslCa
        ? { ca: mysqlSslCa }
        : {}
      : undefined;
  if (uri) {
    const connection = new URL(uri);
    return mysql.createPool({
      host: connection.hostname,
      port: Number(connection.port || 3306),
      user: decodeURIComponent(connection.username),
      password: decodeURIComponent(connection.password),
      database: decodeURIComponent(connection.pathname.replace(/^\/+/, '')),
      waitForConnections: true,
      connectionLimit: 10,
      ssl,
    });
  }
  const host = process.env.MYSQLHOST;
  const user = process.env.MYSQLUSER;
  const password = process.env.MYSQLPASSWORD;
  const database = process.env.MYSQLDATABASE;
  if (!host || !user || !password || !database) {
    throw new Error('Set MYSQL_URL or MYSQLHOST, MYSQLUSER, MYSQLPASSWORD, and MYSQLDATABASE.');
  }
  return mysql.createPool({
    host,
    port: Number(process.env.MYSQLPORT || 3306),
    user,
    password,
    database,
    waitForConnections: true,
    connectionLimit: 10,
    ssl,
  });
}

const pool = createPool();

function publicAccount(row) {
  return {
    id: Number(row.account_id),
    accountCode: String(row.account_code ?? ''),
    accountType: String(row.account_type ?? ''),
    email: String(row.account_email ?? ''),
    firstName: String(row.first_name ?? ''),
    lastName: String(row.last_name ?? ''),
    contactNo: String(row.contact_no ?? ''),
    address: String(row.address ?? ''),
  };
}

function issueToken(account) {
  return jwt.sign(
    { sub: String(account.id), role: account.accountType },
    jwtSecret,
    { expiresIn: '24h', issuer: 'van-rental-api' },
  );
}

async function requireAuth(request, response, next) {
  const authorization = request.get('authorization') || '';
  const match = /^Bearer\s+(.+)$/i.exec(authorization);
  if (!match) return response.status(401).json({ error: 'Sign-in required.' });
  try {
    const claims = jwt.verify(match[1], jwtSecret, {
      issuer: 'van-rental-api',
    });
    const [rows] = await pool.execute(
      'SELECT account_type FROM accounts WHERE account_id = ?',
      [Number(claims.sub)],
    );
    if (!rows[0]) {
      return response.status(401).json({ error: 'Session expired. Sign in again.' });
    }
    request.auth = { ...claims, role: String(rows[0].account_type) };
    return next();
  } catch (_error) {
    if (_error instanceof jwt.JsonWebTokenError ||
        _error instanceof jwt.TokenExpiredError) {
      return response.status(401).json({ error: 'Session expired. Sign in again.' });
    }
    return next(_error);
  }
}

function requireRole(...roles) {
  return (request, response, next) => {
    if (!roles.includes(request.auth.role)) {
      return response.status(403).json({ error: 'You do not have permission to perform this action.' });
    }
    return next();
  };
}

function accountId(request) {
  return Number(request.auth.sub);
}

function validEmail(value) {
  return typeof value === 'string' && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function emailDeliveryConfigured() {
  if (hasGmailOAuthSettings) {
    return gmailOAuthConfigured && validEmail(gmailAddress);
  }
  return resendApiKey
    ? Boolean(process.env.EMAIL_FROM)
    : Boolean(gmailAddress && gmailAppPassword);
}

let emailTransporter;

function createEmailTransporter() {
  if (emailTransporter) return emailTransporter;
  if (gmailOAuthConfigured) {
    emailTransporter = createGmailApiTransporter({
      clientId: gmailOAuthClientId,
      clientSecret: gmailOAuthClientSecret,
      refreshToken: gmailOAuthRefreshToken,
    });
  } else if (resendApiKey) {
    emailTransporter = createResendTransporter(resendApiKey);
  } else {
    emailTransporter = nodemailer.createTransport({
      service: 'gmail',
      auth: { user: gmailAddress, pass: gmailAppPassword },
    });
  }
  return emailTransporter;
}

function emailDeliveryDiagnostic(error) {
  const diagnostic = String(error?.code || error?.name || 'EMAIL_DELIVERY_FAILED');
  return /^[A-Z0-9_]{1,64}$/.test(diagnostic)
    ? diagnostic
    : 'EMAIL_DELIVERY_FAILED';
}

function passwordResetCodeHash(accountId, code) {
  return crypto
    .createHmac('sha256', jwtSecret)
    .update(`${accountId}:${code}`)
    .digest('hex');
}

function passwordResetCodeMatches(accountId, code, storedHash) {
  const actual = Buffer.from(passwordResetCodeHash(accountId, code), 'hex');
  const expected = Buffer.from(String(storedHash), 'hex');
  return actual.length === expected.length &&
    crypto.timingSafeEqual(actual, expected);
}

async function ensurePasswordResetTable() {
  await pool.execute(
    'CREATE TABLE IF NOT EXISTS account_password_reset_codes (account_id INT NOT NULL PRIMARY KEY, code_hash CHAR(64) NOT NULL, expires_at DATETIME NOT NULL, attempts TINYINT UNSIGNED NOT NULL DEFAULT 0)',
  );
}

function pbkdf2Hash(password) {
  const salt = crypto.randomBytes(16);
  const key = crypto.pbkdf2Sync(password, salt, 120000, 32, 'sha256');
  return `pbkdf2_sha256$120000$${salt.toString('base64url')}$${key.toString('base64url')}`;
}

function verifyPassword(password, encoded) {
  const parts = String(encoded).split('$');
  if (parts.length !== 4 || parts[0] !== 'pbkdf2_sha256') return false;
  const iterations = Number(parts[1]);
  if (!Number.isInteger(iterations) || iterations < 10000 || iterations > 1000000) {
    return false;
  }
  try {
    const salt = Buffer.from(parts[2], 'base64url');
    const expected = Buffer.from(parts[3], 'base64url');
    if (salt.length !== 16 || expected.length !== 32) return false;
    const actual = crypto.pbkdf2Sync(password, salt, iterations, 32, 'sha256');
    return crypto.timingSafeEqual(actual, expected);
  } catch (_error) {
    return false;
  }
}

async function loadAccount(id) {
  const [rows] = await pool.execute(
    'SELECT account_id, account_code, account_type, account_email, first_name, last_name, contact_no, address FROM accounts WHERE account_id = ?',
    [id],
  );
  return rows[0] ? publicAccount(rows[0]) : null;
}

function requireSelfOrManager(request, response, next) {
  const targetId = Number(request.params.id);
  if (!Number.isInteger(targetId) || targetId <= 0) {
    return response.status(400).json({ error: 'Invalid account ID.' });
  }
  if (targetId !== accountId(request) &&
      !['manager', 'admin'].includes(request.auth.role)) {
    return response.status(403).json({ error: 'You do not have permission to access this account.' });
  }
  return next();
}

function uploadToCloudinary(file) {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(
      {
        folder: process.env.CLOUDINARY_FOLDER || 'van-rental/units',
        resource_type: 'image',
        allowed_formats: ['jpg', 'jpeg', 'png', 'webp'],
      },
      (error, result) => {
        if (error) reject(error);
        else resolve(result);
      },
    );
    stream.end(file.buffer);
  });
}

function cloudinaryPublicId(pictureRef) {
  let url;
  try {
    url = new URL(pictureRef);
  } catch (_error) {
    return null;
  }
  if (url.hostname !== 'res.cloudinary.com') return null;
  const match = /\/image\/upload\/(?:v\d+\/)?(.+)\.[a-z0-9]+$/i.exec(url.pathname);
  return match ? decodeURIComponent(match[1]) : null;
}

app.get('/health', (_request, response) => {
  response.json({ ok: true });
});

app.get('/health/database', async (_request, response, next) => {
  try {
    await pool.query('SELECT 1');
    response.json({ ok: true, database: 'connected' });
  } catch (error) {
    next(error);
  }
});

app.post('/api/auth/signup', async (request, response, next) => {
  try {
    const { email, firstName, lastName, contactNo, password, address } = request.body || {};
    if (!validEmail(email) || !firstName?.trim() || !lastName?.trim() ||
        !contactNo?.trim() || !address?.trim() ||
        typeof password !== 'string' ||
        !/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)[A-Za-z\d]{8,20}$/.test(password)) {
      return response.status(400).json({ error: 'Invalid account details.' });
    }
    const emailAddress = email.trim();
    const passwordHash = pbkdf2Hash(password);
    for (let attempt = 0; attempt < 5; attempt++) {
      try {
        const [result] = await pool.execute(
          'INSERT INTO accounts (account_email, first_name, last_name, contact_no, account_password, address, account_code, account_type) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [
            emailAddress,
            firstName.trim(),
            lastName.trim(),
            contactNo.trim(),
            passwordHash,
            address.trim(),
            generateAccountCode(),
            'client',
          ],
        );
        return response.status(201).json({ id: Number(result.insertId) });
      } catch (error) {
        if (error.code !== 'ER_DUP_ENTRY') throw error;
        const [existingAccounts] = await pool.execute(
          'SELECT account_id FROM accounts WHERE account_email = ? LIMIT 1',
          [emailAddress],
        );
        if (existingAccounts.length) {
          return response
            .status(409)
            .json({ error: 'An account with this email already exists.' });
        }
        if (attempt === 4) throw error;
      }
    }
  } catch (error) {
    next(error);
  }
});

app.post('/api/auth/forgot-password', async (request, response, next) => {
  try {
    const { email } = request.body || {};
    if (!validEmail(email)) {
      return response.status(400).json({ error: 'Enter a valid email address.' });
    }

    await ensurePasswordResetTable();
    const [rows] = await pool.execute(
      'SELECT account_id, first_name FROM accounts WHERE account_email = ? LIMIT 1',
      [email.trim()],
    );
    if (!rows[0]) {
      return response.json({
        sent: true,
        message: 'If an account exists for that email, a reset code has been sent.',
      });
    }

    const account = rows[0];
    const code = String(crypto.randomInt(100000, 1000000));
    const codeHash = passwordResetCodeHash(account.account_id, code);
    await pool.execute(
      'INSERT INTO account_password_reset_codes (account_id, code_hash, expires_at, attempts) VALUES (?, ?, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 10 MINUTE), 0) ON DUPLICATE KEY UPDATE code_hash = ?, expires_at = DATE_ADD(UTC_TIMESTAMP(), INTERVAL 10 MINUTE), attempts = 0',
      [account.account_id, codeHash, codeHash],
    );

    if (!emailDeliveryConfigured()) {
      await pool.execute(
        'DELETE FROM account_password_reset_codes WHERE account_id = ? AND code_hash = ?',
        [account.account_id, codeHash],
      );
      return response.status(503).json({
        error: 'Password reset email is not configured on the server.',
      });
    }

    const transporter = createEmailTransporter();
    try {
      await sendEmail(transporter, {
        from: emailFrom,
        to: email.trim(),
        subject: 'Your Van Rental password reset code',
        text: [
          `Hello ${account.first_name || 'there'},`,
          '',
          `Your password reset code is ${code}.`,
          'This code expires in 10 minutes. If you did not request a reset, you can ignore this email.',
        ].join('\n'),
      }, 'Password reset');
    } catch (error) {
      await pool.execute(
        'DELETE FROM account_password_reset_codes WHERE account_id = ? AND code_hash = ?',
        [account.account_id, codeHash],
      );
      return response.status(502).json({
        error: 'The reset email could not be sent. Please try again later.',
        diagnostic: emailDeliveryDiagnostic(error),
      });
    }

    response.json({
      sent: true,
      message: 'If an account exists for that email, a reset code has been sent.',
    });
  } catch (error) {
    next(error);
  }
});

app.post('/api/auth/verify-password-reset-code', async (request, response, next) => {
  try {
    const { email, code } = request.body || {};
    if (!validEmail(email) || typeof code !== 'string' || !/^\d{6}$/.test(code)) {
      return response.status(400).json({ error: 'Enter a valid email address and six-digit code.' });
    }

    await ensurePasswordResetTable();
    const [accounts] = await pool.execute(
      'SELECT account_id FROM accounts WHERE account_email = ? LIMIT 1',
      [email.trim()],
    );
    if (!accounts[0]) return response.json({ valid: false });

    const id = accounts[0].account_id;
    const connection = await pool.getConnection();
    try {
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        'SELECT code_hash, attempts, (expires_at > UTC_TIMESTAMP()) AS not_expired FROM account_password_reset_codes WHERE account_id = ? FOR UPDATE',
        [id],
      );
      const row = rows[0];
      if (!row || Number(row.not_expired) !== 1 || Number(row.attempts) >= 5) {
        await connection.execute(
          'DELETE FROM account_password_reset_codes WHERE account_id = ?',
          [id],
        );
        await connection.commit();
        return response.json({ valid: false });
      }

      if (!passwordResetCodeMatches(id, code, row.code_hash)) {
        if (Number(row.attempts) >= 4) {
          await connection.execute(
            'DELETE FROM account_password_reset_codes WHERE account_id = ?',
            [id],
          );
        } else {
          await connection.execute(
            'UPDATE account_password_reset_codes SET attempts = attempts + 1 WHERE account_id = ?',
            [id],
          );
        }
        await connection.commit();
        return response.json({ valid: false });
      }

      await connection.commit();
      response.json({ valid: true });
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
  } catch (error) {
    next(error);
  }
});

app.post('/api/auth/reset-password', async (request, response, next) => {
  const { email, code, newPassword } = request.body || {};
  if (!validEmail(email) || typeof code !== 'string' || !/^\d{6}$/.test(code) ||
      typeof newPassword !== 'string' ||
      !/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)[A-Za-z\d]{8,20}$/.test(newPassword)) {
    return response.status(400).json({ error: 'Enter a valid email, reset code, and password.' });
  }

  let connection;
  try {
    await ensurePasswordResetTable();
    const [accounts] = await pool.execute(
      'SELECT account_id FROM accounts WHERE account_email = ? LIMIT 1',
      [email.trim()],
    );
    if (!accounts[0]) return response.status(400).json({ error: 'The reset code is invalid or expired.' });

    const id = accounts[0].account_id;
    connection = await pool.getConnection();
    await connection.beginTransaction();
    const [rows] = await connection.execute(
      'SELECT code_hash, attempts, (expires_at > UTC_TIMESTAMP()) AS not_expired FROM account_password_reset_codes WHERE account_id = ? FOR UPDATE',
      [id],
    );
    const row = rows[0];
    if (!row || Number(row.not_expired) !== 1 || Number(row.attempts) >= 5 ||
        !passwordResetCodeMatches(id, code, row.code_hash)) {
      if (row && Number(row.not_expired) === 1 && Number(row.attempts) < 4) {
        await connection.execute(
          'UPDATE account_password_reset_codes SET attempts = attempts + 1 WHERE account_id = ?',
          [id],
        );
      } else {
        await connection.execute(
          'DELETE FROM account_password_reset_codes WHERE account_id = ?',
          [id],
        );
      }
      await connection.commit();
      return response.status(400).json({ error: 'The reset code is invalid or expired.' });
    }

    await connection.execute(
      'UPDATE accounts SET account_password = ? WHERE account_id = ?',
      [pbkdf2Hash(newPassword), id],
    );
    await connection.execute(
      'DELETE FROM account_password_reset_codes WHERE account_id = ?',
      [id],
    );
    await connection.commit();
    response.json({ reset: true });
  } catch (error) {
    if (connection) await connection.rollback();
    next(error);
  } finally {
    connection?.release();
  }
});

app.post('/api/auth/login', async (request, response, next) => {
  try {
    const { email, password } = request.body || {};
    if (!validEmail(email) || typeof password !== 'string') {
      return response.status(400).json({ error: 'Invalid sign-in details.' });
    }
    const [rows] = await pool.execute(
      'SELECT * FROM accounts WHERE account_email = ? LIMIT 1',
      [email.trim()],
    );
    const row = rows[0];
    if (!row) return response.status(401).json({ error: 'Email or password is incorrect.' });
    const stored = String(row.account_password ?? '');
    const matches = stored.startsWith('pbkdf2_sha256$')
      ? verifyPassword(password, stored)
      : stored === password;
    if (!matches) return response.status(401).json({ error: 'Email or password is incorrect.' });
    if (!stored.startsWith('pbkdf2_sha256$')) {
      await pool.execute(
        'UPDATE accounts SET account_password = ? WHERE account_id = ? AND account_password = ?',
        [pbkdf2Hash(password), row.account_id, stored],
      );
    }
    const account = publicAccount(row);
    response.json({ account, token: issueToken(account) });
  } catch (error) {
    next(error);
  }
});

app.use('/api', requireAuth);

app.get('/api/accounts/me', async (request, response, next) => {
  try {
    const account = await loadAccount(accountId(request));
    if (!account) return response.status(404).json({ error: 'Account not found.' });
    response.json(account);
  } catch (error) {
    next(error);
  }
});

app.get('/api/accounts', requireRole('manager', 'admin'), async (_request, response, next) => {
  try {
    const [rows] = await pool.execute(
      'SELECT account_id, account_code, account_type, account_email, first_name, last_name, contact_no, address FROM accounts ORDER BY account_id DESC',
    );
    response.json(rows.map(publicAccount));
  } catch (error) {
    next(error);
  }
});

app.get('/api/accounts/management-emails', async (_request, response, next) => {
  try {
    const [rows] = await pool.execute(
      "SELECT DISTINCT account_email FROM accounts WHERE account_type IN ('manager', 'admin') AND account_email IS NOT NULL AND TRIM(account_email) <> '' ORDER BY account_email",
    );
    response.json([...new Set([
      ...rows.map((row) => String(row.account_email).trim()),
      'jakelakeshore250@gmail.com',
    ].filter(Boolean))].sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase())));
  } catch (error) {
    next(error);
  }
});

app.get('/api/accounts/drivers', async (request, response, next) => {
  try {
    const query = String(request.query.query || '').trim();
    const pattern = `%${query}%`;
    const [rows] = await pool.execute(
      `SELECT account_id, account_code, account_type, account_email, first_name, last_name, contact_no, address FROM accounts WHERE account_type = 'driver'${query ? " AND (CONCAT_WS(' ', first_name, last_name) LIKE ? OR account_email LIKE ? OR account_code LIKE ? OR contact_no LIKE ? OR address LIKE ?)" : ''} ORDER BY first_name, last_name`,
      query ? [pattern, pattern, pattern, pattern, pattern] : [],
    );
    response.json(rows.map(publicAccount));
  } catch (error) {
    next(error);
  }
});

app.get('/api/accounts/:id', requireSelfOrManager, async (request, response, next) => {
  try {
    const account = await loadAccount(Number(request.params.id));
    if (!account) return response.status(404).json({ error: 'Account not found.' });
    response.json(account);
  } catch (error) {
    next(error);
  }
});

app.patch('/api/accounts/:id', requireSelfOrManager, async (request, response, next) => {
  try {
    const { email, firstName, lastName, contactNo, address } = request.body || {};
    if (!validEmail(email) || !firstName?.trim() || !lastName?.trim()) {
      return response.status(400).json({ error: 'Invalid account details.' });
    }
    const [result] = await pool.execute(
      'UPDATE accounts SET account_email = ?, first_name = ?, last_name = ?, contact_no = ?, address = ? WHERE account_id = ?',
      [email.trim(), firstName.trim(), lastName.trim(), String(contactNo || '').trim(), String(address || '').trim(), Number(request.params.id)],
    );
    if (!result.affectedRows) return response.status(404).json({ error: 'Account not found or unchanged.' });
    response.json({ updated: true });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return response.status(409).json({ error: 'An account with this email already exists.' });
    }
    next(error);
  }
});

app.patch('/api/accounts/:id/type', requireRole('admin'), async (request, response, next) => {
  try {
    const { accountType } = request.body || {};
    if (!['client', 'driver', 'manager', 'admin'].includes(accountType)) {
      return response.status(400).json({ error: 'Invalid account type.' });
    }
    if (Number(request.params.id) === accountId(request)) {
      return response.status(403).json({ error: 'You cannot change your own account type.' });
    }
    const [result] = await pool.execute(
      'UPDATE accounts SET account_type = ? WHERE account_id = ?',
      [accountType, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.post('/api/accounts/:id/first-login/claim', requireSelfOrManager, async (request, response, next) => {
  try {
    await pool.execute(
      'CREATE TABLE IF NOT EXISTS account_login_email_notifications (account_id INT NOT NULL PRIMARY KEY, notified_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)',
    );
    const [result] = await pool.execute(
      'INSERT IGNORE INTO account_login_email_notifications (account_id) VALUES (?)',
      [Number(request.params.id)],
    );
    response.json({ claimed: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/accounts/:id/first-login/claim', requireSelfOrManager, async (request, response, next) => {
  try {
    await pool.execute(
      'DELETE FROM account_login_email_notifications WHERE account_id = ?',
      [Number(request.params.id)],
    );
    response.json({ released: true });
  } catch (error) {
    next(error);
  }
});

app.patch('/api/accounts/:id/password', requireSelfOrManager, async (request, response, next) => {
  try {
    const { currentPassword, newPassword } = request.body || {};
    const [rows] = await pool.execute(
      'SELECT account_password FROM accounts WHERE account_id = ?',
      [Number(request.params.id)],
    );
    if (!rows[0]) return response.json({ changed: false });
    const stored = String(rows[0].account_password ?? '');
    const matches = stored.startsWith('pbkdf2_sha256$')
      ? verifyPassword(String(currentPassword || ''), stored)
      : stored === currentPassword;
    if (!matches || typeof newPassword !== 'string' || newPassword.length < 8) {
      return response.json({ changed: false });
    }
    const [result] = await pool.execute(
      'UPDATE accounts SET account_password = ? WHERE account_id = ? AND account_password = ?',
      [pbkdf2Hash(newPassword), Number(request.params.id), stored],
    );
    response.json({ changed: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/accounts/:id', requireRole('admin'), async (request, response, next) => {
  try {
    if (Number(request.params.id) === accountId(request)) {
      return response.status(403).json({ error: 'You cannot delete your own account.' });
    }
    const [result] = await pool.execute(
      'DELETE FROM accounts WHERE account_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.get('/api/units', async (request, response, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT unit_id, unit_code, unit_plate_number, unit_name, unit_description, unit_status, unit_passenger_max, unit_price, unit_picture_ref FROM units${request.query.availableOnly === 'true' ? " WHERE unit_status = 'active'" : ''} ORDER BY unit_id DESC`,
    );
    response.json(rows);
  } catch (error) {
    next(error);
  }
});

app.post('/api/units', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { code, plateNumber, name, description, status, passengerMax, price, pictureRef } = request.body || {};
    const [result] = await pool.execute(
      'INSERT INTO units (unit_code, unit_plate_number, unit_name, unit_description, unit_status, unit_passenger_max, unit_price, unit_picture_ref) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [code, plateNumber, name, description, status, passengerMax, price, pictureRef],
    );
    response.status(201).json({ id: Number(result.insertId) });
  } catch (error) {
    next(error);
  }
});

app.patch('/api/units/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { plateNumber, name, description, status, passengerMax, price, pictureRef } = request.body || {};
    const [result] = await pool.execute(
      'UPDATE units SET unit_plate_number = ?, unit_name = ?, unit_description = ?, unit_status = ?, unit_passenger_max = ?, unit_price = ?, unit_picture_ref = ? WHERE unit_id = ?',
      [plateNumber, name, description, status, passengerMax, price, pictureRef, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/units/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const [result] = await pool.execute(
      'DELETE FROM units WHERE unit_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.get('/api/destinations', async (request, response, next) => {
  try {
    const query = String(request.query.query || '').trim();
    const pattern = `%${query}%`;
    const [rows] = await pool.execute(
      `SELECT destination_id, destination_code, destination_from, destination_to, destination_kilometers FROM destinations${query ? ' WHERE destination_from LIKE ? OR destination_to LIKE ? OR destination_code LIKE ? OR CAST(destination_kilometers AS CHAR) LIKE ?' : ''} ORDER BY destination_id DESC`,
      query ? [pattern, pattern, pattern, pattern] : [],
    );
    response.json(rows);
  } catch (error) {
    next(error);
  }
});

app.post('/api/destinations', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { code, from, to, kilometers } = request.body || {};
    const [result] = await pool.execute(
      'INSERT INTO destinations (destination_code, destination_from, destination_to, destination_kilometers) VALUES (?, ?, ?, ?)',
      [code, from, to, kilometers],
    );
    response.status(201).json({ id: Number(result.insertId) });
  } catch (error) {
    next(error);
  }
});

app.patch('/api/destinations/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { from, to, kilometers } = request.body || {};
    const [result] = await pool.execute(
      'UPDATE destinations SET destination_from = ?, destination_to = ?, destination_kilometers = ? WHERE destination_id = ?',
      [from, to, kilometers, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/destinations/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const [result] = await pool.execute(
      'DELETE FROM destinations WHERE destination_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.post('/api/uploads/unit-image', requireRole('manager', 'admin'), imageUpload.single('image'), async (request, response, next) => {
  try {
    if (!process.env.CLOUDINARY_CLOUD_NAME ||
        !process.env.CLOUDINARY_API_KEY ||
        !process.env.CLOUDINARY_API_SECRET) {
      return response.status(503).json({ error: 'Cloudinary is not configured on the server.' });
    }
    if (!request.file) return response.status(400).json({ error: 'Image file is required.' });
    const uploaded = await uploadToCloudinary(request.file);
    response.status(201).json({ url: uploaded.secure_url });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/uploads/unit-image', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const publicId = cloudinaryPublicId(request.body?.pictureRef);
    if (!publicId) return response.json({ deleted: false });
    const result = await cloudinary.uploader.destroy(publicId, { resource_type: 'image' });
    response.json({ deleted: result.result === 'ok' || result.result === 'not found' });
  } catch (error) {
    next(error);
  }
});

app.get('/api/rent-requests', async (request, response, next) => {
  try {
    const management = request.query.scope === 'management';
    const driverOnly = request.query.scope === 'driver';
    if (management && !['manager', 'admin'].includes(request.auth.role)) {
      return response.status(403).json({ error: 'Management access required.' });
    }
    const ownerId = management || driverOnly ? null : accountId(request);
    const [rows] = await pool.execute(
      `SELECT requests.req_id, requests.req_code, requests.req_datacreated AS request_created_at, requests.account_id, requests.req_driver, requests.req_passenger_count, requests.req_days, requests.req_rate, requests.unit_id, accounts.first_name, accounts.last_name, accounts.account_email, accounts.contact_no, driver.first_name AS driver_first_name, driver.last_name AS driver_last_name, driver.account_email AS driver_email, driver.contact_no AS driver_contact, driver_rating.average_rating AS driver_average_rating, driver_rating.rating_count AS driver_rating_count, units.unit_name, units.unit_code, units.unit_plate_number, destinations.destination_from, destinations.destination_to, destinations.destination_kilometers, completed.rent_datacreated AS rent_created_at, completed.rent_amount_tendered, completed.rent_discount, completed.rent_change, completed.rent_notes, COALESCE(completed.rent_unit_status, 'Pending') AS request_status FROM rents_requests AS requests LEFT JOIN accounts ON accounts.account_id = requests.account_id LEFT JOIN accounts AS driver ON driver.account_id = requests.req_driver LEFT JOIN (SELECT driver_account_id, AVG(rating) AS average_rating, COUNT(*) AS rating_count FROM rating_drivers GROUP BY driver_account_id) AS driver_rating ON driver_rating.driver_account_id = requests.req_driver LEFT JOIN units ON units.unit_id = requests.unit_id LEFT JOIN destinations ON destinations.destination_id = requests.destination_id LEFT JOIN rents_completed AS completed ON completed.req_id = requests.req_id${ownerId ? ' WHERE requests.account_id = ?' : driverOnly ? ' WHERE requests.req_driver = ?' : ''} ORDER BY requests.req_datacreated DESC, requests.req_id DESC`,
      ownerId ? [ownerId] : driverOnly ? [accountId(request)] : [],
    );
    response.json(rows);
  } catch (error) {
    next(error);
  }
});

app.post('/api/rent-requests', async (request, response, next) => {
  try {
    const { code, accountId: ownerId, unitId, destinationId, driverAccountId: driverId, passengerCount, days, rate } = request.body || {};
    if (Number(ownerId) !== accountId(request)) {
      return response.status(403).json({ error: 'You may only submit requests for your account.' });
    }
    const [result] = await pool.execute(
      'INSERT INTO rents_requests (req_code, account_id, unit_id, destination_id, req_driver, req_passenger_count, req_days, req_rate) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [code, ownerId, unitId, destinationId, driverId, passengerCount, days, rate],
    );
    response.status(201).json({ id: Number(result.insertId) });
  } catch (error) {
    next(error);
  }
});

app.patch('/api/rent-requests/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { accountId: ownerId, unitId, destinationId, driverAccountId: driverId, passengerCount, days, rate } = request.body || {};
    const [result] = await pool.execute(
      'UPDATE rents_requests SET account_id = ?, unit_id = ?, destination_id = ?, req_driver = ?, req_passenger_count = ?, req_days = ?, req_rate = ? WHERE req_id = ?',
      [ownerId, unitId, destinationId, driverId, passengerCount, days, rate, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/rent-requests/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const [result] = await pool.execute(
      'DELETE FROM rents_requests WHERE req_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.get('/api/rent-completed', async (request, response, next) => {
  try {
    const isDriver = request.auth.role === 'driver';
    const confirmations = isDriver && request.query.scope === 'confirmations';
    if (!isDriver && !['manager', 'admin'].includes(request.auth.role)) {
      return response.status(403).json({ error: 'Management or driver access required.' });
    }
    const [rows] = await pool.execute(
      `SELECT completed.rent_id, completed.rent_datacreated AS rent_created_at, requests.req_datacreated AS request_created_at, completed.req_id, completed.rent_amount_tendered, completed.rent_discount, completed.rent_change, completed.rent_unit_status, completed.rent_notes, requests.req_code, requests.req_passenger_count, requests.req_days, requests.req_rate, destinations.destination_from, destinations.destination_to, units.unit_id, units.unit_name, units.unit_code, units.unit_plate_number, accounts.first_name, accounts.last_name, accounts.contact_no AS customer_contact, driver.first_name AS driver_first_name, driver.last_name AS driver_last_name, driver.account_email AS driver_email, driver.contact_no AS driver_contact, ${isDriver ? 'NULL' : 'driver_rating.average_rating'} AS driver_average_rating, ${isDriver ? '0' : 'driver_rating.rating_count'} AS driver_rating_count FROM rents_completed AS completed JOIN rents_requests AS requests ON requests.req_id = completed.req_id JOIN units ON units.unit_id = requests.unit_id LEFT JOIN destinations ON destinations.destination_id = requests.destination_id LEFT JOIN accounts ON accounts.account_id = requests.account_id LEFT JOIN accounts AS driver ON driver.account_id = requests.req_driver ${isDriver ? '' : 'LEFT JOIN (SELECT driver_account_id, AVG(rating) AS average_rating, COUNT(*) AS rating_count FROM rating_drivers GROUP BY driver_account_id) AS driver_rating ON driver_rating.driver_account_id = requests.req_driver'}${isDriver ? confirmations ? " WHERE requests.req_driver = ? AND completed.rent_unit_status = 'Waiting Driver Confirmation'" : " WHERE requests.req_driver = ? AND completed.rent_unit_status IN ('Occupied', 'Returned', 'On situation')" : ''} ORDER BY completed.rent_datacreated DESC, completed.rent_id DESC`,
      isDriver ? [accountId(request)] : [],
    );
    response.json(rows);
  } catch (error) {
    next(error);
  }
});

app.post('/api/rent-completed/decision', requireRole('manager', 'admin'), async (request, response, next) => {
  const connection = await pool.getConnection();
  try {
    const { requestId, unitId, status, driverAccountId: driverId, amountTendered = 0, discount = 0, change = 0, notes = '' } = request.body || {};
    if (!['Denied', 'Occupied', 'Waiting Driver Confirmation'].includes(status) ||
        (status === 'Denied' && driverId != null) ||
        (status === 'Waiting Driver Confirmation' && driverId == null) ||
        (driverId != null && (!Number.isInteger(Number(driverId)) || Number(driverId) <= 0)) ||
        !Number.isFinite(Number(amountTendered)) || Number(amountTendered) < 0 ||
        !Number.isInteger(Number(discount)) || Number(discount) < 0 || Number(discount) > 100 ||
        !Number.isFinite(Number(change)) || Number(change) < 0 ||
        [...String(notes)].length > 255) {
      return response.status(400).json({ error: 'Invalid rental decision.' });
    }
    await connection.beginTransaction();
    const [requests] = await connection.execute(
      'SELECT req_id, unit_id FROM rents_requests WHERE req_id = ? FOR UPDATE',
      [requestId],
    );
    if (!requests[0] || Number(requests[0].unit_id) !== Number(unitId)) {
      throw Object.assign(new Error('The rental request could not be found.'), { status: 404 });
    }
    const [existing] = await connection.execute(
      'SELECT rent_id FROM rents_completed WHERE req_id = ? FOR UPDATE',
      [requestId],
    );
    if (existing.length) {
      throw Object.assign(new Error('This rental request has already been reviewed.'), { status: 409 });
    }
    if (status === 'Occupied' || status === 'Waiting Driver Confirmation') {
      const [units] = await connection.execute(
        'SELECT unit_status FROM units WHERE unit_id = ? FOR UPDATE',
        [unitId],
      );
      if (!units[0] || units[0].unit_status !== 'active') {
        throw Object.assign(new Error('This unit is no longer available.'), { status: 409 });
      }
    }
    if (driverId != null) {
      const [drivers] = await connection.execute(
        "SELECT account_id FROM accounts WHERE account_id = ? AND account_type = 'driver' FOR UPDATE",
        [driverId],
      );
      if (!drivers[0]) throw Object.assign(new Error('The selected driver could not be found.'), { status: 404 });
      await connection.execute(
        'UPDATE rents_requests SET req_driver = ? WHERE req_id = ?',
        [driverId, requestId],
      );
    }
    await connection.execute(
      'INSERT INTO rents_completed (req_id, rent_amount_tendered, rent_discount, rent_change, rent_unit_status, rent_notes) VALUES (?, ?, ?, ?, ?, ?)',
      [requestId, amountTendered, discount, change, status, String(notes).trim()],
    );
    if (status === 'Occupied' || status === 'Waiting Driver Confirmation') {
      await connection.execute(
        "UPDATE units SET unit_status = 'occupied' WHERE unit_id = ?",
        [unitId],
      );
    }
    await connection.commit();
    response.json({ recorded: true });
  } catch (error) {
    await connection.rollback();
    next(error);
  } finally {
    connection.release();
  }
});

app.patch('/api/rent-completed/:id/driver-confirmation', async (request, response, next) => {
  const connection = await pool.getConnection();
  try {
    if (request.auth.role !== 'driver') {
      return response.status(403).json({ error: 'Only the assigned driver can confirm this rental.' });
    }
    if (typeof request.body?.accepted !== 'boolean') {
      return response.status(400).json({ error: 'A driver acceptance decision is required.' });
    }

    await connection.beginTransaction();
    const [rows] = await connection.execute(
      `SELECT completed.rent_id, completed.rent_datacreated AS rent_created_at, completed.req_id, completed.rent_amount_tendered, completed.rent_discount, completed.rent_change, completed.rent_notes, requests.req_code, requests.req_days, requests.req_rate, requests.req_passenger_count, requests.req_datacreated AS request_created_at, customer.first_name AS customer_first_name, customer.last_name AS customer_last_name, customer.account_email AS customer_email, units.unit_name, units.unit_code, units.unit_plate_number, destinations.destination_from, destinations.destination_to, driver.first_name AS driver_first_name, driver.last_name AS driver_last_name, driver.account_email AS driver_email, driver.contact_no AS driver_contact FROM rents_completed AS completed JOIN rents_requests AS requests ON requests.req_id = completed.req_id JOIN units ON units.unit_id = requests.unit_id LEFT JOIN destinations ON destinations.destination_id = requests.destination_id JOIN accounts AS customer ON customer.account_id = requests.account_id JOIN accounts AS driver ON driver.account_id = requests.req_driver WHERE completed.rent_id = ? AND requests.req_driver = ? AND completed.rent_unit_status = 'Waiting Driver Confirmation' FOR UPDATE`,
      [Number(request.params.id), accountId(request)],
    );
    if (!rows[0]) {
      throw Object.assign(
        new Error('This rental is no longer waiting for your confirmation.'),
        { status: 404 },
      );
    }

    const nextStatus = request.body.accepted ? 'Occupied' : 'Denied';
    await connection.execute(
      'UPDATE rents_completed SET rent_unit_status = ? WHERE rent_id = ?',
      [nextStatus, Number(request.params.id)],
    );
    if (!request.body.accepted) {
      const [counts] = await connection.execute(
        "SELECT COUNT(CASE WHEN rent_unit_status = 'Occupied' THEN 1 END) AS occupied_count, COUNT(CASE WHEN rent_unit_status = 'On situation' THEN 1 END) AS maintenance_count FROM rents_completed AS completed JOIN rents_requests AS requests ON requests.req_id = completed.req_id WHERE requests.unit_id = (SELECT unit_id FROM rents_requests WHERE req_id = ?) AND completed.rent_id <> ?",
        [Number(rows[0].req_id), Number(request.params.id)],
      );
      const unitStatus = Number(counts[0].occupied_count) > 0
        ? 'occupied'
        : Number(counts[0].maintenance_count) > 0
          ? 'under maintenance'
          : 'active';
      await connection.execute(
        'UPDATE units SET unit_status = ? WHERE unit_id = (SELECT unit_id FROM rents_requests WHERE req_id = ?)',
        [unitStatus, Number(rows[0].req_id)],
      );
    }
    await connection.commit();

    let notificationQueued = null;
    if (request.body.accepted) {
      notificationQueued = false;
      try {
        if (!emailDeliveryConfigured() || !validEmail(rows[0].customer_email)) {
          throw new Error('Requester email delivery is not configured.');
        }
        const transporter = createEmailTransporter();
        const rent = rows[0];
        const customerName = [rent.customer_first_name, rent.customer_last_name]
          .filter(Boolean)
          .join(' ') || 'Customer';
        const driverName = [rent.driver_first_name, rent.driver_last_name]
          .filter(Boolean)
          .join(' ') || 'Assigned driver';
        const route = [rent.destination_from, rent.destination_to]
          .filter(Boolean)
          .join(' to ') || 'Unavailable';
        const total = Number(rent.req_days) * Number(rent.req_rate);
        const discountedTotal = total * (100 - Number(rent.rent_discount)) / 100;
        sendEmailInBackground(transporter, {
          from: emailFrom,
          to: rent.customer_email,
          subject: `Rental receipt: ${rent.req_code}`,
          text: [
            'Your rental request has been approved by the assigned driver.',
            '',
            'RENTAL RECEIPT',
            `Request: ${rent.req_code}`,
            `Requested: ${rent.request_created_at}`,
            `Approved: ${rent.rent_created_at}`,
            `Customer: ${customerName}`,
            `Unit: ${rent.unit_name} · ${rent.unit_code} · ${rent.unit_plate_number}`,
            `Route: ${route}`,
            `Rental period: ${rent.req_days} day(s)`,
            `Passengers: ${rent.req_passenger_count}`,
            `Rate per day: ${Number(rent.req_rate).toFixed(2)}`,
            `Total: ${total.toFixed(2)}`,
            `Discount: ${rent.rent_discount}%`,
            `Amount tendered: ${Number(rent.rent_amount_tendered).toFixed(2)}`,
            `Amount due after discount: ${discountedTotal.toFixed(2)}`,
            `Change: ${Number(rent.rent_change).toFixed(2)}`,
            `Notes: ${rent.rent_notes || 'None'}`,
            '',
            'DRIVER CONTACT',
            `Driver name: ${driverName}`,
            `Email: ${rent.driver_email || 'Unavailable'}`,
            `Contact: ${rent.driver_contact || 'Unavailable'}`,
          ].join('\n'),
        }, 'Rental receipt');
        notificationQueued = true;
      } catch (error) {
        console.error(
          'Rental receipt email could not be queued:',
          error.code || error.name,
          error.message,
        );
      }
    }
    response.json({ updated: true, notificationQueued });
  } catch (error) {
    await connection.rollback();
    next(error);
  } finally {
    connection.release();
  }
});

app.patch('/api/rent-completed/:id/status', async (request, response, next) => {
  const connection = await pool.getConnection();
  try {
    const { status } = request.body || {};
    const isDriver = request.auth.role === 'driver';
    const allowed = isDriver
      ? ['Occupied', 'Returned', 'On situation']
      : ['Denied', 'Occupied', 'Returned', 'On situation'];
    if (!allowed.includes(status) || (!isDriver && !['manager', 'admin'].includes(request.auth.role))) {
      return response.status(403).json({ error: 'You cannot set this rental status.' });
    }
    await connection.beginTransaction();
    const [rows] = await connection.execute(
      `SELECT completed.req_id, completed.rent_unit_status, requests.req_code, units.unit_name, units.unit_code, units.unit_plate_number, driver.first_name AS driver_first_name, driver.last_name AS driver_last_name FROM rents_completed AS completed JOIN rents_requests AS requests ON requests.req_id = completed.req_id JOIN units ON units.unit_id = requests.unit_id LEFT JOIN accounts AS driver ON driver.account_id = requests.req_driver WHERE completed.rent_id = ?${isDriver ? " AND requests.req_driver = ? AND completed.rent_unit_status IN ('Occupied', 'Returned', 'On situation')" : ''} FOR UPDATE`,
      isDriver ? [Number(request.params.id), accountId(request)] : [Number(request.params.id)],
    );
    if (!rows[0]) throw Object.assign(new Error('The completed rental could not be found.'), { status: 404 });
    const previousStatus = String(rows[0].rent_unit_status);
    if (previousStatus === 'Returned' && status !== previousStatus) {
      throw Object.assign(
        new Error('A returned rental cannot be changed.'),
        { status: 409 },
      );
    }
    const requestId = Number(rows[0].req_id);
    await connection.execute(
      'UPDATE rents_completed SET rent_unit_status = ? WHERE rent_id = ?',
      [status, Number(request.params.id)],
    );
    const [units] = await connection.execute(
      'SELECT unit_id FROM rents_requests WHERE req_id = ?',
      [requestId],
    );
    if (!units[0]) throw new Error('The unit for this rental could not be found.');
    const unitId = Number(units[0].unit_id);
    let unitStatus = status === 'Occupied' ? 'occupied'
      : status === 'On situation' ? 'under maintenance' : 'active';
    if (status === 'Returned' || status === 'Denied') {
      const [counts] = await connection.execute(
        "SELECT COUNT(CASE WHEN rent_unit_status = 'Occupied' THEN 1 END) AS occupied_count, COUNT(CASE WHEN rent_unit_status = 'On situation' THEN 1 END) AS maintenance_count FROM rents_completed AS completed JOIN rents_requests AS requests ON requests.req_id = completed.req_id WHERE requests.unit_id = ? AND completed.rent_id <> ?",
        [unitId, Number(request.params.id)],
      );
      if (Number(counts[0].occupied_count) > 0) unitStatus = 'occupied';
      else if (Number(counts[0].maintenance_count) > 0) unitStatus = 'under maintenance';
    }
    await connection.execute(
      'UPDATE units SET unit_status = ? WHERE unit_id = ?',
      [unitStatus, unitId],
    );
    await connection.commit();

    let notificationQueued = null;
    if (
      isDriver &&
      ['On situation', 'Returned'].includes(status) &&
      previousStatus !== status
    ) {
      notificationQueued = false;
      try {
        if (!emailDeliveryConfigured()) {
          throw new Error('Email notification sender is not configured.');
        }
        const [managementRows] = await pool.execute(
          "SELECT DISTINCT account_email FROM accounts WHERE account_type IN ('manager', 'admin') AND account_email IS NOT NULL AND TRIM(account_email) <> ''",
        );
        const recipients = [
          ...new Set(
            managementRows
              .map((row) => String(row.account_email).trim())
              .filter(validEmail),
          ),
        ];
        if (!recipients.length) {
          throw new Error('No manager or admin email addresses are configured.');
        }
        const transporter = createEmailTransporter();
        const driverName = [
          rows[0].driver_first_name,
          rows[0].driver_last_name,
        ]
          .filter(Boolean)
          .join(' ') || 'Assigned driver';
        const unitDescription = [
          rows[0].unit_name,
          rows[0].unit_code,
          rows[0].unit_plate_number,
        ]
          .filter(Boolean)
          .join(' · ');
        const isReturn = status === 'Returned';
        sendEmailInBackground(transporter, {
          from: emailFrom,
          to: recipients.join(','),
          subject: isReturn
            ? `Unit returned: ${rows[0].unit_code}`
            : `Unit condition reported: ${rows[0].unit_code}`,
          text: [
            isReturn
              ? `Rental ${rows[0].req_code} was marked "Returned" by ${driverName}.`
              : `Rental ${rows[0].req_code} was marked "On situation" by ${driverName}.`,
            `Unit: ${unitDescription}`,
          ].join('\n'),
        }, 'Unit status notification');
        notificationQueued = true;
      } catch (error) {
        console.error(
          'Unit situation notification could not be queued:',
          error.code || error.name,
          error.message,
        );
        notificationQueued = false;
      }
    }
    response.json({ updated: true, notificationQueued });
  } catch (error) {
    await connection.rollback();
    next(error);
  } finally {
    connection.release();
  }
});

app.get('/api/driver-ratings', async (request, response, next) => {
  try {
    const driverId = request.query.driverId == null ? null : Number(request.query.driverId);
    const query = String(request.query.query || '').trim();
    if (request.query.summaries === 'true') {
      const pattern = `%${query}%`;
      const [rows] = await pool.execute(
        `SELECT driver.account_id, driver.account_code, driver.account_type, driver.first_name, driver.last_name, driver.account_email, driver.contact_no, driver.address, COUNT(feedback.rd_id) AS rating_count, AVG(feedback.rating) AS average_rating FROM accounts AS driver LEFT JOIN rating_drivers AS feedback ON feedback.driver_account_id = driver.account_id WHERE driver.account_type = 'driver'${query ? " AND (CONCAT_WS(' ', driver.first_name, driver.last_name) LIKE ? OR driver.account_email LIKE ? OR driver.account_code LIKE ? OR driver.contact_no LIKE ? OR driver.address LIKE ?)" : ''} GROUP BY driver.account_id, driver.account_code, driver.account_type, driver.first_name, driver.last_name, driver.account_email, driver.contact_no, driver.address ORDER BY driver.first_name, driver.last_name`,
        query ? [pattern, pattern, pattern, pattern, pattern] : [],
      );
      return response.json(rows);
    }
    if (driverId == null && !['manager', 'admin'].includes(request.auth.role)) {
      return response.status(403).json({ error: 'Management access required.' });
    }
    const canSeeRaterEmails = ['manager', 'admin'].includes(request.auth.role);
    const params = [];
    const filter = driverId == null ? '' : ' WHERE feedback.driver_account_id = ?';
    if (driverId != null) params.push(driverId);
    const [rows] = await pool.execute(
      `SELECT feedback.rd_id, feedback.rater_account_id, feedback.driver_account_id, feedback.rating, feedback.rd_description, rater.first_name AS rater_first_name, rater.last_name AS rater_last_name, rater.account_email AS rater_email, driver.first_name AS driver_first_name, driver.last_name AS driver_last_name FROM rating_drivers AS feedback LEFT JOIN accounts AS rater ON rater.account_id = feedback.rater_account_id LEFT JOIN accounts AS driver ON driver.account_id = feedback.driver_account_id${filter} ORDER BY feedback.rd_id DESC`,
      params,
    );
    response.json(
      canSeeRaterEmails
        ? rows
        : rows.map(({ rater_email, ...row }) => ({
            ...row,
            rater_email: null,
          })),
    );
  } catch (error) {
    next(error);
  }
});

app.post('/api/driver-ratings', async (request, response, next) => {
  try {
    const { raterAccountId, driverAccountId: driverId, rating, description } = request.body || {};
    if (Number(raterAccountId) !== accountId(request) ||
        !Number.isInteger(Number(rating)) || Number(rating) < 1 || Number(rating) > 5) {
      return response.status(400).json({ error: 'Invalid driver rating.' });
    }
    const [result] = await pool.execute(
      'INSERT INTO rating_drivers (rater_account_id, driver_account_id, rating, rd_description) VALUES (?, ?, ?, ?)',
      [raterAccountId, driverId, rating, description],
    );
    response.status(201).json({ id: Number(result.insertId) });
  } catch (error) {
    next(error);
  }
});

app.put('/api/driver-ratings/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { raterAccountId, driverAccountId: driverId, rating, description } = request.body || {};
    const [result] = await pool.execute(
      'UPDATE rating_drivers SET rater_account_id = ?, driver_account_id = ?, rating = ?, rd_description = ? WHERE rd_id = ?',
      [raterAccountId, driverId, rating, description, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/driver-ratings/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const [result] = await pool.execute(
      'DELETE FROM rating_drivers WHERE rd_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.get('/api/experience-ratings', async (request, response, next) => {
  try {
    const raterEmail =
      ['manager', 'admin'].includes(request.auth.role)
        ? 'accounts.account_email'
        : 'NULL AS account_email';
    const [rows] = await pool.execute(
      `SELECT feedback.feedback_id, feedback.rater_account_id, feedback.rating, feedback.experience_type, feedback.feedback_description, accounts.first_name, accounts.last_name, ${raterEmail} FROM rating_experience AS feedback LEFT JOIN accounts ON accounts.account_id = feedback.rater_account_id ORDER BY feedback.feedback_id DESC`,
    );
    response.json(rows);
  } catch (error) {
    next(error);
  }
});

app.post('/api/experience-ratings', async (request, response, next) => {
  try {
    const { raterAccountId, rating, experienceType, description } = request.body || {};
    const types = ['experience', 'van unit', 'transaction', 'visit', 'development'];
    if (Number(raterAccountId) !== accountId(request) ||
        !Number.isInteger(Number(rating)) || Number(rating) < 1 || Number(rating) > 5 ||
        !types.includes(experienceType) ||
        (description != null && String(description).length > 255)) {
      return response.status(400).json({ error: 'Invalid experience rating.' });
    }
    const [result] = await pool.execute(
      'INSERT INTO rating_experience (rater_account_id, rating, experience_type, feedback_description) VALUES (?, ?, ?, ?)',
      [raterAccountId, rating, experienceType, description],
    );
    response.status(201).json({ id: Number(result.insertId) });
  } catch (error) {
    next(error);
  }
});

app.put('/api/experience-ratings/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const { raterAccountId, rating, experienceType, description } = request.body || {};
    const [result] = await pool.execute(
      'UPDATE rating_experience SET rater_account_id = ?, rating = ?, experience_type = ?, feedback_description = ? WHERE feedback_id = ?',
      [raterAccountId, rating, experienceType, description, Number(request.params.id)],
    );
    response.json({ updated: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.delete('/api/experience-ratings/:id', requireRole('manager', 'admin'), async (request, response, next) => {
  try {
    const [result] = await pool.execute(
      'DELETE FROM rating_experience WHERE feedback_id = ?',
      [Number(request.params.id)],
    );
    response.json({ deleted: result.affectedRows > 0 });
  } catch (error) {
    next(error);
  }
});

app.post('/api/notifications', async (request, response, next) => {
  if (!emailDeliveryConfigured()) {
    return response.status(503).json({ error: 'Email sender credentials are not configured on the server.' });
  }
  const { recipient, subject, body } = request.body || {};
  if (!validEmail(recipient) || typeof subject !== 'string' ||
      !subject.trim() || subject.length > 200 ||
      typeof body !== 'string' || !body.trim() || body.length > 30000) {
    return response.status(400).json({ error: 'Invalid notification payload.' });
  }
  try {
    const actor = await loadAccount(accountId(request));
    if (recipient.toLowerCase() !== actor?.email.toLowerCase() &&
        !['manager', 'admin'].includes(request.auth.role)) {
      return response.status(403).json({ error: 'You may only email your account or contact someone as management.' });
    }
    const transporter = createEmailTransporter();
    try {
      await sendEmail(transporter, {
        from: emailFrom,
        to: recipient,
        subject,
        text: body,
      }, 'Account notification');
    } catch (error) {
      return response.status(502).json({
        error: 'Email delivery failed. Please try again later.',
        diagnostic: emailDeliveryDiagnostic(error),
      });
    }
    response.json({ sent: true });
  } catch (error) {
    next(error);
  }
});

app.post('/api/rent-request-notifications', async (request, response, next) => {
  if (!emailDeliveryConfigured()) {
    return response.status(503).json({ error: 'Email sender credentials are not configured on the server.' });
  }
  const { recipients, requesterEmail, subject, body } = request.body || {};
  if (!Array.isArray(recipients) || !recipients.length ||
      !recipients.every(validEmail) || !validEmail(requesterEmail) ||
      typeof subject !== 'string' || subject.length > 200 ||
      typeof body !== 'string' || body.length > 30000) {
    return response.status(400).json({ error: 'Invalid notification payload.' });
  }
  try {
    const actor = await loadAccount(accountId(request));
    if (requesterEmail.toLowerCase() !== actor?.email.toLowerCase()) {
      return response.status(403).json({ error: 'The request sender does not match your account.' });
    }
    const [managementRows] = await pool.execute(
      "SELECT account_email FROM accounts WHERE account_type IN ('manager', 'admin') AND account_email IS NOT NULL",
    );
    const allowedRecipients = new Set([
      'jakelakeshore250@gmail.com',
      ...managementRows.map((row) => String(row.account_email).toLowerCase()),
    ]);
    if (!recipients.every((recipient) => allowedRecipients.has(recipient.toLowerCase()))) {
      return response.status(403).json({ error: 'Rental notifications may only be sent to management.' });
    }
    const transporter = createEmailTransporter();
    try {
      await sendEmail(transporter, {
        from: emailFrom,
        to: recipients.join(','),
        replyTo: requesterEmail,
        subject,
        text: body,
      }, 'Rental request notification');
    } catch (error) {
      return response.status(502).json({
        error: 'Email delivery failed. Please try again later.',
        diagnostic: emailDeliveryDiagnostic(error),
      });
    }
    response.json({ sent: true });
  } catch (error) {
    next(error);
  }
});

app.use((error, request, response, _next) => {
  console.error('API request failed:', error.code || error.name, error.message);
  const status = Number(error.status) || (error instanceof multer.MulterError ? 400 : 500);
  const diagnostic = String(error.code || error.name || 'INTERNAL_ERROR');
  const approvalConstraintError =
    request.path === '/api/rent-completed/decision' &&
    error.code === 'ER_CHECK_CONSTRAINT_VIOLATED';
  const violatedConstraint = approvalConstraintError
    ? String(error.sqlMessage || error.message || '').match(
        /check constraint\s+['"`]([^'"`]+)['"`]/i,
      )?.[1]
    : null;
  response.status(status).json({
    error: approvalConstraintError
      ? `Rental approval violated MySQL CHECK constraint "${violatedConstraint || 'unknown'}". Verify the constraint on the API's configured database.`
      : status >= 500
        ? 'The server could not complete this request.'
        : error.message,
    ...(status >= 500
      ? {
          diagnostic: /^[A-Z0-9_]{1,64}$/.test(diagnostic)
            ? diagnostic
            : 'INTERNAL_ERROR',
        }
      : {}),
  });
});

app.listen(port, '0.0.0.0', () => {
  console.log(`Van Rental API listening on port ${port}`);
});
