'use strict';

const express = require('express');

// Object keys are restricted to a safe charset and live under a fixed prefix,
// matching the prefixes the app's IAM role is allowed to touch.
const KEY_PATTERN = /^[A-Za-z0-9][A-Za-z0-9._-]{0,200}$/;

/**
 * Build the Express app. AWS access is injected so the app can be tested
 * without credentials or network access.
 *
 * @param {object} deps
 * @param {() => Promise<{apiKey: string}>} deps.getConfig   loads secrets (Secrets Manager in prod)
 * @param {(op: 'get'|'put', key: string) => Promise<string>} deps.presign  returns a presigned URL
 * @param {number} [deps.urlTtlSeconds]
 */
function createApp({ getConfig, presign, urlTtlSeconds = 300 }) {
  const app = express();
  app.disable('x-powered-by');

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  // Simple API-key auth; the key comes from Secrets Manager, never from env files.
  const requireApiKey = async (req, res, next) => {
    try {
      const { apiKey } = await getConfig();
      const provided = req.get('x-api-key');
      if (!provided || !timingSafeEqual(provided, apiKey)) {
        return res.status(401).json({ error: 'unauthorized' });
      }
      return next();
    } catch (err) {
      return next(err);
    }
  };

  const validateKey = (req, res, next) => {
    if (!KEY_PATTERN.test(req.params.key)) {
      return res.status(400).json({ error: 'invalid file key' });
    }
    return next();
  };

  // Download: returns a short-lived presigned GET URL for files/<key>.
  app.get('/files/:key/download-url', requireApiKey, validateKey, async (req, res, next) => {
    try {
      const url = await presign('get', `files/${req.params.key}`);
      res.json({ url, expiresIn: urlTtlSeconds });
    } catch (err) {
      next(err);
    }
  });

  // Upload: returns a short-lived presigned PUT URL for uploads/<key>.
  app.post('/files/:key/upload-url', requireApiKey, validateKey, async (req, res, next) => {
    try {
      const url = await presign('put', `uploads/${req.params.key}`);
      res.json({ url, expiresIn: urlTtlSeconds });
    } catch (err) {
      next(err);
    }
  });

  app.use((_req, res) => res.status(404).json({ error: 'not found' }));

  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    console.error(JSON.stringify({ level: 'error', message: err.message, name: err.name }));
    res.status(500).json({ error: 'internal error' });
  });

  return app;
}

function timingSafeEqual(a, b) {
  const crypto = require('node:crypto');
  const ab = Buffer.from(String(a));
  const bb = Buffer.from(String(b));
  if (ab.length !== bb.length) return false;
  return crypto.timingSafeEqual(ab, bb);
}

module.exports = { createApp };
