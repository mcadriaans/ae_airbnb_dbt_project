# Snowflake Worksheets Reference

## Airbnb dbt Project

This document records the Snowflake worksheets used to set up and manage the Airbnb data warehouse. It explains their purpose, the main operations performed, and the recommended execution order.

The worksheets support the development and testing of the Airbnb dbt analytics engineering project.

---

## Worksheet 01 – Database & Environment Setup

**Purpose:** Create and select the Snowflake database, schema and warehouse required for the project.

```sql
CREATE DATABASE IF NOT EXISTS AIRBNB;
CREATE SCHEMA IF NOT EXISTS AIRBNB.DEV_BRONZE;
USE DATABASE AIRBNB;
USE SCHEMA AIRBNB.DEV_BRONZE;

--SHOW WAREHOUSES;

USE WAREHOUSE COMPUTE_WH;
```

**Main operations:**
- Create the `AIRBNB` database.
- Create the `DEV_BRONZE` schema.
- Select the database and schema.
- Select the `COMPUTE_WH` warehouse.

**Key objects:**

| Object | Name |
|---|---|
| Database | `AIRBNB` |
| Bronze schema | `DEV_BRONZE` |
| Warehouse | `COMPUTE_WH` |

**Note:** The `DEV_BRONZE` schema contains the original source tables loaded from AWS S3. It is retained as the project's Bronze source layer.

---

## Worksheet 02 – Bronze Layer Table Definitions (DDL)

**Purpose:** Define and create the original Bronze source tables in Snowflake.

```sql
-----------------------------------------------------------------------------
-- Snowflake: ddl.sql
------------------------------------------------------------------------------

USE DATABASE AIRBNB;
USE SCHEMA AIRBNB.DEV_BRONZE;

-- DDL For My Tables
CREATE OR REPLACE TABLE BRONZE_HOSTS (
    host_id NUMBER,
    host_name STRING,
    host_since DATE,
    host_location STRING,
    is_superhost BOOLEAN,
    response_rate NUMBER,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    avg_host_rating DECIMAL(3,2),
    PRIMARY KEY (host_id)
);

CREATE OR REPLACE TABLE BRONZE_LISTINGS (
    listing_id NUMBER,
    host_id NUMBER,
    property_type STRING,
    room_type STRING,
    city STRING,
    country STRING,
    accommodates NUMBER,
    bedrooms NUMBER,
    bathrooms NUMBER,
    price_per_night DECIMAL(10, 2),
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    PRIMARY KEY (listing_id)
);

CREATE OR REPLACE TABLE BRONZE_BOOKINGS (
    booking_id STRING,
    listing_id NUMBER,
    booking_date TIMESTAMP,
    nights_booked NUMBER,
    booking_amount DECIMAL(10, 2),
    cleaning_fee DECIMAL(10, 2),
    service_fee DECIMAL(10, 2),
    cancellation_fee DECIMAL(10, 2),
    booking_status STRING,
    stay_start_date TIMESTAMP,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    PRIMARY KEY (booking_id)
);

--SHOW TABLES IN SCHEMA AIRBNB.DEV_BRONZE;

**Tables created:**
- `BRONZE_HOSTS`
- `BRONZE_LISTINGS`
- `BRONZE_BOOKINGS`

These tables hold the raw Airbnb source data loaded from AWS S3.

The Bronze layer preserves the original source data before it is transformed by dbt.

---

## Worksheet 03 – AWS S3 Integration & Bronze Data Loading

**Purpose:** Establish a secure connection between Snowflake and the AWS S3 bucket, configure the external stage, and load the source CSV files into the Bronze tables.

```sql
-- Snowflake: resources.sql

USE DATABASE AIRBNB;
USE SCHEMA AIRBNB.DEV_BRONZE;

-- Drop stage (cleanup)
DROP STAGE IF EXISTS DEV_BRONZE.SNOWSTAGE;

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
CREATE OR REPLACE FILE FORMAT DEV_BRONZE.CSV_FORMAT
  TYPE = 'CSV'
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  SKIP_HEADER = 1;

-- Create stage
CREATE OR REPLACE STAGE DEV_BRONZE.SNOWSTAGE
  URL = 's3://snowflake-bucket-adr/source/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT');

-- Verify stage
DESCRIBE STAGE DEV_BRONZE.SNOWSTAGE;

-- Test access (recommended)
LIST @DEV_BRONZE.SNOWSTAGE;

-- Load bookings
COPY INTO DEV_BRONZE.BRONZE_BOOKINGS
FROM @DEV_BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*bookings.*\\.csv'
ON_ERROR = 'CONTINUE';

-- Load hosts
COPY INTO DEV_BRONZE.BRONZE_HOSTS
FROM @DEV_BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*hosts.*\\.csv'
ON_ERROR = 'CONTINUE';


