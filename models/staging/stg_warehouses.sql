/*
stg_warehouses.sql
------------------
Staging layer for warehouse master data.
Renames columns for consistency across the project.
*/

with source as (
    select * from {{ source('raw', 'raw_warehouses') }}
),

renamed as (
    select
        warehouse_id,
        name            as warehouse_name,
        city            as warehouse_city,
        capacity        as max_capacity_units,
        region          as warehouse_region
    from source
)

select * from renamed
