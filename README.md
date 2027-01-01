# Airbnb Revenue Integrity & Cancellation Analytics

An end-to-end analytics engineering project exploring booking
integrity, cancellation behaviour, revenue loss and recovery
opportunities using Snowflake, dbt and Tableau.

## Project Overview

The project transforms raw Airbnb booking data into tested,
analytics-ready models, providing a foundation for analysing
booking performance and cancellation-related revenue impact.

![Project Architecture and Technology Overview](https://github.com/user-attachments/assets/d4a0a8a9-e0a6-4dd5-b9c7-4e04be7f14d3)

## Dashboard Preview

The Tableau dashboard brings the analytical outputs together,
highlighting cancellation trends, potential revenue loss and
cancellation fee recovery.

![Airbnb Revenue and Cancellation Dashboard](assets/airbnb_dashboard.png)

## Overview

This project uses **Snowflake, dbt and Tableau** to transform
Airbnb-style booking data into a tested analytical warehouse and
investigate cancellation patterns, revenue loss and recovery
opportunities.

It demonstrates an end-to-end analytics engineering workflow: cloud data
ingestion, layered transformations, data-quality testing, historical
tracking with Slowly Changing Dimensions (SCD Type 2), dimensional
modelling, reusable SQL macros and business-focused reporting.

**Data pipeline:**

`Source CSV files` → `Amazon S3` → `Snowflake Bronze` → `dbt Staging` →
`dbt Snapshots` → `dbt Silver` → `dbt Gold Core` → `dbt Gold Marts` →
`Tableau`

## Business Objective

The objective is to quantify the financial impact of booking
cancellations, identify patterns associated with higher cancellation
risk, and explore potential revenue recovery scenarios.

The Tableau dashboard, **Booking Integrity: Revenue Loss & Recovery
Strategy**, is built on the `mart_cancellation_analysis` model.

Key findings from the analysed dataset include:

-   **\$21.7M** in potential booking revenue.
-   **\$5.8M** in gross revenue loss, approximately **24%** of potential
    revenue.
-   Approximately **\$0.5M** recovered through cancellation fees.
-   An overall cancellation rate of approximately **27%**.
-   **29%** of total revenue loss concentrated in the top 13 markets.
-   Bookings made 90 or more days before the stay cancel at
    approximately **2.6 times** the rate of bookings made 0--6 days in
    advance.
-   A modelled 10% reduction in cancellations represents an estimated
    **\$580K** in potential recovery.

These figures describe the project's dataset and calculation
definitions; they are not claims about Airbnb's current global
performance.

**Dashboard:** \[Add Tableau Public dashboard URL\]

## Skills Demonstrated

-   Data ingestion and Snowflake warehouse setup.
-   SQL transformation and dimensional modelling.
-   dbt project structure, dependencies and Jinja macros.
-   Medallion architecture and separation of transformation
    responsibilities.
-   SCD Type 2 historical tracking and version preservation.
-   Incremental model processing using `MERGE`.
-   Data-quality testing and exception monitoring.
-   Business-rule translation into SQL.
-   Data lineage, auditability and metric definitions.
-   Financial reconciliation and cancellation analysis.
-   Debugging and investigation of data problems.
-   Dashboard development and communication of analytical findings.

## Technology Stack

  -----------------------------------------------------------------------
  Area                    Technology              Purpose
  ----------------------- ----------------------- -----------------------
  Cloud storage           Amazon S3               Stores source CSV files

  Data warehouse          Snowflake               Stores raw data and
                                                  transformed warehouse
                                                  layers

  Transformation          dbt Core                Builds, documents and
                                                  tests data models

  Adapter                 dbt-snowflake           Connects dbt to
                                                  Snowflake

  SQL packages            dbt-utils, dbt-date     Reusable SQL and date
                                                  utilities

  Programming             SQL, Jinja              Transformations, macros
                                                  and configuration

  Visualisation           Tableau Public          Interactive
                                                  cancellation and
                                                  revenue reporting

  Version control         Git, GitHub             Source control and
                                                  project documentation

  Environment             Python 3.12+            Runs dbt and project
                                                  dependencies
  -----------------------------------------------------------------------

## Data Architecture

``` text
Source CSV files
      |
      v
Amazon S3
      |
      v
Snowflake - BRONZE
      |
      v
dbt STAGING
      |
      v
dbt SNAPSHOTS (SCD Type 2)
      |
      v
dbt SILVER (SCD Type 2)
      |
      v
dbt GOLD - CORE
      |
      v
dbt GOLD - MARTS
      |
      v
Tableau Public
```

### Bronze --- Raw source layer

The Bronze layer contains the raw source tables in the Snowflake
`AIRBNB.BRONZE` schema:

-   `BRONZE_BOOKINGS`
-   `BRONZE_HOSTS`
-   `BRONZE_LISTINGS`

The source records are retained as the raw input to the transformation
pipeline. Bronze-level checks focus on the physical data contract:
identifiers, required fields, uniqueness and referential integrity.
Business transformations are not applied at this layer.

### Staging --- Standardisation and source validation

The Staging layer contains:

-   `stg_airbnb__bookings`
-   `stg_airbnb__hosts`
-   `stg_airbnb__listings`

Staging standardises source values and data types, applies consistent
formatting and validates source-level business rules. Examples include
accepted booking statuses, valid date relationships, sensible numeric
ranges and fee constraints.

The objective is to make source data consistent and suitable for
downstream modelling while making data-quality issues visible.

### Snapshots --- Historical change tracking

Three dbt snapshots track changes to bookings, hosts and listings:

-   `bookings_snapshot`
-   `hosts_snapshot`
-   `listings_snapshot`

The snapshots use dbt's timestamp strategy, based on the source
`source_updated_at` field, to maintain **Slowly Changing Dimension Type
2 (SCD2)** history.

Snapshot metadata includes:

-   `dbt_scd_id` --- unique identifier for a snapshot version.
-   `dbt_valid_from` --- start of the version's validity period.
-   `dbt_valid_to` --- end of the validity period; `NULL` indicates no
    recorded end.
-   `dbt_updated_at` --- timestamp used by dbt to track the source
    update.
-   `dbt_is_deleted` --- deletion metadata where hard-delete handling is
    configured.

The snapshot layer separates historical version tracking from the
business enrichments performed in Silver.

### Silver --- Enriched, historically versioned models

The Silver layer contains three incremental models:

  -----------------------------------------------------------------------
  Model                               Purpose
  ----------------------------------- -----------------------------------
  `silver_bookings`                   Preserves booking versions and adds
                                      calculations such as stay end date,
                                      lead time and booking revenue.

  `silver_hosts`                      Preserves host versions and adds
                                      host tenure and rating categories.

  `silver_listings`                   Preserves listing versions and adds
                                      listing size, capacity,
                                      price-per-guest and price-tier
                                      classifications.
  -----------------------------------------------------------------------

All three Silver models preserve SCD2 history. They use `dbt_scd_id` as
the incremental merge key so that separate historical versions of the
same business entity are not overwritten.

The models use incremental `merge` processing and
`on_schema_change='sync_all_columns'`. Audit metadata is retained,
including the original Silver load timestamp.

The `is_current_record` field distinguishes the active version from
historical versions. For bookings, deleted snapshot versions are not
treated as current.

### Gold Core --- Dimensional models

Gold Core organises enriched data into reusable fact and dimension
models.

  -----------------------------------------------------------------------
  Model                               Purpose
  ----------------------------------- -----------------------------------
  `fact_bookings`                     Booking-level fact model, with one
                                      row per booking version and
                                      associated financial measures.

  `fact_booking_status_history`       Historical booking status
                                      transitions and version lifecycle
                                      information.

  `dim_hosts`                         Current host dimension, with host
                                      and listing portfolio attributes.

  `dim_listings`                      Current listing dimension, with
                                      host and location relationships.

  `dim_location`                      Geographic reference data for city
                                      and country combinations.

  `dim_date`                          Calendar dimension for date-based
                                      analysis.
  -----------------------------------------------------------------------

Surrogate keys generated with `dbt_utils.generate_surrogate_key` support
dimensional joins. Silver retains historical versions, while the Gold
host and listing dimensions use current records for their dimensional
representation.

### Gold Marts --- Reporting and analytical models

The Gold Marts layer provides purpose-built analytical models:

-   `mart_cancellation_analysis` --- cancellation rates, lead-time
    patterns and revenue measures by market and property segment. This
    is the main source for the Tableau cancellation dashboard.
-   `mart_host_performance` --- host-level booking, revenue, rating and
    cancellation measures.
-   `mart_listing_performance` --- listing-level booking, pricing,
    revenue and cancellation measures.

The marts provide consistent, reusable analytical outputs rather than
requiring every dashboard to rebuild the same business calculations.

## Revenue Definitions

The project distinguishes potential revenue, actual revenue and revenue
loss.

  -----------------------------------------------------------------------
  Measure                             Definition
  ----------------------------------- -----------------------------------
  Booking revenue                     Booking amount + cleaning fee +
                                      service fee. Missing fee values are
                                      treated as zero.

  Actual revenue                      Cancellation fee for a cancelled
                                      booking; otherwise booking revenue.

  Gross revenue loss                  Full booking revenue for a
                                      cancelled booking; zero for other
                                      statuses.

  Net revenue loss                    Booking revenue less the
                                      cancellation fee for a cancelled
                                      booking; zero for other statuses.

  Cancellation revenue                Cancellation fees retained from
                                      cancelled bookings.
  -----------------------------------------------------------------------

Gross and net revenue loss are deliberately separate: gross loss
measures the full potential revenue associated with cancelled bookings,
while net loss accounts for recovery from cancellation fees.

These calculations are implemented in reusable dbt macros to keep
business definitions consistent across models.

## Macro Library

  ---------------------------------------------------------------------------
  Macro                       Parameters              Purpose
  --------------------------- ----------------------- -----------------------
  `calc_booking_revenue`      `booking_amount`,       Calculates booking
                              `cleaning_fee`,         revenue; missing fee
                              `service_fee`           values are treated as
                                                      zero.

  `calc_actual_revenue`       `booking_status`,       Uses the cancellation
                              `booking_total`,        fee for cancelled
                              `cancellation_fee`      bookings and booking
                                                      total otherwise.

  `calc_gross_revenue_loss`   `booking_status`,       Calculates the full
                              `booking_revenue`       booking revenue lost
                                                      when a booking is
                                                      cancelled.

  `calc_net_revenue_loss`     `booking_status`,       Calculates revenue loss
                              `booking_revenue`,      after cancellation-fee
                              `cancellation_fee`      recovery.

  `safe_divide`               `numerator`,            Handles division where
                              `denominator`,          the denominator may be
                              `decimals`,             zero or `NULL`.
                              `default_value`         

  `generate_schema_name`      `custom_schema_name`,   Places dbt resources
                              `node`                  directly in their
                                                      configured custom
                                                      schemas, using the
                                                      target schema as a
                                                      fallback.
  ---------------------------------------------------------------------------

## Testing Strategy

Testing is organised by layer. The aim is to validate each
transformation where it is introduced, rather than repeatedly testing
unchanged fields in every downstream model.

  -----------------------------------------------------------------------
  Layer                               Testing focus
  ----------------------------------- -----------------------------------
  Bronze                              Raw structural integrity, required
                                      identifiers, uniqueness and
                                      relationships.

  Staging                             Standardised values, accepted
                                      ranges, valid dates and
                                      source-level business rules.

  Snapshots                           Historical version integrity,
                                      validity periods, deletion metadata
                                      and overlapping versions.

  Silver                              Derived calculations,
                                      categorisation logic,
                                      current-record indicators, model
                                      grain and audit fields.

  Gold Core and Marts                 Dimensional relationships, model
                                      grain, key integrity and analytical
                                      output requirements.
  -----------------------------------------------------------------------

### Custom tests

The project includes custom generic tests:

-   `not_in_future` --- checks that a date or timestamp does not exceed
    the current time, subject to a small buffer.
-   `not_negative` --- checks that a numeric field does not contain
    negative values.
-   `no_overlapping_snapshot_versions` --- checks that historical
    versions for an entity do not have overlapping validity periods.

The project also uses `dbt_utils.expression_is_true` for cross-column
and business-logic checks, including calculation and category
consistency.

**Guiding principle:** detect, document and alert on data-quality issues
rather than silently patching questionable source values.

## Dashboard Highlights

**Booking Integrity: Revenue Loss & Recovery Strategy** --- built on
`mart_cancellation_analysis` and published to Tableau Public.

The dashboard explores:

-   Revenue flow: potential, actual, lost and recovered revenue.
-   Revenue loss by market, including Singapore, the US, Ireland, Japan
    and Australia.
-   Cancellation rates by property type.
-   Lead-time risk, including the higher cancellation rate among
    bookings made 90 or more days in advance.
-   Modelled recovery scenarios for 5%, 10% and 15% reductions in
    cancellations, corresponding to estimated recovery of \$290K, \$580K
    and \$870K.

## Analytical Insights

-   Longer booking lead times are associated with higher cancellation
    rates.
-   Revenue loss is concentrated in a relatively small number of
    markets, creating opportunities for targeted investigation.
-   Cancellation fees recover only a portion of the gross revenue
    associated with cancelled bookings.
-   Property-type differences provide another dimension for exploring
    cancellation patterns and potential policy responses.

These are analytical observations from this dataset. They should be
treated as signals for further investigation, not proof that a
particular policy change will produce the modelled recovery.

## Repository Structure

``` text
ae_airbnb_dbt_project/
|
├── airbnb_dbt/
│   ├── dbt_project.yml
│   ├── packages.yml
│   ├── load-env.ps1
│   ├── .env.example
│   │
│   ├── macros/
│   │   ├── revenue/
│   │   ├── tests/
│   │   └── utils/
│   │
│   ├── models/
│   │   ├── staging/
│   │   │   └── airbnb/
│   │   ├── silver/
│   │   └── gold/
│   │       ├── core/
│   │       └── marts/
│   │
│   ├── snapshots/
│   │   ├── bookings_snapshot.sql
│   │   ├── hosts_snapshot.sql
│   │   ├── listings_snapshot.sql
│   │   └── snapshots.yml
│   │
│   ├── seeds/
│   │   └── country_cities.csv
│   │
│   ├── sql/
│   │   ├── ddl.sql
│   │   └── resources.sql
│   │
│   └── tests/
│
├── docs/
│   ├── snowflake_worksheets_reference.md
│   └── snapshot_experiments/
│
├── source_data/
├── pyproject.toml
└── README.md
```

## Getting Started

### Prerequisites

-   Python 3.12 or later.
-   Access to a Snowflake account, with the required database,
    warehouse, role and schemas.
-   Access to the source data in Amazon S3, or an already populated
    Snowflake Bronze layer.
-   Git.
-   PowerShell for the supplied environment-loading script on Windows.

The repository includes SQL reference documentation for Snowflake setup
and data loading. The Snowflake and AWS storage integration must be
configured before the S3 ingestion workflow can run.

### 1. Clone the repository

``` bash
git clone https://github.com/mcadriaans/ae_airbnb_dbt_project.git
cd ae_airbnb_dbt_project/airbnb_dbt
```

### 2. Create and activate a Python environment

On Windows PowerShell:

``` powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
```

Install dbt and the Snowflake adapter:

``` powershell
pip install "dbt-core>=1.11.5" "dbt-snowflake>=1.11.2"
```

### 3. Configure the Snowflake profile

Create or update the dbt profile at `~/.dbt/profiles.yml`.

The profile name must match `airbnb_dbt` in `dbt_project.yml`.

``` yaml
airbnb_dbt:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <your_account>
      user: <your_user>
      password: "{{ env_var('SNOWFLAKE_PASSWORD') }}"
      role: <your_role>
      database: AIRBNB
      warehouse: <your_warehouse>
      schema: DBT_DEFAULT
      threads: 1
```

Use your own Snowflake account details. Do not commit passwords or other
credentials to source control.

### 4. Configure the environment variable

Create a local `.env` file in the `airbnb_dbt` project directory, based
on `.env.example`:

``` text
SNOWFLAKE_PASSWORD=<your_password>
```

Load the variable in PowerShell:

``` powershell
.\load-env.ps1
```

Keep `.env` local and do not commit it.

### 5. Install dbt packages and check the connection

``` powershell
dbt deps
dbt debug
```

### 6. Build the project

Once the Snowflake Bronze tables and required schemas are available, run
the project in dependency order:

``` powershell
dbt seed
dbt run --select staging
dbt snapshot
dbt run
dbt test
```

The first model run builds the staging models required by the snapshots.
The snapshot command then creates or updates the historical snapshot
tables. The final run builds downstream models that depend on those
snapshots.

For an existing project with snapshots already populated, the normal
workflow is generally:

``` powershell
dbt snapshot
dbt run
dbt test
```

Useful development commands:

``` powershell
dbt parse
dbt compile
dbt test --select +silver_bookings
dbt run --select silver_bookings
```

A full refresh rebuilds a selected incremental model from its upstream
data:

``` powershell
dbt run --select silver_bookings --full-refresh
```

Use full refresh deliberately, since it recreates the selected
incremental model rather than applying the normal incremental merge.

## Project Scope and Limitations

This is a portfolio analytics engineering project built around a static
historical dataset.

-   The source CSV files do not continuously receive new records or
    updates. Repeated runs against unchanged source data therefore do
    not demonstrate a live stream of new business changes.
-   The SCD Type 2 snapshot and incremental model design is implemented,
    but the end-to-end update path has not been validated against a
    changing source dataset in this static project.
-   The project demonstrates warehouse modelling, testing, historical
    data design and analytical reporting. It is not presented as a
    continuously operating production pipeline with scheduled
    orchestration and live source ingestion.
-   Tableau reporting uses exported data from Snowflake/dbt outputs
    where a direct Snowflake-to-Tableau connection was not available in
    the development setup.

These limitations distinguish implemented functionality from behaviour
that would require a changing source or production deployment to verify.

## Author

**Michéle Adriaans**

[GitHub](https://github.com/mcadriaans) ·
[Portfolio](https://mcadriaans.github.io/)

