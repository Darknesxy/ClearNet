const { OAuth2Client } = require('google-auth-library');
const { withTransaction } = require('../database/pool');
const { sha256 } = require('./tokenCrypto');
const { verifyAndPersistPurchase } = require('./playBillingService');

const oauthClient = new OAuth2Client();

async function verifyPubSubOidc(authHeader) {
  const expectedAudience = process.env.RTDN_AUDIENCE;
  const expectedEmail = process.env.RTDN_SERVICE_ACCOUNT_EMAIL;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    const err = new Error('Missing OIDC bearer token');
    err.statusCode = 401;
    throw err;
  }
  const idToken = authHeader.slice(7).trim();
  const ticket = await oauthClient.verifyIdToken({
    idToken,
    audience: expectedAudience
  });
  const payload = ticket.getPayload();
  if (!payload || (expectedEmail && payload.email !== expectedEmail)) {
    const err = new Error('Unauthorized RTDN sender');
    err.statusCode = 403;
    throw err;
  }
  return payload;
}

async function handleRtdn(req, res, next) {
  try {
    if (process.env.NODE_ENV === 'production' || process.env.RTDN_AUDIENCE) {
      await verifyPubSubOidc(req.headers.authorization);
    }

    const message = req.body?.message;
    const messageId = message?.messageId;
    if (!messageId || !message?.data) {
      return res.status(400).json({ error: 'Invalid Pub/Sub message' });
    }

    const isDuplicate = await withTransaction(async (client) => {
      const { rowCount } = await client.query(
        'INSERT INTO processed_rtdn_messages (message_id) VALUES ($1) ON CONFLICT DO NOTHING',
        [messageId]
      );
      return rowCount === 0;
    });

    if (isDuplicate) {
      return res.status(200).json({ status: 'duplicate_ignored' });
    }

    const decoded = JSON.parse(Buffer.from(message.data, 'base64').toString('utf8'));
    const subNotification = decoded?.subscriptionNotification;
    if (!subNotification?.purchaseToken) {
      return res.status(200).json({ status: 'ignored_non_subscription' });
    }

    const tokenHash = sha256(subNotification.purchaseToken);
    const existing = await withTransaction(async (client) => {
      const { rows } = await client.query(
        'SELECT user_id FROM subscriptions WHERE purchase_token_hash = $1',
        [tokenHash]
      );
      return rows[0] || null;
    });

    if (!existing) {
      return res.status(200).json({ status: 'unknown_token_ignored' });
    }

    await verifyAndPersistPurchase({
      userId: existing.user_id,
      productId: subNotification.subscriptionId,
      purchaseToken: subNotification.purchaseToken
    });

    return res.status(200).json({ status: 'processed' });
  } catch (err) {
    return next(err);
  }
}

module.exports = { handleRtdn, verifyPubSubOidc };
