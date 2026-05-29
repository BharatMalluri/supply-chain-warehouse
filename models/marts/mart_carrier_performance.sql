/*
mart_carrier_performance.sql
-----------------------------
Carrier ranking and performance scorecard.

Purpose:
    Evaluates which carriers perform best across reliability, speed, cost, and coverage.
    Compares carriers (e.g. DHL vs DB Schenker vs Hermes) to identify the most reliable partners.
    Used by the Procurement team to support carrier contract decisions.
*/

with shipments as (
    select * from {{ ref('stg_shipments') }}
),

carriers as (
    select * from {{ ref('stg_carriers') }}
),

carrier_stats as (

    select
        s.carrier_id,
        c.carrier_name,
        c.service_tier,
        c.tier_rank,

        -- Volume
        count(s.shipment_id)                                                as total_shipments,
        count(case when s.shipment_status = 'DELIVERED' then 1 end)         as delivered,
        count(case when s.shipment_status = 'DELAYED' then 1 end)           as delayed,
        count(case when s.shipment_status = 'CANCELLED' then 1 end)         as cancelled,

        -- Reliability
        round(
            100.0 * count(case when s.is_on_time = true then 1 end)
            / nullif(count(case when s.shipment_status = 'DELIVERED' then 1 end), 0),
            2
        )                                                                   as on_time_pct,

        round(
            100.0 * count(case when s.shipment_status = 'DELAYED' then 1 end)
            / nullif(count(s.shipment_id), 0),
            2
        )                                                                   as delay_rate_pct,

        -- Speed
        round(avg(s.expected_delivery_days), 1)                             as avg_promised_days,
        round(avg(case when s.delay_days > 0 then s.delay_days end), 2)     as avg_delay_when_late,

        -- Cost
        round(avg(s.cost_eur), 2)                                           as avg_cost_eur,
        round(sum(s.cost_eur), 2)                                           as total_revenue_eur,
        round(avg(s.cost_eur / nullif(s.distance_km, 0)), 4)                as avg_cost_per_km,

        -- Coverage
        count(distinct s.destination_city)                                  as cities_served,
        round(avg(s.distance_km), 0)                                        as avg_distance_km

    from shipments s
    left join carriers c on s.carrier_id = c.carrier_id
    group by 1, 2, 3, 4

),

-- Composite performance score (0-100) combining reliability, delay rate, and coverage
scored as (

    select
        *,
        round(
            (on_time_pct * 0.5)                         -- 50% weight on reliability
            + ((100 - delay_rate_pct) * 0.3)            -- 30% weight on low delays
            + (least(cities_served * 2, 20))             -- 20% weight on coverage
        , 1)                                            as performance_score,

        -- Rank by on-time performance
        rank() over (order by on_time_pct desc)         as reliability_rank,
        rank() over (order by avg_cost_eur asc)         as cost_rank

    from carrier_stats

)

select * from scored
order by performance_score desc
