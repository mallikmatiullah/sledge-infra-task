# Terraform remote state (S3 backend)

Terraform is run from a laptop, not from CI. State is kept in S3 with native S3
locking (`use_lockfile`, Terraform >= 1.10), so no DynamoDB table is needed.

The state bucket is created **once, by hand**, before the first `terraform init`.
It is not managed by this repo's Terraform, because a config cannot hold its own
state bucket.

## 1. Create the state bucket (once per account)

```bash
export AWS_PROFILE=<your-profile>
export AWS_REGION=us-east-1
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET="sledge-tfstate-${ACCOUNT_ID}-${AWS_REGION}"

# us-east-1 takes no LocationConstraint; any other region needs
#   --create-bucket-configuration LocationConstraint="$AWS_REGION"
aws s3api create-bucket --bucket "$BUCKET"

# Private, versioned (to recover earlier state), encrypted, TLS only
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-ownership-controls --bucket "$BUCKET" \
  --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]'
aws s3api put-bucket-versioning --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'
aws s3api put-bucket-policy --bucket "$BUCKET" --policy "{
  \"Version\": \"2012-10-17\",
  \"Statement\": [{
    \"Sid\": \"DenyInsecureTransport\",
    \"Effect\": \"Deny\",
    \"Principal\": \"*\",
    \"Action\": \"s3:*\",
    \"Resource\": [\"arn:aws:s3:::${BUCKET}\", \"arn:aws:s3:::${BUCKET}/*\"],
    \"Condition\": {\"Bool\": {\"aws:SecureTransport\": \"false\"}}
  }]
}"
```

## 2. Point the environment at it

```bash
cd infra/envs/dev
cp backend.hcl.example backend.hcl   # git-ignored
# edit backend.hcl: set bucket = "<the bucket above>"
terraform init -backend-config=backend.hcl
```

The key `sledge-api/<env>/terraform.tfstate` keeps each environment's state
separate inside the same bucket.

## Who can touch state

The state holds resource IDs and ARNs, but no secret values: the app secret is
created without a version, and its value is set out of band. Only the people
who run Terraform need access to the state bucket:

- `s3:ListBucket` on the bucket
- `s3:GetObject` and `s3:PutObject` on `sledge-api/*`
- `s3:DeleteObject` on `sledge-api/*.tflock` (lock file)

The CI deploy role has no access to the state bucket.
