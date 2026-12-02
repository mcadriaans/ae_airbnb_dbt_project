-- tests/custom/test_listing_city_country_valid.sql
 
-- This test checks for invalid city and country values in the stg_airbnb__listings table.
-- It ensures that the city and country fields contain valid values based on a predefined list of acceptable
-- city and country names provided in the 'country_cities' seed table. 

-- Invalid city-country combinations will cause the test to fail, indicating that the data may require further cleaning or validation.

SELECT 
    listing_id,
    city,
    country
FROM {{ ref('stg_airbnb__listings') }} AS stg_listings
WHERE 
    city IS NOT NULL
    AND country IS NOT NULL
    AND NOT EXISTS (
    SELECT
        1
    FROM {{ ref('country_cities') }} AS seed
    WHERE 
        stg_listings.city = seed.admin
        AND stg_listings.country = seed.country
)
