-- Puts the three sample files in the landing stage, straight from this repo.
USE ROLE AIRBNB_LOADER;
USE WAREHOUSE AIRBNB_LOAD_WH;
COPY FILES INTO @AIRBNB.RAW.LANDING/hosts/ FROM @AIRBNB.PUBLIC.REPO/branches/{{ branch }}/SourceData/ FILES = ('hosts.csv');
COPY FILES INTO @AIRBNB.RAW.LANDING/listings/ FROM @AIRBNB.PUBLIC.REPO/branches/{{ branch }}/SourceData/ FILES = ('listings.csv');
COPY FILES INTO @AIRBNB.RAW.LANDING/bookings/ FROM @AIRBNB.PUBLIC.REPO/branches/{{ branch }}/SourceData/ FILES = ('bookings.csv');
LIST @AIRBNB.RAW.LANDING;
