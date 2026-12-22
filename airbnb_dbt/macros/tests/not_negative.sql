-- macros/tests/not_negative.sql: 

--# This test checks that the specified column contains no negative values.
--# Fails when one or more records contain a value below zero.
--# NULL values are excluded from the check.

{% test not_negative(model, column_name) %}

SELECT *
FROM {{ model }}
WHERE {{ column_name }} < 0
    AND {{ column_name }} IS NOT NULL

{% endtest %}