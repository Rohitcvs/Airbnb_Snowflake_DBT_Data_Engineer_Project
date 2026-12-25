-- Connects Snowflake to this public GitHub repo, so every script below runs from the repo itself. Read-only, no token.
USE ROLE ACCOUNTADMIN;
CREATE DATABASE IF NOT EXISTS AIRBNB;
CREATE API INTEGRATION IF NOT EXISTS AIRBNB_GITHUB
    API_PROVIDER = GIT_HTTPS_API
    API_ALLOWED_PREFIXES = ('https://github.com/Rohitcvs/')
    ENABLED = TRUE;
CREATE GIT REPOSITORY IF NOT EXISTS AIRBNB.PUBLIC.REPO
    API_INTEGRATION = AIRBNB_GITHUB
    ORIGIN = 'https://github.com/Rohitcvs/Airbnb_Snowflake_DBT_Data_Engineer_Project';
