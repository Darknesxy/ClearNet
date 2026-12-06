const { pool } = require('../database/pool');
const { getUserEntitlement } = require('../subscriptions/entitlementService');
const { verifyAndPersistPurchase } = require('../subscriptions/playBillingService');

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

async function verifyPurchase(req, res, next) {
  try {
    const { productId, purchaseToken } = req.body;
    const result = await verifyAndPersistPurchase({
      userId: req.user.id,
      productId,
      purchaseToken
    });
    return res.json(result);
  } catch (err) {
    return next(err);
  }
}

module.exports = { listPlans, getStatus, verifyPurchase };
