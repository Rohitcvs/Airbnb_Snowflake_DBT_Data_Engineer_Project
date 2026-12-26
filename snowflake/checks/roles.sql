-- Tries things each role should not be able to do. Every line should say REFUSED, except the first, which shows masked names.
-- Secondary roles are off, otherwise the user's other roles would quietly add their access.
USE SECONDARY ROLES NONE;
EXECUTE IMMEDIATE $$
DECLARE
    results STRING DEFAULT '';
    shown STRING;
BEGIN
    EXECUTE IMMEDIATE 'USE ROLE AIRBNB_ANALYST';
    BEGIN
        LET c CURSOR FOR SELECT MIN(HOST_NAME) || ' / ' || MAX(HOST_NAME) FROM AIRBNB.GOLD.DIM_HOSTS;
        OPEN c;
        FETCH c INTO shown;
        results := results || 'AIRBNB_ANALYST: read host names in GOLD (should be masked): ' || shown || '\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: read host names in GOLD (should be masked): REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*)::STRING FROM AIRBNB.RAW.HOSTS';
        results := results || 'AIRBNB_ANALYST: read RAW: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: read RAW: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*)::STRING FROM AIRBNB.STAGING.HOSTS';
        results := results || 'AIRBNB_ANALYST: read STAGING: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: read STAGING: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*)::STRING FROM AIRBNB.SILVER.SILVER_HOSTS';
        results := results || 'AIRBNB_ANALYST: read SILVER: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: read SILVER: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'DELETE FROM AIRBNB.GOLD.FACT';
        results := results || 'AIRBNB_ANALYST: delete from GOLD: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: delete from GOLD: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'DROP TABLE AIRBNB.GOLD.FACT';
        results := results || 'AIRBNB_ANALYST: drop a GOLD table: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: drop a GOLD table: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'ALTER TABLE AIRBNB.GOLD.DIM_HOSTS MODIFY COLUMN HOST_NAME UNSET MASKING POLICY';
        results := results || 'AIRBNB_ANALYST: remove the masking policy: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_ANALYST: remove the masking policy: REFUSED\n';
    END;
    EXECUTE IMMEDIATE 'USE ROLE AIRBNB_LOADER';
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*)::STRING FROM AIRBNB.GOLD.FACT';
        results := results || 'AIRBNB_LOADER: read GOLD: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_LOADER: read GOLD: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'DELETE FROM AIRBNB.SILVER.SILVER_HOSTS';
        results := results || 'AIRBNB_LOADER: write to SILVER: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_LOADER: write to SILVER: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'USE WAREHOUSE AIRBNB_TRANSFORM_WH';
        results := results || 'AIRBNB_LOADER: use the dbt warehouse: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_LOADER: use the dbt warehouse: REFUSED\n';
    END;
    EXECUTE IMMEDIATE 'USE ROLE AIRBNB_TRANSFORMER';
    BEGIN
        EXECUTE IMMEDIATE 'DELETE FROM AIRBNB.STAGING.HOSTS';
        results := results || 'AIRBNB_TRANSFORMER: write to STAGING: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_TRANSFORMER: write to STAGING: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*)::STRING FROM AIRBNB.RAW.HOSTS';
        results := results || 'AIRBNB_TRANSFORMER: read RAW: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_TRANSFORMER: read RAW: REFUSED\n';
    END;
    BEGIN
        EXECUTE IMMEDIATE 'ALTER TASK AIRBNB.OPS.LOAD_STAGING_TASK SUSPEND';
        results := results || 'AIRBNB_TRANSFORMER: change a Task: ALLOWED\n';
    EXCEPTION WHEN OTHER THEN
        results := results || 'AIRBNB_TRANSFORMER: change a Task: REFUSED\n';
    END;
    RETURN results;
END;
$$;
