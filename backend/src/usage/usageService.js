const { withTransaction, pool } = require('../database/pool');
const { getUserEntitlement } = require('../subscriptions/entitlementService');

async function getTodayUsage(userId) {
  const entitlement = await getUserEntitlement(userId);
  const { rows } = await pool.query(
    `SELECT advanced_ops_count FROM usage_records
     WHERE user_id = $1 AND usage_date = CURRENT_DATE`,
    [userId]
  );
  const used = rows[0]?.advanced_ops_count || 0;
  const limit = entitlement.daily_advanced_ops_limit;

  return {
    used,
    limit,
    remaining: Math.max(0, limit - used),
    basicProtectionActive: true
  };
}

async function recordAdvancedUsage(userId, delta) {
  return withTransaction(async (client) => {
    const entitlement = await getUserEntitlement(userId, client);
    const limit = entitlement.daily_advanced_ops_limit;

    const { rows } = await client.query(
      `INSERT INTO usage_records (user_id, usage_date, advanced_ops_count)
       VALUES ($1, CURRENT_DATE, $2)
       ON CONFLICT (user_id, usage_date)
       DO UPDATE SET
         advanced_ops_count = LEAST(usage_records.advanced_ops_count + EXCLUDED.advanced_ops_count, $3),
         updated_at = NOW()
       RETURNING advanced_ops_count`,
      [userId, Math.min(delta, limit), limit]
    );

    const used = rows[0].advanced_ops_count;
    return {
      used,
      limit,
      remaining: Math.max(0, limit - used),
      allowanceExhausted: used >= limit,
      basicProtectionActive: true
    };
  });
}

module.exports = { getTodayUsage, recordAdvancedUsage };
