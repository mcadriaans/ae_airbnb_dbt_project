-- macros/tests/no_overlapping_snapshot_versions.sql:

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
