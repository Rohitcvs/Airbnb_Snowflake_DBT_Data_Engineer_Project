variable "region" {
  description = "AWS region. Use the same region as the Snowflake account."
  type        = string
  default     = "us-east-2"
}

variable "snowflake_user_arn" {
  description = "STORAGE_AWS_IAM_USER_ARN from DESC INTEGRATION AIRBNB_S3."
  type        = string
  default     = null
}

variable "snowflake_external_id" {
  description = "STORAGE_AWS_EXTERNAL_ID from DESC INTEGRATION AIRBNB_S3."
  type        = string
  default     = null
}

variable "snowpipe_queue_arn" {
  description = "notification_channel from SHOW PIPES."
  type        = string
  default     = null
}
