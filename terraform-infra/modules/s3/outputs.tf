output "bucket_name" {
  description = "Name of the S3 reports bucket."
  value       = aws_s3_bucket.reports.id
}

output "bucket_arn" {
  description = "ARN of the S3 reports bucket."
  value       = aws_s3_bucket.reports.arn
}
