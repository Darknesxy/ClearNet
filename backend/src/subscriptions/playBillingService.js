const { google } = require('googleapis');
const { withTransaction } = require('../database/pool');
const { sha256, encryptToken } = require('./tokenCrypto');

const PACKAGE_NAME = process.env.ANDROID_PACKAGE_NAME || 'com.clearnet.adshield';

const PRODUCT_TO_PLAN = {
  adshield_premium_monthly: 'premium_monthly',
  adshield_premium_yearly: 'premium_yearly'
};

function getAndroidPublisherClient() {
  const credentialsJson = process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON;
  const authOptions = {
    scopes: ['https://www.googleapis.com/auth/androidpublisher']
  };
  if (credentialsJson) {
    authOptions.credentials = JSON.parse(credentialsJson);
  }
  const auth = new google.auth.GoogleAuth(authOptions);
  return google.androidpublisher({ version: 'v3', auth });
}

function mapGoogleSubscriptionState(googleState, expiryTimeIso, now = new Date()) {
  const expiry = expiryTimeIso ? new Date(expiryTimeIso) : null;
  const isNotExpired = expiry !== null && expiry.getTime() > now.getTime();

  switch (googleState) {
    case 'SUBSCRIPTION_STATE_ACTIVE':
      return { status: isNotExpired ? 'active' : 'expired', isPremium: isNotExpired };
    case 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD':
      return { status: 'grace_period', isPremium: true };
    case 'SUBSCRIPTION_STATE_ON_HOLD':
      return { status: 'on_hold', isPremium: false };
    case 'SUBSCRIPTION_STATE_PAUSED':
      return { status: 'paused', isPremium: false };
    case 'SUBSCRIPTION_STATE_PENDING':
      return { status: 'pending', isPremium: false };
    case 'SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED':
      return { status: 'expired', isPremium: false };
    case 'SUBSCRIPTION_STATE_CANCELED':
      return { status: isNotExpired ? 'cancelled' : 'expired', isPremium: isNotExpired };
    case 'SUBSCRIPTION_STATE_EXPIRED':
      return { status: 'expired', isPremium: false };
    case 'SUBSCRIPTION_STATE_REVOKED':
      return { status: 'revoked', isPremium: false };
    case 'SUBSCRIPTION_STATE_UNSPECIFIED':
    default:
      return { status: 'expired', isPremium: false };
  }
}

function extractMatchingLineItem(subData, productId) {
  const items = Array.isArray(subData?.lineItems) ? subData.lineItems : [];
  if (items.length === 0) return null;
  if (productId) {
    const exact = items.find((item) => item.productId === productId);
    if (exact) return exact;
  }
  return items[0];
}

async function acknowledgeWithRetry(publisher, productId, purchaseToken, maxAttempts = 3) {
  let lastErr;
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      await publisher.purchases.subscriptions.acknowledge({
        packageName: PACKAGE_NAME,
        subscriptionId: productId,
        token: purchaseToken
      });
      return true;
    } catch (err) {
      lastErr = err;
    }
  }
  throw lastErr;
}

async function verifyAndPersistPurchase({
  userId,
  productId,
  purchaseToken,
  publisher = getAndroidPublisherClient(),
  now = new Date()
}) {
  const response = await publisher.purchases.subscriptionsv2.get({
    packageName: PACKAGE_NAME,
    token: purchaseToken
  });
  const subData = response.data;

  // Verify obfuscated account binding if present
  const expectedAccountId = sha256(userId);
  const obfuscatedId = subData?.externalAccountIdentifiers?.obfuscatedExternalAccountId;
  if (obfuscatedId && obfuscatedId !== expectedAccountId) {
    const err = new Error('Purchase account mismatch');
    err.statusCode = 403;
    throw err;
  }

  const lineItem = extractMatchingLineItem(subData, productId);
  const resolvedProductId = lineItem?.productId || productId;
  const planId = PRODUCT_TO_PLAN[resolvedProductId] || 'premium_monthly';
  const expiryTime = lineItem?.expiryTime || null;
  const autoRenewing = Boolean(lineItem?.autoRenewingPlan?.autoRenewEnabled);
  const { status, isPremium } = mapGoogleSubscriptionState(
    subData.subscriptionState,
    expiryTime,
    now
  );

  const tokenHash = sha256(purchaseToken);
  const linkedHash = subData.linkedPurchaseToken ? sha256(subData.linkedPurchaseToken) : null;

  const saved = await withTransaction(async (client) => {
    // Prevent token replay across different user accounts
    const existing = await client.query(
      'SELECT user_id, acknowledged_at FROM subscriptions WHERE purchase_token_hash = $1',
      [tokenHash]
    );
    if (existing.rows.length > 0 && existing.rows[0].user_id !== userId) {
      const err = new Error('Purchase token already bound to another account');
      err.statusCode = 409;
      throw err;
    }

    // Expire linked prior subscription (upgrade/downgrade/resubscribe)
    if (linkedHash) {
      await client.query(
        `UPDATE subscriptions
         SET status = 'expired', auto_renewing = FALSE, updated_at = NOW()
         WHERE purchase_token_hash = $1 AND user_id = $2`,
        [linkedHash, userId]
      );
    }

    const encrypted = encryptToken(purchaseToken);
    const { rows } = await client.query(
      `INSERT INTO subscriptions (
         user_id, plan_id, purchase_token_hash, purchase_token_encrypted,
         linked_token_hash, product_id, status, expires_at, auto_renewing
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       ON CONFLICT (purchase_token_hash)
       DO UPDATE SET
         plan_id = EXCLUDED.plan_id,
         status = EXCLUDED.status,
         expires_at = EXCLUDED.expires_at,
         auto_renewing = EXCLUDED.auto_renewing,
         updated_at = NOW()
       RETURNING plan_id, status, expires_at, auto_renewing, acknowledged_at`,
      [userId, planId, tokenHash, encrypted, linkedHash, resolvedProductId, status, expiryTime, autoRenewing]
    );

    return rows[0];
  });

  let acknowledged = Boolean(saved.acknowledged_at);
  if (
    !acknowledged &&
    subData.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING' &&
    (status === 'active' || status === 'grace_period')
  ) {
    await acknowledgeWithRetry(publisher, resolvedProductId, purchaseToken);
    acknowledged = true;
    await withTransaction(async (client) => {
      await client.query(
        'UPDATE subscriptions SET acknowledged_at = NOW() WHERE purchase_token_hash = $1',
        [tokenHash]
      );
    });
  }

  return {
    entitlement: {
      plan_id: saved.plan_id,
      status: saved.status,
      expires_at: saved.expires_at,
      auto_renewing: saved.auto_renewing,
      is_premium: isPremium
    },
    acknowledged
  };
}

module.exports = {
  mapGoogleSubscriptionState,
  extractMatchingLineItem,
  acknowledgeWithRetry,
  verifyAndPersistPurchase,
  PRODUCT_TO_PLAN
};
