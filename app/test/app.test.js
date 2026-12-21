'use strict';

const { test, describe } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const { createApp } = require('../src/app');

const API_KEY = 'test-key-not-a-secret';

function build(overrides = {}) {
  const calls = [];
  const app = createApp({
    getConfig: async () => ({ apiKey: API_KEY }),
    presign: async (op, key) => {
      calls.push({ op, key });
      return `https://example-bucket.s3.amazonaws.com/${key}?X-Amz-Signature=fake`;
    },
    ...overrides,
  });
  return { app, calls };
}

describe('health', () => {
  test('GET /health returns ok without auth', async () => {
    const { app } = build();
    const res = await request(app).get('/health');
    assert.equal(res.status, 200);
    assert.deepEqual(res.body, { status: 'ok' });
    assert.equal(res.headers['x-powered-by'], undefined);
  });
});

describe('presigned URLs', () => {
  test('rejects requests without a valid API key', async () => {
    const { app, calls } = build();
    const missing = await request(app).get('/files/report.pdf/download-url');
    const wrong = await request(app).get('/files/report.pdf/download-url').set('x-api-key', 'nope');
    assert.equal(missing.status, 401);
    assert.equal(wrong.status, 401);
    assert.equal(calls.length, 0);
  });

  test('returns a presigned GET URL scoped to the files/ prefix', async () => {
    const { app, calls } = build();
    const res = await request(app).get('/files/report.pdf/download-url').set('x-api-key', API_KEY);
    assert.equal(res.status, 200);
    assert.match(res.body.url, /files\/report\.pdf/);
    assert.equal(res.body.expiresIn, 300);
    assert.deepEqual(calls, [{ op: 'get', key: 'files/report.pdf' }]);
  });

  test('returns a presigned PUT URL scoped to the uploads/ prefix', async () => {
    const { app, calls } = build();
    const res = await request(app).post('/files/new.csv/upload-url').set('x-api-key', API_KEY);
    assert.equal(res.status, 200);
    assert.deepEqual(calls, [{ op: 'put', key: 'uploads/new.csv' }]);
  });

  test('rejects keys that try to escape the prefix', async () => {
    const { app, calls } = build();
    for (const key of ['..%2Fsecret', '.hidden', 'a%20b']) {
      const res = await request(app).get(`/files/${key}/download-url`).set('x-api-key', API_KEY);
      assert.equal(res.status, 400, key);
    }
    assert.equal(calls.length, 0);
  });

  test('returns 500 (and hides the cause) when AWS fails', async () => {
    const { app } = build({
      presign: async () => {
        throw new Error('AccessDenied: arn:aws:iam::...');
      },
    });
    const res = await request(app).get('/files/report.pdf/download-url').set('x-api-key', API_KEY);
    assert.equal(res.status, 500);
    assert.deepEqual(res.body, { error: 'internal error' });
  });

  test('returns 500 when the secret cannot be loaded', async () => {
    const { app } = build({
      getConfig: async () => {
        throw new Error('ResourceNotFoundException');
      },
    });
    const res = await request(app).get('/files/report.pdf/download-url').set('x-api-key', API_KEY);
    assert.equal(res.status, 500);
  });
});

describe('unknown routes', () => {
  test('return 404 JSON', async () => {
    const { app } = build();
    const res = await request(app).get('/nope');
    assert.equal(res.status, 404);
  });
});
