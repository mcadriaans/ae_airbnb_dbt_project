-- snapshots/listings_snapshot.sql : 
-- Uses timestamp strategy to track listing history over time.
--
-- SCD Type 2 Snapshot:
-- Tracks historical versions of each listing. 
-- dbt detects changes when source_updated_at advances. Here we preserve changes to 
-- property details, prices and host associations.
-- Each version is recorded with dbt_valid_from to dbt_valid_to timestamps.
-- A single listing_id can therefore have multiple historical records.
--
-- Analyst usage:
-- Use dbt_valid_to IS NULL to filter for the most recent version of each listing.
-- For current operational reporting, also exclude records where dbt_is_deleted = TRUE.
-- Historical versions can be queried for trend analysis, auditing and investigation
-- of listing changes over time.
--
-- hard_deletes = 'new_record':
-- When a listing is deleted from the source, dbt closes the previous snapshot
-- version and creates a deletion record marked with dbt_is_deleted = TRUE.
-- This preserves the historical record and indicates that the listing has
-- been removed from the source.

{% snapshot listings_snapshot %}
    {{
        config(
            target_schema='snapshots',
            unique_key='listing_id',
            strategy='timestamp',
            updated_at='source_updated_at',
            hard_deletes= 'new_record'
        )
    }}

    SELECT
        listing_id,
        host_id,
        property_type,
        city,
        country,
        accommodates,
        bedrooms,
        bathrooms,
        price_per_night,
        source_created_at,
        source_updated_at::TIMESTAMP_NTZ AS source_updated_at
    FROM {{ ref('stg_airbnb__listings') }}

{% endsnapshot %}