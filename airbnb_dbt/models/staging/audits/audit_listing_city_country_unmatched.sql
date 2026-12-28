-- models/staging/audits/audit_listing_city_country_unmatched.sql

-- Grain: One row per unique City and Country combination.

-- Identifies distinct listing city-country combinations that cannot be matched to the
-- country_cities seed which we use as a reference table.
-- Unmatched combinations are flagged for investigation and are not automatically classified as invalid

WITH listing_locations AS (
    SELECT DISTINCT
        city,
        country
    FROM {{ ref('stg_airbnb__listings') }}
    WHERE city IS NOT NULL
        AND country IS NOT NULL
),

city_reference AS (
    SELECT DISTINCT
        LOWER(TRIM(admin)) AS city_key,
        CASE
            WHEN UPPER(TRIM(country)) = 'KOREA, SOUTH'
                THEN 'south korea'
            WHEN UPPER(TRIM(country)) = 'KOREA, NORTH'
                THEN 'north korea'
            ELSE LOWER(TRIM(country))
        END AS country_key
    FROM {{ ref('country_cities') }}
    WHERE admin IS NOT NULL
        AND country IS NOT NULL
)

SELECT
    l.city,
    l.country
FROM listing_locations AS l
LEFT JOIN city_reference AS r
    ON LOWER(TRIM(l.city)) = r.city_key
    AND LOWER(TRIM(l.country)) = r.country_key
WHERE r.city_key IS NULL
ORDER BY l.country, l.city