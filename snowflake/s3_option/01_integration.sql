-- Lets Snowflake read the S3 bucket. role_arn and bucket are Terraform outputs, passed in with USING (...).
-- No AWS keys here: Snowflake assumes an IAM role instead.
USE ROLE ACCOUNTADMIN;
CREATE STORAGE INTEGRATION IF NOT EXISTS AIRBNB_S3
    TYPE = EXTERNAL_STAGE
    STORAGE_PROVIDER = 'S3'
    ENABLED = TRUE
    STORAGE_AWS_ROLE_ARN = '{{ role_arn }}'
    STORAGE_ALLOWED_LOCATIONS = ('s3://{{ bucket }}/landing/');
GRANT USAGE ON INTEGRATION AIRBNB_S3 TO ROLE AIRBNB_LOADER;

-- Next: put STORAGE_AWS_IAM_USER_ARN and STORAGE_AWS_EXTERNAL_ID into Terraform and apply again.
DESC INTEGRATION AIRBNB_S3;
