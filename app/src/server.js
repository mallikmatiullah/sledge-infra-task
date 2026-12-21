'use strict';

// Local entry point. Uses the same Secrets Manager / S3 wiring as Lambda, so it
// needs AWS credentials plus APP_SECRET_ARN and FILES_BUCKET in the environment.
const { createApp } = require('./app');
const { secretsConfigLoader, s3Presigner } = require('./aws');

const port = Number(process.env.PORT || 3000);
const app = createApp({ getConfig: secretsConfigLoader(), presign: s3Presigner() });

app.listen(port, () => console.log(`listening on :${port}`));
