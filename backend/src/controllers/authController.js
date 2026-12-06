const crypto = require('node:crypto');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { env } = require('../config/env');
const { pool, withTransaction } = require('../database/pool');
const { getUserEntitlement } = require('../subscriptions/entitlementService');

function sha256(value) {
  return crypto.createHash('sha256').update(value).digest('hex');
}

function signAccessToken(user) {
  return jwt.sign({ sub: user.id, email: user.email }, env.jwtAccessSecret, {
    expiresIn: env.jwtAccessExpiresIn
  });
}

async function issueRefreshToken(userId, client = pool) {
  const rawToken = crypto.randomBytes(48).toString('hex');
  const expiresAt = new Date(Date.now() + env.jwtRefreshExpiresDays * 86400 * 1000);
  await client.query(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, $3)`,
    [userId, sha256(rawToken), expiresAt]
  );
  return rawToken;
}

async function register(req, res, next) {
  try {
    const { email, password, displayName } = req.body;
    const passwordHash = await bcrypt.hash(password, 12);
    const verifyToken = crypto.randomBytes(32).toString('hex');

    const result = await withTransaction(async (client) => {
      const existing = await client.query('SELECT id FROM users WHERE email = $1', [email]);
      if (existing.rows.length > 0) {
        const err = new Error('Email already registered');
        err.statusCode = 409;
        throw err;
      }

      const userRes = await client.query(
        `INSERT INTO users (email, password_hash, display_name)
         VALUES ($1, $2, $3)
         RETURNING id, email, display_name, email_verified, created_at`,
        [email, passwordHash, displayName]
      );
      const user = userRes.rows[0];

      await client.query(
        `INSERT INTO subscriptions (user_id, plan_id, status) VALUES ($1, 'free', 'active')`,
        [user.id]
      );
      await client.query(`INSERT INTO user_settings (user_id) VALUES ($1)`, [user.id]);
      await client.query(
        `INSERT INTO email_verifications (user_id, token_hash, expires_at)
         VALUES ($1, $2, NOW() + INTERVAL '24 hours')`,
        [user.id, sha256(verifyToken)]
      );

      const refreshToken = await issueRefreshToken(user.id, client);
      return { user, refreshToken };
    });

    const accessToken = signAccessToken(result.user);
    return res.status(201).json({
      user: result.user,
      accessToken,
      refreshToken: result.refreshToken
    });
  } catch (err) {
    return next(err);
  }
}

async function login(req, res, next) {
  try {
    const { email, password } = req.body;
    const { rows } = await pool.query(
      'SELECT id, email, password_hash, display_name, email_verified FROM users WHERE email = $1',
      [email]
    );
    if (rows.length === 0) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }
    const user = rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }

    const accessToken = signAccessToken(user);
    const refreshToken = await issueRefreshToken(user.id);
    return res.json({
      user: {
        id: user.id,
        email: user.email,
        display_name: user.display_name,
        email_verified: user.email_verified
      },
      accessToken,
      refreshToken
    });
  } catch (err) {
    return next(err);
  }
}

async function refresh(req, res, next) {
  try {
    const { refreshToken } = req.body;
    const tokenHash = sha256(refreshToken);

    const result = await withTransaction(async (client) => {
      const { rows } = await client.query(
        `SELECT rt.id, rt.user_id, u.email
         FROM refresh_tokens rt
         JOIN users u ON u.id = rt.user_id
         WHERE rt.token_hash = $1 AND rt.revoked_at IS NULL AND rt.expires_at > NOW()`,
        [tokenHash]
      );
      if (rows.length === 0) {
        const err = new Error('Invalid or expired refresh token');
        err.statusCode = 401;
        throw err;
      }
      await client.query('UPDATE refresh_tokens SET revoked_at = NOW() WHERE id = $1', [rows[0].id]);
      const newRefresh = await issueRefreshToken(rows[0].user_id, client);
      const accessToken = signAccessToken({ id: rows[0].user_id, email: rows[0].email });
      return { accessToken, refreshToken: newRefresh };
    });

    return res.json(result);
  } catch (err) {
    return next(err);
  }
}

async function verifyEmail(req, res, next) {
  try {
    const tokenHash = sha256(req.body.token);
    await withTransaction(async (client) => {
      const { rows } = await client.query(
        `SELECT id, user_id FROM email_verifications
         WHERE token_hash = $1 AND used_at IS NULL AND expires_at > NOW()`,
        [tokenHash]
      );
      if (rows.length === 0) {
        const err = new Error('Invalid or expired verification token');
        err.statusCode = 400;
        throw err;
      }
      await client.query('UPDATE email_verifications SET used_at = NOW() WHERE id = $1', [rows[0].id]);
      await client.query('UPDATE users SET email_verified = TRUE, updated_at = NOW() WHERE id = $1', [
        rows[0].user_id
      ]);
    });
    return res.json({ verified: true });
  } catch (err) {
    return next(err);
  }
}

async function forgotPassword(req, res, next) {
  try {
    const { email } = req.body;
    const { rows } = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (rows.length > 0) {
      const rawToken = crypto.randomBytes(32).toString('hex');
      await pool.query(
        `INSERT INTO password_resets (user_id, token_hash, expires_at)
         VALUES ($1, $2, NOW() + INTERVAL '1 hour')`,
        [rows[0].id, sha256(rawToken)]
      );
    }
    return res.json({ message: 'If the email exists, a reset link has been issued.' });
  } catch (err) {
    return next(err);
  }
}

async function resetPassword(req, res, next) {
  try {
    const { token, newPassword } = req.body;
    const tokenHash = sha256(token);
    const passwordHash = await bcrypt.hash(newPassword, 12);

    await withTransaction(async (client) => {
      const { rows } = await client.query(
        `SELECT id, user_id FROM password_resets
         WHERE token_hash = $1 AND used_at IS NULL AND expires_at > NOW()`,
        [tokenHash]
      );
      if (rows.length === 0) {
        const err = new Error('Invalid or expired reset token');
        err.statusCode = 400;
        throw err;
      }
      await client.query('UPDATE password_resets SET used_at = NOW() WHERE id = $1', [rows[0].id]);
      await client.query('UPDATE users SET password_hash = $1, updated_at = NOW() WHERE id = $2', [
        passwordHash,
        rows[0].user_id
      ]);
      await client.query('UPDATE refresh_tokens SET revoked_at = NOW() WHERE user_id = $1', [
        rows[0].user_id
      ]);
    });

    return res.json({ reset: true });
  } catch (err) {
    return next(err);
  }
}

async function me(req, res, next) {
  try {
    const { rows } = await pool.query(
      'SELECT id, email, display_name, email_verified, created_at FROM users WHERE id = $1',
      [req.user.id]
    );
    if (rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }
    const entitlement = await getUserEntitlement(req.user.id);
    return res.json({ user: rows[0], entitlement });
  } catch (err) {
    return next(err);
  }
}

async function deleteAccount(req, res, next) {
  try {
    await pool.query('DELETE FROM users WHERE id = $1', [req.user.id]);
    return res.json({ deleted: true });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  register,
  login,
  refresh,
  verifyEmail,
  forgotPassword,
  resetPassword,
  me,
  deleteAccount
};
