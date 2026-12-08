-- macros/tests/not_in_future.sql:

--# This test checks that the specified timestamp column does not contain future dates
--# or times.
--# Fails when one/more records have a timestamp later than the current timestamp
--# plus the configured 1 minute buffer.

{% test not_in_future(model, column_name) %}

SELECT *
FROM {{ model }}
-- Compare to the actual real-world clock (with a 1-minute buffer)
-- Cast the current time (plus the buffer) to match the Snowflake data type
WHERE {{ column_name }} > CAST({{ dbt.dateadd('minute', 1, dbt.current_timestamp()) }} AS TIMESTAMP_NTZ)

{% endtest %}