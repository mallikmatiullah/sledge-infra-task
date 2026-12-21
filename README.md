# sledge-infra-task

Infrastructure as code (Terraform) for a small Node.js/Express API on AWS,
plus the API itself and its CI/CD pipeline.

```
Client ──HTTPS──▶ API Gateway (HTTP API) ──▶ Lambda (Express via serverless-http)
                        │                        │  ├─ Secrets Manager: app config (API key)
                        │                        │  └─ signs presigned URLs for ─▶ private S3 bucket
                        ▼                        ▼
               CloudWatch metric "5xx" ──▶ alarm ──▶ SNS (email)

GitHub Actions: tests + npm audit + gitleaks + terraform plan ──▶ deploy (OIDC role: update one function's code)
```

Design choices and known gaps: [docs/design.md](docs/design.md).

## Layout

```
app/                     Express API + tests (node:test + supertest)
infra/
  modules/               Our modules, each a thin wrapper over the official terraform-aws-modules
    files-bucket/        Private S3 bucket: Block Public Access, TLS-only, SSE, versioning
    api/                 Lambda + HTTP API + app IAM role + Secrets Manager secret + logs
    deploy-role/         GitHub OIDC provider + least-privilege deploy role
    monitoring/          5xx alarm + SNS topic
  envs/
    dev/                 Root module for the dev environment (S3 backend)
scripts/offline-plan.sh  Runs `terraform plan` with no AWS account
docs/
  terraform-plan.txt     Committed plan output
  terraform-backend.md   How to create the S3 state bucket
  design.md              Write-up
.github/workflows/ci.yml Pipeline
```

## How the requirements are met

| Requirement | Where |
|---|---|
| Private S3 bucket, Block Public Access, presigned URLs | `infra/modules/files-bucket`, `app/src/aws.js` (`getSignedUrl`), `app/src/app.js` |
| Separate least-privilege roles for app and deploy | `infra/modules/api` (`app_role`), `infra/modules/deploy-role` |
| Secrets from Secrets Manager, not env files | `infra/modules/api` (`app_secret`), `app/src/aws.js` (`secretsConfigLoader`) |
| CloudWatch alarm on API 5xx | `infra/modules/monitoring` |
| CI: tests, dependency scan, secret scan gate the deploy | `.github/workflows/ci.yml` |

## Reproduce the committed plan

No AWS account needed. `docs/terraform-plan.txt` was produced with:

```bash
./scripts/offline-plan.sh          # needs terraform + docker; writes docs/terraform-plan.txt
```

Or by hand, the same steps the CI `terraform` job runs:

```bash
docker run -d --rm -p 127.0.0.1:5000:5000 motoserver/moto:5.2.7   # local STS mock
cd infra/envs/dev
printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf   # git-ignored
export AWS_ACCESS_KEY_ID=placeholder AWS_SECRET_ACCESS_KEY=placeholder
terraform init
terraform plan -lock=false -var sts_endpoint=http://127.0.0.1:5000 -out offline.tfplan
terraform show -no-color offline.tfplan > ../../../docs/terraform-plan.txt
```

Why moto: the official modules read the account ID through
`sts:GetCallerIdentity`, which needs a real or mocked AWS endpoint. Only the
provider's STS endpoint is pointed at moto (variable `sts_endpoint`), and the S3
backend is swapped for a throwaway local one. Every
resource in the plan is new, so Terraform makes no other AWS call. The account
ID in the plan, `123456789012`, is a placeholder (it is the one in
`terraform.tfvars`).

The CI `terraform` job runs the same steps on every push and uploads the plan as an artifact.

## Run the app and tests locally

```bash
cd app
npm ci
npm test
npm run build        # bundles to dist/ and app/lambda.zip
```

`npm start` runs the API on port 3000. It needs AWS credentials plus
`APP_SECRET_ARN` and `FILES_BUCKET`, because config is only ever read from
Secrets Manager.

API:

| Route | Auth | Returns |
|---|---|---|
| `GET /health` | none | `{"status":"ok"}` |
| `GET /files/:key/download-url` | `x-api-key` | presigned GET URL for `files/<key>` |
| `POST /files/:key/upload-url` | `x-api-key` | presigned PUT URL for `uploads/<key>` |

## Deploying for real (optional)

Infrastructure is applied from a laptop. CI only deploys app code.

1. Create the state bucket and `backend.hcl`: [docs/terraform-backend.md](docs/terraform-backend.md).
2. In `infra/envs/dev/terraform.tfvars`, set your own `aws_account_id`, or
   override it with a git-ignored `*.auto.tfvars` file.
3. Build the first package, then apply:
   ```bash
   (cd app && npm ci && npm run build)
   cd infra/envs/dev
   terraform init -backend-config=backend.hcl
   terraform apply
   ```
4. Set the secret value. It never goes through Terraform, tfvars or git:
   ```bash
   aws secretsmanager put-secret-value \
     --secret-id "$(terraform output -raw app_secret_arn)" \
     --secret-string "{\"apiKey\":\"$(openssl rand -hex 32)\"}"
   ```
5. In GitHub, create the `production` environment, protect it to `main`, and set
   these environment variables: `AWS_DEPLOY_ROLE_ARN` (`terraform output
   deploy_role_arn`), `AWS_LAMBDA_FUNCTION` (`terraform output function_name`)
   and `AWS_REGION`. Until they are set, the deploy job builds and uploads the
   package, then skips the AWS step.
