const { pool } = require('../database/pool');
const { getUserEntitlement } = require('../subscriptions/entitlementService');

async function listPlans(_req, res, next) {
  try {
    const { rows } = await pool.query(
      `SELECT id, name, billing_period, price_minor_units, currency, daily_advanced_ops_limit, features_json
       FROM plans WHERE is_active = TRUE ORDER BY daily_advanced_ops_limit ASC`
    );
    return res.json({ plans: rows });
  } catch (err) {
    return next(err);
  }
}

async function getStatus(req, res, next) {
  try {
    const entitlement = await getUserEntitlement(req.user.id);
    return res.json({ entitlement });
  } catch (err) {
    return next(err);
  }
}

async function verifyPurchase(_req, res) {
  return res.status(501).json({
    error: 'Google Play Billing server-side verification is scheduled for Phase 4.'
  });
}

module.exports = { listPlans, getStatus, verifyPurchase };
