terraform {
  required_version = ">= 1.10" # S3 native state locking (use_lockfile)

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state in S3 with native lockfile locking. The bucket is created once,
  # by hand, outside this config (see docs/terraform-backend.md). Values live in
  # backend.hcl (git-ignored); see backend.hcl.example.
  backend "s3" {}
}
