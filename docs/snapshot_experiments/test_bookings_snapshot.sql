--docs/snapshot_experiments/test_bookings_snapshot.sql

{% snapshot test_bookings_snapshot %}

    {{
        config(
            target_schema='DBT_TEST_SNAPSHOTS',
            unique_key='BOOKING_ID',
            strategy='timestamp',
            updated_at='SOURCE_UPDATED_AT',
            hard_deletes= 'new_record'  
        )    
    }}

    SELECT 
        BOOKING_ID,
        BOOKING_STATUS,
        SOURCE_UPDATED_AT
    FROM {{ source('airbnb_test', 'test_bookings') }}

{% endsnapshot %}