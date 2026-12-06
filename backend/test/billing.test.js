const test = require('node:test');
const assert = require('node:assert/strict');
const {
  mapGoogleSubscriptionState,
  extractMatchingLineItem,
  acknowledgeWithRetry
} = require('../src/subscriptions/playBillingService');
const { encryptToken, decryptToken } = require('../src/subscriptions/tokenCrypto');

const now = new Date('2026-12-07T00:00:00Z');
const future = '2027-01-07T00:00:00Z';
const past = '2026-11-07T00:00:00Z';

test('mapGoogleSubscriptionState handles all subscription states accurately', () => {
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_ACTIVE', future, now), {
    status: 'active',
    isPremium: true
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_ACTIVE', past, now), {
    status: 'expired',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_PENDING', future, now), {
    status: 'pending',
    isPremium: false
  });
  assert.deepEqual(
    mapGoogleSubscriptionState('SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED', future, now),
    { status: 'expired', isPremium: false }
  );
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_IN_GRACE_PERIOD', future, now), {
    status: 'grace_period',
    isPremium: true
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_ON_HOLD', future, now), {
    status: 'on_hold',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_PAUSED', future, now), {
    status: 'paused',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_CANCELED', future, now), {
    status: 'cancelled',
    isPremium: true
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_CANCELED', past, now), {
    status: 'expired',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_EXPIRED', past, now), {
    status: 'expired',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_REVOKED', future, now), {
    status: 'revoked',
    isPremium: false
  });
  assert.deepEqual(mapGoogleSubscriptionState('SUBSCRIPTION_STATE_UNSPECIFIED', future, now), {
    status: 'expired',
    isPremium: false
  });
});

test('extractMatchingLineItem selects matching productId from multiple lineItems', () => {
  const subData = {
    lineItems: [
      { productId: 'adshield_premium_monthly', expiryTime: past },
      { productId: 'adshield_premium_yearly', expiryTime: future }
    ]
  };
  const item = extractMatchingLineItem(subData, 'adshield_premium_yearly');
  assert.equal(item.productId, 'adshield_premium_yearly');
  assert.equal(item.expiryTime, future);
});

test('acknowledgeWithRetry retries transient failures and succeeds', async () => {
  let attempts = 0;
  const mockPublisher = {
    purchases: {
      subscriptions: {
        acknowledge: async () => {
          attempts++;
          if (attempts < 2) throw new Error('Transient 503');
        }
      }
    }
  };
  const ok = await acknowledgeWithRetry(mockPublisher, 'adshield_premium_monthly', 'tok_123', 3);
  assert.equal(ok, true);
  assert.equal(attempts, 2);
});

test('encryptToken and decryptToken round-trip AES-256-GCM securely', () => {
  process.env.TOKEN_ENCRYPTION_KEY = 'test_encryption_key_for_unit_tests';
  const raw = 'opaque_google_play_purchase_token_xyz';
  const encrypted = encryptToken(raw);
  assert.ok(encrypted);
  assert.notEqual(encrypted, raw);
  assert.equal(decryptToken(encrypted), raw);
});
