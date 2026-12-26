-- Lands two small files on purpose. Expected in LOAD_LOG:
--   LISTINGS: 1 in, 1 rejected (its host doesn't exist yet)
--   BOOKINGS: 8 in, 4 rejected, 3 merged (1 new, 1 changed, and the newest copy of a duplicate)
USE ROLE AIRBNB_LOADER;
USE WAREHOUSE AIRBNB_LOAD_WH;
SET NOW_TS = TO_VARCHAR(SYSDATE(), 'YYYY-MM-DD HH24:MI:SS');
SET CHANGED_ID = (SELECT MIN(BOOKING_ID) FROM AIRBNB.STAGING.BOOKINGS WHERE BOOKING_STATUS = 'confirmed');
COPY INTO @AIRBNB.RAW.LANDING/listings/check_1.csv FROM (
    SELECT 9001 AS LISTING_ID, 9001 AS HOST_ID, 'House' AS PROPERTY_TYPE, 'Entire home' AS ROOM_TYPE, 'Tempe' AS CITY,
           'USA' AS COUNTRY, 2 AS ACCOMMODATES, 1 AS BEDROOMS, 1 AS BATHROOMS, 90 AS PRICE_PER_NIGHT, $NOW_TS AS CREATED_AT)
    FILE_FORMAT = (TYPE = CSV COMPRESSION = NONE) SINGLE = TRUE HEADER = TRUE;
COPY INTO @AIRBNB.RAW.LANDING/bookings/check_1.csv FROM (
    SELECT * FROM VALUES
        ('check-new',      '1',     '2026-12-25', '2', '300', '40', '20', 'confirmed', $NOW_TS),
        ($CHANGED_ID,      '1',     '2026-12-25', '2', '300', '40', '20', 'cancelled', $NOW_TS),
        ('check-dup',      '1',     '2026-12-25', '2', '300', '40', '20', 'confirmed', '2026-12-25 01:00:00'),
        ('check-dup',      '1',     '2026-12-25', '5', '300', '40', '20', 'confirmed', $NOW_TS),
        ('check-negative', '1',     '2026-12-25', '2', '-5',  '40', '20', 'confirmed', $NOW_TS),
        ('check-orphan',   '99999', '2026-12-25', '2', '300', '40', '20', 'confirmed', $NOW_TS),
        ('check-date',     '1',     'someday',    '2', '300', '40', '20', 'confirmed', $NOW_TS),
        (NULL,             '1',     '2026-12-25', '2', '300', '40', '20', 'confirmed', $NOW_TS)
        AS T (BOOKING_ID, LISTING_ID, BOOKING_DATE, NIGHTS_BOOKED, BOOKING_AMOUNT, CLEANING_FEE, SERVICE_FEE,
              BOOKING_STATUS, CREATED_AT))
    FILE_FORMAT = (TYPE = CSV COMPRESSION = NONE NULL_IF = ()) SINGLE = TRUE HEADER = TRUE;
