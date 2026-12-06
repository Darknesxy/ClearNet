const test = require('node:test');
const assert = require('node:assert/strict');
const {
  normalizeDomain,
  customRuleSchema,
  usageRecordSchema
} = require('../src/validation/schemas');
const { ENTITLED_STATUSES } = require('../src/subscriptions/entitlementService');

test('normalizeDomain normalizes standard and trailing-dot domains', () => {
  assert.equal(normalizeDomain('  Ads.Example.COM. '), 'ads.example.com');
});

test('normalizeDomain converts internationalized domain names (IDN) to punycode', () => {
  assert.equal(normalizeDomain('bücher.example'), 'xn--bcher-kva.example');
});

test('normalizeDomain rejects invalid domains', () => {
  assert.equal(normalizeDomain('not a domain'), '');
  assert.equal(normalizeDomain('localhost'), '');
});

test('customRuleSchema validates and normalizes rule payloads', () => {
  const parsed = customRuleSchema.parse({ domain: 'TRACKER.IO', ruleType: 'block' });
  assert.deepEqual(parsed, { domain: 'tracker.io', ruleType: 'block' });
});

test('usageRecordSchema enforces positive bounded deltas', () => {
  assert.equal(usageRecordSchema.safeParse({ operationsDelta: 0 }).success, false);
  assert.equal(usageRecordSchema.safeParse({ operationsDelta: 501 }).success, false);
  assert.equal(usageRecordSchema.safeParse({ operationsDelta: 25 }).success, true);
});

test('ENTITLED_STATUSES only grants entitlement for active and grace_period', () => {
  assert.equal(ENTITLED_STATUSES.has('active'), true);
  assert.equal(ENTITLED_STATUSES.has('grace_period'), true);
  assert.equal(ENTITLED_STATUSES.has('expired'), false);
  assert.equal(ENTITLED_STATUSES.has('revoked'), false);
});
