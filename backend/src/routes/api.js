const express = require('express');
const rateLimit = require('express-rate-limit');
const { requireAuth } = require('../middleware/auth');
const { validateBody } = require('../middleware/validate');
const {
  registerSchema,
  loginSchema,
  refreshSchema,
  verifyEmailSchema,
  forgotPasswordSchema,
  resetPasswordSchema,
  usageRecordSchema,
  customRuleSchema,
  settingsSchema,
  verifyPurchaseSchema
} = require('../validation/schemas');
const auth = require('../controllers/authController');
const sub = require('../controllers/subscriptionController');
const rtdn = require('../subscriptions/rtdnController');
const usage = require('../controllers/usageController');
const filter = require('../controllers/filterController');
const settings = require('../controllers/settingsController');

const router = express.Router();

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false
});

router.get('/health', (_req, res) => res.json({ status: 'ok' }));

// Auth & Account
router.post('/auth/register', authLimiter, validateBody(registerSchema), auth.register);
router.post('/auth/login', authLimiter, validateBody(loginSchema), auth.login);
router.post('/auth/refresh', authLimiter, validateBody(refreshSchema), auth.refresh);
router.post('/auth/verify-email', authLimiter, validateBody(verifyEmailSchema), auth.verifyEmail);
router.post('/auth/forgot-password', authLimiter, validateBody(forgotPasswordSchema), auth.forgotPassword);
router.post('/auth/reset-password', authLimiter, validateBody(resetPasswordSchema), auth.resetPassword);
router.get('/auth/me', requireAuth, auth.me);
router.delete('/auth/account', requireAuth, auth.deleteAccount);

// Plans & Subscriptions
router.get('/plans', sub.listPlans);
router.get('/subscriptions/status', requireAuth, sub.getStatus);
router.post('/subscriptions/verify', requireAuth, validateBody(verifyPurchaseSchema), sub.verifyPurchase);
router.post('/subscriptions/rtdn', rtdn.handleRtdn);

// Usage Accounting
router.get('/usage/today', requireAuth, usage.getToday);
router.post('/usage/record', requireAuth, validateBody(usageRecordSchema), usage.record);

// Filter Lists & Custom Rules
router.get('/filters', requireAuth, filter.listFilters);
router.get('/rules', requireAuth, filter.listRules);
router.post('/rules', requireAuth, validateBody(customRuleSchema), filter.addRule);
router.delete('/rules/:id', requireAuth, filter.deleteRule);

// Settings
router.get('/settings', requireAuth, settings.getSettings);
router.put('/settings', requireAuth, validateBody(settingsSchema), settings.updateSettings);

module.exports = router;
