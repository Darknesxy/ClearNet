const { z } = require('zod');
const { domainToASCII } = require('node:url');

function normalizeDomain(raw) {
  if (typeof raw !== 'string') return '';
  const trimmed = raw.trim().toLowerCase().replace(/\.+$/, '');
  if (!trimmed || trimmed.length > 253) return '';
  const ascii = domainToASCII(trimmed);
  if (!ascii || ascii.length > 253) return '';
  const domainRegex = /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/;
  return domainRegex.test(ascii) ? ascii : '';
}

const registerSchema = z.object({
  email: z.string().email().max(254).transform((v) => v.trim().toLowerCase()),
  password: z.string().min(8).max(128),
  displayName: z.string().trim().min(1).max(80).optional().default('')
});

const loginSchema = z.object({
  email: z.string().email().max(254).transform((v) => v.trim().toLowerCase()),
  password: z.string().min(1).max(128)
});

const refreshSchema = z.object({
  refreshToken: z.string().min(20).max(512)
});

const verifyEmailSchema = z.object({
  token: z.string().min(16).max(256)
});

const forgotPasswordSchema = z.object({
  email: z.string().email().max(254).transform((v) => v.trim().toLowerCase())
});

const resetPasswordSchema = z.object({
  token: z.string().min(16).max(256),
  newPassword: z.string().min(8).max(128)
});

const usageRecordSchema = z.object({
  operationsDelta: z.number().int().min(1).max(500)
});

const customRuleSchema = z.object({
  domain: z.string().min(1).max(253).transform((val, ctx) => {
    const normalized = normalizeDomain(val);
    if (!normalized) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'Invalid domain name'
      });
      return z.NEVER;
    }
    return normalized;
  }),
  ruleType: z.enum(['allow', 'block'])
});

const settingsSchema = z.object({
  themeMode: z.enum(['dark', 'light', 'system']).optional(),
  dnsUpstream: z.enum(['1.1.1.1', '8.8.8.8', '9.9.9.9']).optional(),
  autoStart: z.boolean().optional()
});

const verifyPurchaseSchema = z.object({
  productId: z.string().min(1).max(128),
  purchaseToken: z.string().min(10).max(1024)
});

module.exports = {
  normalizeDomain,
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
};