-- Load listings
COPY INTO DEV_BRONZE.BRONZE_LISTINGS
FROM @DEV_BRONZE.SNOWSTAGE
FILE_FORMAT = (FORMAT_NAME = 'CSV_FORMAT')
PATTERN = '.*listings.*\\.csv'
ON_ERROR = 'CONTINUE';

```
### Main operations

1. Configure the Snowflake storage integration using the AWS IAM role.
2. Retrieve the Snowflake IAM user ARN and external ID.
3. Update the AWS IAM role trust policy using the values returned by Snowflake.
4. Create the CSV file format.
5. Create the external stage pointing to the S3 source folder.
6. Verify stage configuration and S3 access.
7. Load the source CSV files into the Bronze tables using `COPY INTO`.

### Key Snowflake objects

| Object | Name | Purpose |
|---|---|---|
| Storage integration | `S3_INTEGRATION` | Establishes secure access to AWS S3 |
| File format | `CSV_FORMAT` | Defines how Snowflake reads the CSV files |
| External stage | `SNOWSTAGE` | Provides access to files in the S3 bucket |
| Source table | `BRONZE_BOOKINGS` | Stores booking source data |
| Source table | `BRONZE_HOSTS` | Stores host source data |
| Source table | `BRONZE_LISTINGS` | Stores listing source data |

### Data loading

The worksheet uses `COPY INTO` commands to load the three source files:

- Bookings CSV → `BRONZE_BOOKINGS`
- Hosts CSV → `BRONZE_HOSTS`
- Listings CSV → `BRONZE_LISTINGS`

The file patterns identify the relevant CSV files in the external stage.

### AWS configuration dependency

The storage integration requires configuration on both sides:

- **Snowflake:** Create the storage integration and retrieve its IAM user ARN and external ID using `DESC STORAGE INTEGRATION`.
- **AWS:** Update the trust policy of the IAM role to allow the Snowflake integration to assume the role.

**Important:** The AWS IAM role and trust policy must be configured correctly before Snowflake can access the S3 files.

**Note:** This worksheet includes a `DROP STAGE IF EXISTS` statement for cleanup before recreating the stage. It also uses `CREATE OR REPLACE` for the storage integration, file format and stage. Review the impact of replacing existing objects before rerunning the worksheet in an established environment.

---

## Worksheet 04 – Snapshot Testing & Experiments

**Purpose:** Investigate and test dbt snapshot behaviour in an isolated environment before applying configuration changes to the main project.

```sql
``

The experiments are intended to help verify how dbt handles historical record changes and source-row deletions.

### Isolated test environment

Two separate schemas are planned within the `AIRBNB` database:

| Schema | Purpose |
|---|---|
| `DBT_TEST` | Temporary source tables used for experiments |
| `DBT_TEST_SNAPSHOTS` | Output tables created by experimental dbt snapshots |

**Planned experiments:**

1. Timestamp-based change detection.
2. SCD Type 2 historical versioning.
3. Hard-delete handling using `hard_deletes='new_record'`.
4. Snapshot metadata behaviour, including:
   - `dbt_valid_from`
   - `dbt_valid_to`
   - `dbt_is_deleted`

**Important:** Experimental tables and snapshots must remain separate from the main Airbnb pipeline. The existing snapshots and source tables must not be modified during these tests.

The results should be documented before deciding whether any snapshot configuration changes are appropriate for the main project.

---

## Worksheet Execution Order

| Order | Worksheet | Purpose |
|---|---|---|
| 01 | Database & Environment Setup | Prepare the Snowflake environment |
| 02 | Bronze Layer Table Definitions | Create the original source tables |
| 03 | AWS S3 Integration & Bronze Data Loading | Connect to S3 and load source CSV files |
| 04 | Snapshot Testing & Experiments | Test snapshot behaviour in isolation |

**Note:** Worksheet 04 is for isolated development and testing. It is not a required step when running the normal Airbnb dbt pipeline.

```

## Project Architecture Reference

The overall data flow in the Airbnb project is:

**AWS S3 → Snowflake Bronze → dbt Staging → Snapshots → Silver → Gold Core → Gold Marts → Tableau**

| Layer | Main responsibility |
|---|---|
| AWS S3 | Stores the original source CSV files |
| Bronze | Holds the source data loaded into Snowflake |
| Staging | Standardises and validates source data |
| Snapshots | Tracks historical changes in source records |
| Silver | Stores cleaned and historically versioned data |
| Gold Core | Provides reusable dimensions and fact models |
| Gold Marts | Organises data for specific reporting and analysis needs |
| Tableau | Presents the transformed data through dashboards |

---

## Documentation Notes

- Snowflake worksheet names should remain consistent with the numbering in this document.
- Keep AWS integration and data-loading SQL separate from the table-definition SQL.
- Experimental SQL should be kept separate from the main project setup scripts.
- Update this document when worksheet responsibilities or database structures change.
- Record important test results and configuration decisions so that the reasoning behind the implementation can be explained and reproduced.
