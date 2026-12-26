-- Points LANDING at S3 instead of Snowflake storage. Run before 02_snowpipe.sql, after the second Terraform apply.
USE ROLE AIRBNB_LOADER;
USE SCHEMA AIRBNB.RAW;
CREATE FILE FORMAT IF NOT EXISTS CSV_FORMAT
    TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' TRIM_SPACE = TRUE EMPTY_FIELD_AS_NULL = TRUE;
CREATE STAGE IF NOT EXISTS LANDING
    URL = 's3://{{ bucket }}/landing/' STORAGE_INTEGRATION = AIRBNB_S3 FILE_FORMAT = CSV_FORMAT;
-- After 02_snowpipe.sql, put notification_channel from SHOW PIPES into Terraform as snowpipe_queue_arn.
