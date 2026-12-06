const { pool } = require('../database/pool');

const ENTITLED_STATUSES = new Set(['active', 'grace_period']);

async function getUserEntitlement(userId, client = pool) {
  const { rows } = await client.query(
    `SELECT s.plan_id, s.status, s.expires_at, s.auto_renewing,
            p.name AS plan_name, p.billing_period, p.daily_advanced_ops_limit, p.features_json
     FROM subscriptions s
     JOIN plans p ON p.id = s.plan_id
     WHERE s.user_id = $1
     ORDER BY s.updated_at DESC
     LIMIT 1`,
    [userId]
  );

  if (rows.length === 0 || !ENTITLED_STATUSES.has(rows[0].status)) {
    const freePlan = await client.query(
      `SELECT id AS plan_id, name AS plan_name, billing_period, daily_advanced_ops_limit, features_json
       FROM plans WHERE id = 'free'`
    );
    const plan = freePlan.rows[0] || {
      plan_id: 'free',
      plan_name: 'Free Plan',
      billing_period: 'free',
      daily_advanced_ops_limit: 100,
      features_json: []
    };
    return {
      ...plan,
      status: rows[0]?.status || 'active',
      expires_at: rows[0]?.expires_at || null,
      auto_renewing: false,
      is_premium: false
    };
  }

  const row = rows[0];
  return {
    ...row,
    is_premium: row.plan_id !== 'free'
  };
}

module.exports = { getUserEntitlement, ENTITLED_STATUSES };
