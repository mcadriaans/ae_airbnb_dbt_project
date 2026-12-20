-- snapshots/bookings_snapshot.sql : 

-- Uses timestamp strategy to track booking history over time.
--
-- SCD Type 2 Snapshot:
-- Tracks historical versions of each booking.
-- dbt detects changes when source_updated_at advances. Here we preserve changes to
-- booking status, dates and financial information.
-- Each version is recorded with dbt_valid_from to dbt_valid_to timestamps.
-- A single booking_id can therefore have multiple historical records.
--
-- Analyst usage:
-- Use dbt_valid_to IS NULL to filter for the most recent version of each booking.
-- For current operational reporting, also exclude records where dbt_is_deleted = TRUE.
-- Historical versions can be queried for trend analysis, auditing and investigation
-- of booking changes over time.
--
-- hard_deletes = 'new_record': 
-- When a booking is deleted from the source, dbt closes the previous snapshot
-- version and creates a deletion record marked with dbt_is_deleted = TRUE.
-- This preserves the historical record and indicates that the booking has 
--been removed from the source.

{% snapshot bookings_snapshot %}
    {{
        config(
            target_schema='snapshots',
            unique_key='booking_id',
            strategy='timestamp',
            updated_at='source_updated_at',
            hard_deletes= 'new_record'  
        )    
    }}

    SELECT
        booking_id,
        booking_date,
        booking_status,
        listing_id,
        stay_start_date,
        nights_booked,
        booking_amount,
        cleaning_fee,
        service_fee,
        cancellation_fee,
        source_created_at,
        source_updated_at::TIMESTAMP_NTZ AS source_updated_at
    FROM {{ ref('stg_airbnb__bookings') }}
    
{% endsnapshot %}