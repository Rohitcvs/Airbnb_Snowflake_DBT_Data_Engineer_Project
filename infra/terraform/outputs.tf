output "bucket" {
  value = aws_s3_bucket.landing.bucket
}

output "role_arn" {
  value = aws_iam_role.snowflake.arn
}
