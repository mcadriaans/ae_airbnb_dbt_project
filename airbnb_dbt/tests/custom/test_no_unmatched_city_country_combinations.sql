-- tests/custom/test_no_unmatched_city_country_combinations.sql:

-- description: Ensures that all distinct city-country combinations can be matched to the 
--              country_cities seed which we use as a reference table, supporting location
--              consistency, reliable downstream reporting, reference data completeness, and
--              ongoing monitoring of newly introduced locations. 
--              This test is treated as a reference-data coverage check.
--              Fails when unmatched combinations are found, flagging them for investigation rather
--              than automatically classifying them as invalid.

SELECT *
FROM {{ ref('audit_listing_city_country_unmatched') }}