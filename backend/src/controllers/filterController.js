const { pool } = require('../database/pool');
const { getUserEntitlement } = require('../subscriptions/entitlementService');

async function listFilters(req, res, next) {
  try {
    const entitlement = await getUserEntitlement(req.user.id);
    const { rows } = await pool.query(
      `SELECT id, name, category, version, sha256_checksum, domain_count, is_premium, updated_at
       FROM filter_lists ORDER BY is_premium ASC, name ASC`
    );
    const lists = rows.map((row) => ({
      ...row,
      accessible: !row.is_premium || entitlement.is_premium
    }));
    return res.json({ filterLists: lists });
  } catch (err) {
    return next(err);
  }
}

async function listRules(req, res, next) {
  try {
    const { rows } = await pool.query(
      'SELECT id, domain, rule_type, created_at FROM custom_rules WHERE user_id = $1 ORDER BY created_at DESC',
      [req.user.id]
    );
    return res.json({ rules: rows });
  } catch (err) {
    return next(err);
  }
}

async function addRule(req, res, next) {
  try {
    const entitlement = await getUserEntitlement(req.user.id);
    if (!entitlement.is_premium) {
      return res.status(403).json({ error: 'Custom domain rules require a Premium plan' });
    }
    const { domain, ruleType } = req.body;
    const { rows } = await pool.query(
      `INSERT INTO custom_rules (user_id, domain, rule_type)
       VALUES ($1, $2, $3)
       ON CONFLICT (user_id, domain)
       DO UPDATE SET rule_type = EXCLUDED.rule_type
       RETURNING id, domain, rule_type, created_at`,
      [req.user.id, domain, ruleType]
    );
    return res.status(201).json({ rule: rows[0] });
  } catch (err) {
    return next(err);
  }
}

async function deleteRule(req, res, next) {
  try {
    const { rowCount } = await pool.query(
      'DELETE FROM custom_rules WHERE id = $1 AND user_id = $2',
      [req.params.id, req.user.id]
    );
    if (rowCount === 0) {
      return res.status(404).json({ error: 'Rule not found' });
    }
    return res.json({ deleted: true });
  } catch (err) {
    return next(err);
  }
}

module.exports = { listFilters, listRules, addRule, deleteRule };
