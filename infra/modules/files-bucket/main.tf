# Private bucket for user files. Nothing is ever public: clients only get
# short-lived presigned URLs that the API signs with its own role.
module "bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.18.0"

  bucket = var.bucket_name

  # Block Public Access: all four settings on.
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  # ACLs disabled; the bucket owner owns every object.
  control_object_ownership = true
  object_ownership         = "BucketOwnerEnforced"

  versioning = {
    enabled = true
  }

  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = {
        sse_algorithm = "AES256"
      }
      bucket_key_enabled = true
    }
  }

  # Bucket policy: deny any request not made over TLS 1.2+.
  attach_deny_insecure_transport_policy = true
  attach_require_latest_tls_policy      = true

  # Presigned PUTs from browsers need CORS; origins are an explicit allow-list.
  cors_rule = length(var.cors_allowed_origins) == 0 ? [] : [{
    allowed_methods = ["GET", "PUT"]
    allowed_origins = var.cors_allowed_origins
    allowed_headers = ["content-type"]
    max_age_seconds = 300
  }]

  lifecycle_rule = [
    {
      id      = "expire-noncurrent-versions"
      enabled = true
      filter  = {}
      noncurrent_version_expiration = {
        noncurrent_days = var.noncurrent_version_expiration_days
      }
      abort_incomplete_multipart_upload_days = 7
    }
  ]

  tags = var.tags
}
