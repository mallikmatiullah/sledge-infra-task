output "bucket_name" {
  description = "Bucket name."
  value       = module.bucket.s3_bucket_id
}

output "bucket_arn" {
  description = "Bucket ARN."
  value       = module.bucket.s3_bucket_arn
}
