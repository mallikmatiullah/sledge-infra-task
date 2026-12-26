# Design choices and known gaps

## Compute: Lambda behind an API Gateway HTTP API

The Express app runs on Lambda through `serverless-http`, behind an HTTP API
with a single `$default` route, so Express does all the routing.

- **Why:** for a small API it needs no VPC, subnets, NAT, load balancer or
  container registry. It costs nothing when idle and scales on its own. It also
  keeps both IAM roles small: the app role touches one bucket's prefixes, one
  secret and one log group, and the deploy role touches one function.
- **Trade-off:** Express doesn't run as a long-lived server. Cold starts add
  latency, there are no WebSockets or streaming, and requests are limited to the
  29-second API Gateway timeout. If the API outgrows that, the same app can move
  to ECS Fargate behind an ALB with no code change: `createApp()` doesn't depend
  on Lambda, and `src/server.js` already runs it as a normal server.

## Terraform structure

- `infra/modules/*` are our own modules. Each is a thin wrapper over the official
  [terraform-aws-modules](https://github.com/terraform-aws-modules) (s3-bucket,
  lambda, apigateway-v2, iam, secrets-manager, cloudwatch, sns), pinned to exact
  versions. The wrappers hold our decisions, such as policies, prefixes and
  defaults, so an environment only passes names and sizes.
- `infra/envs/dev` is the root module. A new environment is a copy of this
  folder with its own tfvars and state key.
- **State:** S3 backend with native lockfile locking. The state bucket is
  created by hand ([terraform-backend.md](terraform-backend.md)). Terraform is
  applied from a laptop. CI only runs `fmt`, `validate` and `plan`.
- **Account guard:** the provider sets `allowed_account_ids`, so applying with the
  wrong AWS profile fails instead of creating resources in the wrong account.

## 1. Private bucket and presigned URLs

- All four Block Public Access settings are on, ACLs are disabled
  (`BucketOwnerEnforced`), default SSE-S3 encryption is used, versioning is on
  (old versions expire after 30 days), and the bucket policy denies non-TLS and
  pre-TLS-1.2 requests.
- The API never streams file bytes. It returns a URL valid for 5 minutes that is
  signed with the Lambda role's credentials. A presigned URL can do only what the
  signing role can do, so the role's prefix limits also bound every URL:
  downloads can only reach `files/*`, uploads can only reach `uploads/*`, and
  object keys are validated against a strict pattern before signing.

## 2. Least-privilege IAM

Two separate roles, with no AWS managed policies attached and no
`AdministratorAccess`:

**App role** (`<name>-api-app`), which only the Lambda service can assume:

| Action | Resource |
|---|---|
| `logs:CreateLogStream`, `logs:PutLogEvents` | the function's own log group, `:log-stream:*` |
| `secretsmanager:GetSecretValue` | the one app secret |
| `s3:GetObject` | `<bucket>/files/*` |
| `s3:PutObject` | `<bucket>/uploads/*` |

**Deploy role** (`<name>-deploy`), assumed by GitHub Actions through OIDC, with
no stored AWS keys:

- Trust is limited to `aud = sts.amazonaws.com` and exactly
  `sub = repo:<owner>/<repo>:environment:production`. Pull requests, other
  branches and forks can't assume it. Sessions last at most 1 hour.
- Permissions: `lambda:UpdateFunctionCode`, `lambda:GetFunction` and
  `lambda:GetFunctionConfiguration` on the one function ARN. That covers the
  deploy and the wait for it to finish, and nothing else. It can't pass roles,
  change configuration or environment variables, read the secret, or touch the
  bucket.

**Wildcards, and why each remains:**

- No action wildcards in any grant.
- `:log-stream:*`: Lambda names log streams at runtime, so they can't be known in
  advance.
- `files/*` and `uploads/*`: object keys are user-chosen. Each wildcard is pinned
  to one prefix and one action.
- `Principal: "*"` and `s3:*` appear only in the bucket's **Deny** statement for
  non-TLS requests, which is AWS's standard pattern. It takes permissions away
  and grants nothing.

## 3. Secrets

