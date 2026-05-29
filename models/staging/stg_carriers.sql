/*
stg_carriers.sql
----------------
Staging layer for carrier master data.
Renames columns and derives a numeric tier rank for sorting.
*/

with source as (
    select * from {{ source('raw', 'raw_carriers') }}
),

renamed as (
    select
        carrier_id,
        name            as carrier_name,
        country         as carrier_country,
        tier            as service_tier,
        case tier
            when 'premium'  then 1
            when 'standard' then 2
            when 'economy'  then 3
        end             as tier_rank
    from source
)

select * from renamed
