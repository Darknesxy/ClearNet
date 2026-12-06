const { pool } = require('../database/pool');

async function getSettings(req, res, next) {
  try {
    const { rows } = await pool.query(
      'SELECT theme_mode, dns_upstream, auto_start, updated_at FROM user_settings WHERE user_id = $1',
      [req.user.id]
    );
    return res.json({ settings: rows[0] || null });
  } catch (err) {
    return next(err);
  }
}

async function updateSettings(req, res, next) {
  try {
    const { themeMode, dnsUpstream, autoStart } = req.body;
    const { rows } = await pool.query(
      `UPDATE user_settings
       SET theme_mode = COALESCE($2, theme_mode),
           dns_upstream = COALESCE($3, dns_upstream),
           auto_start = COALESCE($4, auto_start),
           updated_at = NOW()
       WHERE user_id = $1
       RETURNING theme_mode, dns_upstream, auto_start, updated_at`,
      [req.user.id, themeMode ?? null, dnsUpstream ?? null, autoStart ?? null]
    );
    return res.json({ settings: rows[0] });
  } catch (err) {
    return next(err);
  }
}

module.exports = { getSettings, updateSettings };
