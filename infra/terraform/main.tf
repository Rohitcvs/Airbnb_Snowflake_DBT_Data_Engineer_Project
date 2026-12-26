# The S3 landing bucket and the IAM role Snowflake uses to read it.
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  bucket     = "airbnb-snowflake-landing-${local.account_id}"
}

resource "aws_s3_bucket" "landing" {
  bucket        = local.bucket
  force_destroy = true # sample data only, so teardown can delete it
}

resource "aws_s3_bucket_public_access_block" "landing" {
  bucket                  = aws_s3_bucket.landing.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "landing" {
  bucket = aws_s3_bucket.landing.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# First apply: Snowflake's identity isn't known yet, so only this account is trusted.
# Second apply: only Snowflake's user can assume the role, and only with our external id.
resource "aws_iam_role" "snowflake" {
  name = "airbnb-snowflake-reader"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = coalesce(var.snowflake_user_arn, "arn:aws:iam::${local.account_id}:root") }
      Condition = { StringEquals = { "sts:ExternalId" = coalesce(var.snowflake_external_id, "not-set-yet") } }
    }]
  })
}

resource "aws_iam_role_policy" "read_landing" {
  name = "read-landing-files"
  role = aws_iam_role.snowflake.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "${aws_s3_bucket.landing.arn}/landing/*"
      },
      {
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = aws_s3_bucket.landing.arn
        Condition = { StringLike = { "s3:prefix" = ["landing/*"] } }
      },
      {
        Effect   = "Allow"
        Action   = "s3:GetBucketLocation"
        Resource = aws_s3_bucket.landing.arn
      }
    ]
  })
}

# Tells Snowpipe about each new file. Added on the second apply, when the pipes exist.
resource "aws_s3_bucket_notification" "snowpipe" {
  count  = var.snowpipe_queue_arn == null ? 0 : 1
  bucket = aws_s3_bucket.landing.id
  queue {
    queue_arn     = var.snowpipe_queue_arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "landing/"
  }
}
