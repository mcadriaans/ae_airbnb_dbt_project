-- macros/tests/no_overlapping_snapshot_versions.sql:

--# This test checks that historical versions of the same business entity have non-overlapping
--# dbt snapshot specific validity periods.
--# Fails when a version ends after the next version begins, or has no end timestamp
--# (dbt_valid_to IS NULL) despite a subsequent version existing.
--# Allows consecutive versions to meet exactly at the handover timestamp.

{% test no_overlapping_snapshot_versions(model, business_key) %}

WITH versions AS (
	SELECT
         {{ business_key }},
         dbt_valid_from,
	 dbt_valid_to,
	-- Look forward 1 row within each history.
	  LEAD(dbt_valid_from) OVER(
		PARTITION BY {{ business_key }}
		ORDER BY dbt_valid_from
          ) AS next_valid_from
	FROM {{ model }}
)

SELECT * 
FROM versions 
WHERE next_valid_from IS NOT NULL
AND (
	dbt_valid_to > next_valid_from 
	OR dbt_valid_to IS NULL
)

{% endtest %}
