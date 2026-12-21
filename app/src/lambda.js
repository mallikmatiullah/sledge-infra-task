'use strict';

const serverless = require('serverless-http');
const { createApp } = require('./app');
const { secretsConfigLoader, s3Presigner } = require('./aws');

const ttl = Number(process.env.URL_TTL_SECONDS || 300);

const app = createApp({
  getConfig: secretsConfigLoader(),
  presign: s3Presigner({ ttlSeconds: ttl }),
  urlTtlSeconds: ttl,
});

module.exports.handler = serverless(app);
