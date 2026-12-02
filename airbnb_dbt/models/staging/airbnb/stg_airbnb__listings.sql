-- staging/airbnb/stg_airbnb__listings.sql : 

-- STAGING : Standardizes raw listing data from the Bronze layer.
--           Applies string formatting, country value standardization, and data type conversions, 
--           and retains source timestamps for auditability and further snapshot processing downstream.


WITH source AS (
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
        created_at,
        updated_at 
    FROM {{ source('airbnb', 'bronze_listings') }}
),

standardized AS (
    SELECT
        -- Natural Keys
        CAST(listing_id AS INT) AS listing_id,
        CAST(host_id AS INT) AS host_id,

        -- Dimensions
        CAST(INITCAP(TRIM(property_type)) AS VARCHAR) AS property_type,
        CAST(INITCAP(TRIM(city)) AS VARCHAR) AS city,
        CAST(
                CASE UPPER(TRIM(country))
                    WHEN 'UNITED STATES OF AMERICA' THEN 'United States'
                    WHEN 'UNITED KINGDOM' THEN 'United Kingdom'
                    WHEN 'U.S.A.' THEN 'United States'
                    WHEN 'U.K.' THEN 'United Kingdom'
                    WHEN 'USA' THEN 'United States'
                    WHEN 'UK' THEN 'United Kingdom'
                    WHEN 'US' THEN 'United States'
                    WHEN 'UNITED STATES' THEN 'United States'
                ELSE INITCAP(TRIM(country)) 
            END AS VARCHAR
        ) AS country,

        -- Metrics
        CAST(accommodates AS INT) AS accommodates,
        CAST(bedrooms AS INT) AS bedrooms,
        CAST(bathrooms AS DECIMAL(18,2)) AS bathrooms,
        CAST(price_per_night AS DECIMAL(18,2)) AS price_per_night,

        -- Metadata tracking
        CAST(created_at AS timestamp_ltz) AS source_created_at,
        CAST(updated_at AS timestamp_ltz) AS source_updated_at

    FROM source
)

SELECT * FROM standardized