/*
stg_shipments.sql
-----------------
Staging layer for shipments.

Purpose:
    Cleans and standardises the raw shipments source:
    - Renames columns to snake_case for consistency
    - Casts data types (VARCHAR -> DATE/TIMESTAMP, DOUBLE -> proper numeric types)
    - Handles nulls with sensible defaults (e.g. delay_days defaults to 0)
    - No business logic — this layer mirrors the raw source with clean structure

Rule: All business calculations belong in mart models, not here.
*/

with source as (

    select * from {{ source('raw', 'raw_shipments') }}

),

renamed as (

    select
        -- Primary key
        shipment_id,

        -- Foreign keys
        customer_id,
        carrier_id,
        origin_warehouse_id,

        -- Location
        origin_city,
        destination_city,

        -- Product
        product_category,

        -- Measurements
        weight_kg,
        distance_km,
        cost_eur,

        -- Status
        status                                          as shipment_status,

        -- Dates: cast VARCHAR to proper types
        cast(created_at as timestamp)                   as created_at,
        cast(expected_delivery_date as date)            as expected_delivery_date,
        cast(actual_delivery_date as date)              as actual_delivery_date,

        -- Delivery performance flags
        is_on_time,
        coalesce(delay_days, 0)                         as delay_days,
        expected_delivery_days,

        -- Derived delivery category
        case
            when status = 'DELIVERED' and is_on_time = true  then 'on_time'
            when status = 'DELIVERED' and is_on_time = false then 'late'
            when status = 'DELAYED'                          then 'delayed'
            when status = 'CANCELLED'                        then 'cancelled'
            else 'in_transit'
        end                                             as delivery_category,

        -- Completion flag: shipment has reached a terminal state
        case
            when status in ('DELIVERED', 'CANCELLED') then true
            else false
        end                                             as is_completed

    from source

)

select * from renamed
