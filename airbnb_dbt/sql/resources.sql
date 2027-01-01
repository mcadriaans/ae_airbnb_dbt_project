USE DATABASE AIRBNB;
USE SCHEMA BRONZE;
USE WAREHOUSE COMPUTE_WH;

------------------------------------------------------------------------------------------------------
-- Snowflake: resources.sql
------------------------------------------------------------------------------------------------------
-- Drop stage (cleanup)
DROP STAGE IF EXISTS BRONZE.SNOWSTAGE;

-- Create storage integration
CREATE OR REPLACE STORAGE INTEGRATION s3_integration
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  ENABLED = TRUE
  STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::119539089247:role/snowflake_s3_access_role'
  STORAGE_ALLOWED_LOCATIONS = ('s3://snowflake-bucket-adr/source/');

-- Get IAM + External ID (IMPORTANT)
DESC STORAGE INTEGRATION s3_integration;

-- From this output, copy:
-- + STORAGE_AWS_IAM_USER_ARN
-- + STORAGE_AWS_EXTERNAL_ID

-- Configure AWS (outside Snowflake) : Update your IAM Role trust policy with those values.

-- Create file format
CREATE OR REPLACE FILE FORMAT BRONZE.CSV_FORMAT
  TYPE = 'CSV'
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  SKIP_HEADER = 1;

-- Create stage
CREATE OR REPLACE STAGE BRONZE.SNOWSTAGE
  URL = 's3://snowflake-bucket-adr/source/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT');

-- Verify stage
DESCRIBE STAGE BRONZE.SNOWSTAGE;

-- Test access (recommended)
LIST @BRONZE.SNOWSTAGE;

-- Load bookings
COPY INTO BRONZE.BRONZE_BOOKINGS
FROM @BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*bookings.*\\.csv'
ON_ERROR = 'CONTINUE';

-- Load hosts
COPY INTO BRONZE.BRONZE_HOSTS
FROM @BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*hosts.*\\.csv'
ON_ERROR = 'CONTINUE';


-- Load listings
COPY INTO BRONZE.BRONZE_LISTINGS
FROM @BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*listings.*\\.csv'
ON_ERROR = 'CONTINUE';

