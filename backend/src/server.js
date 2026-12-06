const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
const { env, assertRequiredEnv } = require('./config/env');
const apiRoutes = require('./routes/api');
const { errorHandler } = require('./middleware/errorHandler');

assertRequiredEnv();

const app = express();

app.use(helmet());
app.use(cors({ origin: env.corsOrigin }));
app.use(express.json({ limit: '100kb' }));
app.use(
  rateLimit({
    windowMs: 60 * 1000,
    max: 120,
    standardHeaders: true,
    legacyHeaders: false
  })
);

app.use('/api/v1', apiRoutes);
app.use(errorHandler);

if (require.main === module) {
  app.listen(env.port, () => {
    console.log(`AdShield backend listening on port ${env.port}`);
  });
}

module.exports = app;
