const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const env = require('./utils/env');
const routes = require('./routes');
const { apiRateLimiter } = require('./middleware/rateLimiter');
const { UPLOADS_ROOT } = require('./middleware/upload');
const { notFoundHandler, errorHandler } = require('./middleware/errorHandler');

const app = express();
app.disable('x-powered-by');
// Trust the first reverse proxy hop (e.g. Railway) so express-rate-limit sees real client IPs
app.set('trust proxy', 1);

app.use(
  helmet({
    crossOriginResourcePolicy: { policy: 'cross-origin' },
  })
);
app.use(
  cors({
    origin: env.corsOrigin === '*' ? true : env.corsOrigin.split(',').map((s) => s.trim()),
    credentials: true,
  })
);
app.use(apiRateLimiter);
app.use(morgan(env.nodeEnv === 'production' ? 'combined' : 'dev'));
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true }));

app.use(
  '/uploads',
  express.static(UPLOADS_ROOT, {
    maxAge: '1d',
  })
);

app.use('/', routes);

app.use(notFoundHandler);
app.use(errorHandler);

module.exports = app;
