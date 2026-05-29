/*
mart_delivery_kpis.sql
----------------------
Core delivery performance KPIs — monthly aggregations.

Purpose:
    Feeds directly into the executive dashboard.
    Provides C-level visibility into all key delivery KPIs in a single table,
    broken down by carrier, region, and product category.

KPIs calculated:
    - On-time delivery rate (%)
    - Average delay days
    - Total shipments
    - Cost per shipment
    - Delivery rate by carrier tier
*/

with shipments as (
    select * from {{ ref('stg_shipments') }}
),

carriers as (
    select * from {{ ref('stg_carriers') }}
),

warehouses as (
    select * from {{ ref('stg_warehouses') }}
),

-- Join shipments with carrier and warehouse details
enriched as (

    select
        s.shipment_id,
        s.customer_id,
        s.shipment_status,
        s.delivery_category,
        s.is_on_time,
        s.delay_days,
        s.expected_delivery_days,
        s.weight_kg,
        s.distance_km,
        s.cost_eur,
        s.product_category,
        s.origin_city,
        s.destination_city,
        s.created_at,
        s.expected_delivery_date,
        s.actual_delivery_date,
        s.is_completed,

        -- Carrier details
        c.carrier_name,
        c.service_tier,
        c.tier_rank,

        -- Warehouse details
        w.warehouse_name,
        w.warehouse_region,

        -- Derived KPIs
        round(s.cost_eur / nullif(s.distance_km, 0), 4)    as cost_per_km,
        round(s.cost_eur / nullif(s.weight_kg, 0), 4)      as cost_per_kg,

        -- Time dimensions for trend analysis
        date_trunc('month', s.created_at)                   as shipment_month,
        date_trunc('week', s.created_at)                    as shipment_week

    from shipments s
    left join carriers c on s.carrier_id = c.carrier_id
    left join warehouses w on s.origin_warehouse_id = w.warehouse_id

),

-- Monthly KPI aggregation
monthly_kpis as (

    select
        shipment_month,
        carrier_name,
        service_tier,
        warehouse_region,
        product_category,

        -- Volume
        count(shipment_id)                                          as total_shipments,
        count(case when is_completed then shipment_id end)          as completed_shipments,
        count(case when shipment_status = 'DELIVERED' then 1 end)   as delivered_shipments,
        count(case when shipment_status = 'DELAYED' then 1 end)     as delayed_shipments,
        count(case when shipment_status = 'CANCELLED' then 1 end)   as cancelled_shipments,

        -- On-time performance
        coalesce(round(
            100.0 * count(case when is_on_time = true then 1 end)
            / nullif(count(case when shipment_status = 'DELIVERED' then 1 end), 0),
            2
        ), 0.0)                                                     as on_time_delivery_pct,

        -- Delay metrics
        round(avg(case when delay_days > 0 then delay_days end), 2) as avg_delay_days,
        max(delay_days)                                             as max_delay_days,

        -- Cost metrics
        round(sum(cost_eur), 2)                                     as total_cost_eur,
        round(avg(cost_eur), 2)                                     as avg_cost_per_shipment,
        round(avg(cost_per_km), 4)                                  as avg_cost_per_km,

        -- Weight & distance
        round(avg(weight_kg), 2)                                    as avg_weight_kg,
        round(avg(distance_km), 0)                                  as avg_distance_km

    from enriched
    group by 1, 2, 3, 4, 5

)

select * from monthly_kpis
order by shipment_month desc, total_shipments desc
