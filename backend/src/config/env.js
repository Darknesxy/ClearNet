require('dotenv').config();

const env = {
  port: parseInt(process.env.PORT || '3000', 10),
  nodeEnv: process.env.NODE_ENV || 'development',
  databaseUrl: process.env.DATABASE_URL || '',
  jwtAccessSecret: process.env.JWT_ACCESS_SECRET || '',
  jwtRefreshSecret: process.env.JWT_REFRESH_SECRET || '',
  jwtAccessExpiresIn: process.env.JWT_ACCESS_EXPIRES_IN || '15m',
  jwtRefreshExpiresDays: parseInt(process.env.JWT_REFRESH_EXPIRES_DAYS || '30', 10),
  corsOrigin: process.env.CORS_ORIGIN || '*'
};

function assertRequiredEnv() {
  if (env.nodeEnv === 'production') {
    const required = ['databaseUrl', 'jwtAccessSecret', 'jwtRefreshSecret'];
    for (const key of required) {
      if (!env[key]) {
        throw new Error(`Missing required environment variable for ${key}`);
      }
    }
  }
}

module.exports = { env, assertRequiredEnv };
