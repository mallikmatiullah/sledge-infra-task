'use strict';

const { S3Client, GetObjectCommand, PutObjectCommand } = require('@aws-sdk/client-s3');
const { getSignedUrl } = require('@aws-sdk/s3-request-presigner');
const {
  SecretsManagerClient,
  GetSecretValueCommand,
} = require('@aws-sdk/client-secrets-manager');

function required(name) {
  const value = process.env[name];
  if (!value) throw new Error(`missing required environment variable ${name}`);
  return value;
}

/**
 * Loads app config from Secrets Manager. Only the secret's ARN is passed in the
 * environment; the value is fetched at runtime and cached for CONFIG_TTL_MS so a
 * rotated secret is picked up without a redeploy.
 */
function secretsConfigLoader({ client = new SecretsManagerClient({}), ttlMs = 5 * 60 * 1000 } = {}) {
  const secretId = required('APP_SECRET_ARN');
  let cached;
  let loadedAt = 0;

  return async function getConfig() {
    if (cached && Date.now() - loadedAt < ttlMs) return cached;
    const out = await client.send(new GetSecretValueCommand({ SecretId: secretId }));
    const parsed = JSON.parse(out.SecretString);
    if (!parsed.apiKey) throw new Error('secret is missing "apiKey"');
    cached = parsed;
    loadedAt = Date.now();
    return cached;
  };
}

function s3Presigner({ client = new S3Client({}), ttlSeconds = 300 } = {}) {
  const bucket = required('FILES_BUCKET');
  return async function presign(op, key) {
    const command =
      op === 'put'
        ? new PutObjectCommand({ Bucket: bucket, Key: key })
        : new GetObjectCommand({ Bucket: bucket, Key: key });
    return getSignedUrl(client, command, { expiresIn: ttlSeconds });
  };
}

module.exports = { secretsConfigLoader, s3Presigner };
