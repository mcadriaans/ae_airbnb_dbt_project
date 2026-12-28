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
        CAST(TRIM(city) AS VARCHAR) AS city,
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
),
city_reference AS (
    SELECT 
        LOWER(TRIM(admin)) AS city_key,
        CASE 
            WHEN UPPER(TRIM(country)) = 'KOREA, SOUTH' THEN 'south korea'
            WHEN UPPER(TRIM(country)) = 'KOREA, NORTH' THEN 'north korea'
            ELSE LOWER(TRIM(country))
        END AS country_key,
        MIN(TRIM(admin)) AS city_name
    FROM {{ ref('country_cities') }}
    WHERE admin IS NOT NULL
        AND country IS NOT NULL
    GROUP BY 1, 2
),

final AS (
    SELECT 
        s.* EXCLUDE (city),
        COALESCE(cr.city_name, s.city) AS city
    FROM standardized AS s
    LEFT JOIN city_reference AS cr
        ON LOWER(TRIM(s.city)) = cr.city_key
        AND LOWER(TRIM(s.country)) = cr.country_key
)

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
    source_updated_at
FROM final
