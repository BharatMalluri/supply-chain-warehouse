/*
mart_warehouse_ops.sql
----------------------
Warehouse throughput and utilisation metrics.

Purpose:
    Monitors how busy each warehouse is month over month.
    Tracks capacity utilisation (e.g. how much of Berlin hub capacity is in use).
    Used by the Operations team to drive staffing and resource allocation decisions.
*/

with shipments as (
    select * from {{ ref('stg_shipments') }}
),

warehouses as (
    select * from {{ ref('stg_warehouses') }}
),

monthly_throughput as (

    select
        w.warehouse_id,
        w.warehouse_name,
        w.warehouse_city,
        w.warehouse_region,
        w.max_capacity_units,

        date_trunc('month', s.created_at)               as month,

        -- Throughput
        count(s.shipment_id)                            as shipments_processed,
        round(sum(s.weight_kg), 2)                      as total_weight_kg,
        round(sum(s.cost_eur), 2)                       as total_revenue_eur,

        -- Performance
        round(
            100.0 * count(case when s.is_on_time = true then 1 end)
            / nullif(count(case when s.shipment_status = 'DELIVERED' then 1 end), 0),
            2
        )                                               as on_time_pct,

        count(case when s.shipment_status = 'DELAYED' then 1 end)
                                                        as delayed_shipments,

        -- Utilisation: shipments processed as a percentage of max monthly capacity
        round(
            100.0 * count(s.shipment_id) / nullif(w.max_capacity_units, 0),
            2
        )                                               as utilisation_pct,

        -- Product mix breakdown
        count(case when s.product_category = 'Electronics' then 1 end)     as electronics,
        count(case when s.product_category = 'Automotive' then 1 end)      as automotive,
        count(case when s.product_category = 'Medical' then 1 end)         as medical,
        count(case when s.product_category = 'Food' then 1 end)            as food,
        count(case when s.product_category = 'Industrial' then 1 end)      as industrial

    from warehouses w
    left join shipments s on w.warehouse_id = s.origin_warehouse_id
    group by 1, 2, 3, 4, 5, 6

)

select
    *,
    rank() over (partition by month order by shipments_processed desc) as throughput_rank
from monthly_throughput
order by month desc, shipments_processed desc