- Terraform creates only the secret container (`create_secret_version = false`).
  The value is set out of band with `aws secretsmanager put-secret-value`, so it
  never appears in code, tfvars, plan output or Terraform state.
- Lambda receives only the secret's **ARN** as an environment variable. The app
  fetches the value at runtime and caches it for 5 minutes, so a rotated value
  is picked up without a redeploy.
- There are no `.env` files: `.env*` is git-ignored, and gitleaks fails CI on any
  committed secret.

## 4. 5xx alarm

- The alarm watches AWS/ApiGateway `5xx` (Sum, 1-minute periods), with
  dimensions ApiId and `$default` stage. It fires when 2 of 5 minutes have at
  least one 5xx. Missing data counts as OK, because no traffic means no errors.
- Alarm and OK notifications go to an encrypted SNS topic with optional email
  subscribers. Only CloudWatch in this account may publish to the topic.
- The API Gateway `5xx` metric also covers Lambda crashes, timeouts and
  throttles, not just 500s that Express returns.

## 5. Pipeline

`.github/workflows/ci.yml`. Every job must pass before `deploy`:

| Job | What fails it |
|---|---|
| `test` | any failing unit test |
| `dependency-scan` | `npm audit --audit-level=low`: any advisory of any severity, in prod or dev dependencies; `npm audit signatures`: an invalid registry signature |
| `secret-scan` | gitleaks finds anything in the full git history |
| `terraform` | `fmt -check`, `validate`, or the offline `plan` fails |
| `deploy` | runs only on push to `main`, in the `production` environment |

The pipeline is also hardened:

- The default token is read-only.
- Only `deploy` can request an OIDC token.
- Every action is pinned to a commit SHA.
- The gitleaks binary is pinned and checked against its checksum.
- Checkout doesn't keep credentials.

## Known gaps

What I'd add next, roughly in priority order:

1. **Auth is a single shared API key.** Production would use a JWT authorizer
   on API Gateway (Cognito or an OIDC IdP) and per-user object prefixes.
2. **Secret rotation:** nothing rotates the API key. A rotation Lambda, or a
   two-key scheme that accepts both the current and the previous key, would fix
   that.
3. **Encryption uses AWS-managed keys** (SSE-S3, `aws/secretsmanager`,
   `aws/sns`). Customer-managed KMS keys would allow key policies and an audit
   trail per key, at the cost of `kms:Decrypt` and `kms:GenerateDataKey` grants
   on both roles.
4. **No WAF or custom domain:** the API uses the default `execute-api`
   endpoint, with stage throttling (50 rps, burst 100) as the only protection.
5. **One environment:** there's only `dev`. Staging and prod would be extra
   `envs/` folders, ideally in separate AWS accounts.
6. **Deploys aren't versioned:** CI overwrites `$LATEST`. Publishing versions
   behind an alias, with CodeDeploy canary or rollback driven by the 5xx alarm,
   would make rollback one step. That needs `lambda:PublishVersion` and
   `lambda:UpdateAlias` on the deploy role.
7. **Observability:** there's no X-Ray tracing (its policy requires
   `Resource: "*"`), no latency or Lambda-error alarms, no S3 access logging and
   no CloudTrail data events for the bucket.
8. **The plan is offline:** the committed plan uses a placeholder account and a
   mocked STS. It proves the config is valid and shows every resource and
   policy, but hasn't been applied to a real account. Real-API checks, such as
   whether an OIDC provider already exists in the account, only show up on
   apply.
9. **No IaC policy scanner:** Checkov or Trivy could be added as another
   gating job.
10. **The upload size isn't limited.** A presigned PUT can't enforce a size
    limit. A presigned POST with a `content-length-range` condition would.
11. **State bucket versioning is off.** The bucket was created by hand and
    doesn't have versioning or a TLS-only policy yet (the steps are in
    [terraform-backend.md](terraform-backend.md)). Without versioning, a
    corrupted or deleted state file can't be recovered.
12. **The provider lock file covers `linux_amd64` only.** Running
    `terraform providers lock -platform=darwin_arm64 -platform=windows_amd64`
    would add checksums for other machines.
