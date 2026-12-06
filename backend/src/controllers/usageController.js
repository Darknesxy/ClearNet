const { getTodayUsage, recordAdvancedUsage } = require('../usage/usageService');

async function getToday(req, res, next) {
  try {
    const usage = await getTodayUsage(req.user.id);
    return res.json(usage);
  } catch (err) {
    return next(err);
  }
}

async function record(req, res, next) {
  try {
    const result = await recordAdvancedUsage(req.user.id, req.body.operationsDelta);
    return res.json(result);
  } catch (err) {
    return next(err);
  }
}

module.exports = { getToday, record };
