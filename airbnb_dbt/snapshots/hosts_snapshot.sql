-- snapshots/hosts_snapshot.sql :
-- Uses timestamp strategy to track host history over time.
--
-- SCD Type 2 Snapshot:
-- Tracks historical versions of each host.
-- dbt detects changes when source_updated_at advances. Here we preserve changes to
-- host details, ratings and host associations.
-- Each version is recorded with dbt_valid_from to dbt_valid_to timestamps.
-- A single host_id can therefore have multiple historical records.
--
-- Analyst usage:
-- Use dbt_valid_to IS NULL to filter for the most recent version of each host.
-- For current operational reporting, also exclude records where dbt_is_deleted = TRUE.
-- Historical versions can be queried for trend analysis, auditing and investigation
-- of host changes over time.
--
-- hard_deletes = 'new_record': 
-- When a host is deleted from the source, dbt closes the previous snapshot version
-- and creates a deletion record marked with dbt_is_deleted = TRUE.
-- This preserves the historical record and indicates that the host has been 
-- removed from the source.

{% snapshot hosts_snapshot %}
    {{
        config(
            target_schema='snapshots',
            unique_key='host_id',
            strategy='timestamp',
            updated_at='source_updated_at',
            hard_deletes= 'new_record'
        )
    }}

    SELECT
        host_id,
        host_name,
        host_since,
        host_location,
        is_superhost,
        response_rate,
        avg_host_rating,
        source_created_at,
        source_updated_at:: TIMESTAMP_NTZ AS source_updated_at
    FROM {{ ref('stg_airbnb__hosts') }}

{% endsnapshot %}