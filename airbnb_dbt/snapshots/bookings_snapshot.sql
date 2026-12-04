-- snapshots/bookings_snapshot.sql : Uses timestamp strategy to watch updated_at and track history.

-- SCD2 Snapshot: Tracks all booking versions over time
-- When booking_status or any column changes, creates new version with dbt_valid_from/to
-- Result: One booking_id can have multiple rows (one per version)
-- Analyst usage: Filter WHERE dbt_valid_to IS NULL for latest, or query full history for cohort analysis.


-- hard_delete = 'new_record' : When a row is deleted from the source table, dbt creates a new record in the snapshot with dbt_valid_to set to the current timestamp, preserving history. This allows analysts to see when a booking was removed from the source data.
{% snapshot bookings_snapshot %}
    {{
        config(
            target_schema='snapshots',
            unique_key='booking_id',
            strategy='timestamp',
            updated_at='source_updated_at',
            hard_delete= 'new_record'  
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
        source_updated_at :: TIMESTAMP_NTZ AS source_updated_at
    FROM {{ ref('stg_airbnb__bookings') }}
    
{% endsnapshot %}