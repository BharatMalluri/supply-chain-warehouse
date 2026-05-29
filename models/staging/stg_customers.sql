/*
stg_customers.sql
-----------------
Staging layer for customer master data.
Renames columns and casts created_at to timestamp.
*/

with source as (
    select * from {{ source('raw', 'raw_customers') }}
),

renamed as (
    select
        customer_id,
        customer_name,
        customer_type,
        city            as customer_city,
        country         as customer_country,
        segment         as customer_segment,
        cast(created_at as timestamp) as customer_since
    from source
)

select * from renamed
