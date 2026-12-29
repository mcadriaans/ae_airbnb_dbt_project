
-- models/silver/silver_bookings.sql : 

--=========================================================================================
-- Silver layer: Enriched booking facts with SCD Type 2 History
--=========================================================================================
--
-- Input: bookings_snapshot (SCD Type 2 snapshot history)
-- Output: Preserves historical booking versions created by the Snaphot 
--         layer while adding business calculations, current-record identification
--         and auditability.
--
-- Incremental processing: 
-- 1. Identifies new snapshot versions using dbt_scd_id.
-- 2. Detects changes to existing versions through snapshot metadata.
-- 3. Skips unchanged versions.
-- 4. Preserves the original silver load timestamp for existing records.
--
-- The Snapshot manages booking history. Silver makes that history useful for analytics.
-- Gold makes it useful for business reporting.
--=========================================================================================
{{
    config(
        materialized='incremental',
        unique_key= 'dbt_scd_id',
        incremental_strategy='merge',
        on_schema_change='sync_all_columns'
    )
}}

WITH booking_snapshot_data AS (
    --
    -- Retrieves booking data and SCD Type 2 metadata from Snapshot.
    -- During incremental runs, only new or changed Snapshot versions are selected
    --
    SELECT 
        -- Booking Identifiers & Status
        snpsht.booking_id,
        snpsht.listing_id,
        snpsht.booking_status,

        -- Booking Dates
        snpsht.booking_date,
        snpsht.stay_start_date,
        snpsht.nights_booked,

        -- Financial Metrics
        snpsht.booking_amount,
        snpsht.cleaning_fee,
        snpsht.service_fee,
        snpsht.cancellation_fee,

        -- Source Metadata 
        snpsht.source_created_at,
        snpsht.source_updated_at,

        -- Snapshot Metadata (SCD Type 2)
        snpsht.dbt_scd_id,
        snpsht.dbt_updated_at,
        snpsht.dbt_valid_from,
        snpsht.dbt_valid_to, 
        snpsht.dbt_is_deleted

    FROM {{ ref('bookings_snapshot') }} AS snpsht

    {% if is_incremental() %}

    WHERE NOT EXISTS (
        SELECT 1
        FROM {{ this }} AS existing
        WHERE existing.dbt_scd_id = snpsht.dbt_scd_id
            -- Detect changes to the snapshot validity period.
            AND existing.dbt_valid_to 
                IS NOT DISTINCT FROM snpsht.dbt_valid_to
            
            -- Detect changes to the snapshot version's validity start timestamp
            AND existing.dbt_valid_from = snpsht.dbt_valid_from

            -- Detect changes to deletion status
            AND existing.dbt_is_deleted = snpsht.dbt_is_deleted

            -- Detect changes to snapshot update metadata
            AND existing.dbt_updated_at = snpsht.dbt_updated_at
    )
     
    {% endif %} 
),
silver_bookings_enriched AS (
    --
    -- Enriches each selected snapshot version with calculated business attributes.
    -- Historical versions remain available.
    --
    SELECT
        -- Identifiers
        dbt_scd_id,  -- Unique identifier for each snapshot version
        booking_id,  -- Source system booking identifier (UUID)
        listing_id,  -- Associated listing identifier (INT)

        -- Booking Details
        booking_status,
        booking_date,
        stay_start_date,
        nights_booked,
        DATEADD(day, nights_booked, stay_start_date) AS stay_end_date,  -- Checkout date   
        DATEDIFF(day, booking_date, stay_start_date) AS lead_time_days,  -- Days between booking and stay start 
      
        -- Financial Metrics
        booking_amount,
        cleaning_fee,
        service_fee,
        cancellation_fee,
        CAST(
            {{ calc_booking_revenue(
                'booking_amount',
                'cleaning_fee',
                'service_fee'
            ) }} AS DECIMAL(18,2)) AS booking_revenue,

        -- SCD Type 2 Metadata
        dbt_valid_from,
        dbt_valid_to,
        dbt_is_deleted,
        CASE 
            WHEN dbt_valid_to IS NULL 
                AND dbt_is_deleted = 'False'
            THEN 1 
            ELSE 0 
        END AS is_current_record,

         -- Source & Snapshot Audit Metadata
        source_created_at,
        source_updated_at,
        dbt_updated_at

    FROM booking_snapshot_data 
),
existing_silver AS (
    -- 
    -- Retrieves existing Silver version identifiers and their original load timestamps.
    -- This allows the final SELECT to preserve silver_loaded_at when an existing
    -- snapshot version is updated.
    --
    {% if is_incremental() %}
        SELECT 
            dbt_scd_id,
            silver_loaded_at
        FROM {{ this }}
    {% else %}
        -- Return an empty relation during initial builds and full refreshes.
        SELECT 
            NULL AS dbt_scd_id,
            NULL::TIMESTAMP_LTZ AS silver_loaded_at
        WHERE 1 = 0
    {% endif %}
)
-- Final SELECT 
SELECT 
    --
    -- Preserves the original Silver load timestamp for existing versions.
    -- Assigns the current timestamp to newly inserted versions.
    -- 
    silver_bookings_enriched.*,

    COALESCE(
        existing_silver.silver_loaded_at,
        CAST(current_timestamp() AS timestamp_ltz)
    ) AS silver_loaded_at
FROM silver_bookings_enriched
LEFT JOIN existing_silver
    ON silver_bookings_enriched.dbt_scd_id = existing_silver.dbt_scd_id