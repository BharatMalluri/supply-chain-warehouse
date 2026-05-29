/*
mart_customer_cohorts.sql
-------------------------
Customer behaviour and lifetime value (LTV) analysis.

Purpose:
    Identifies whether customers are repeat shippers or one-time users.
    Compares B2B vs B2C revenue contribution.
    Used by the Sales team to identify and prioritise top customers.

Methodology:
    RFM scoring — Recency + Frequency + Monetary value — to segment customers
    into health tiers: VIP, Loyal, Active, At Risk, Dormant.
*/

with shipments as (
    select * from {{ ref('stg_shipments') }}
),

customers as (
    select * from {{ ref('stg_customers') }}
),

customer_stats as (

    select
        c.customer_id,
        c.customer_name,
        c.customer_type,
        c.customer_segment,
        c.customer_city,
        c.customer_since,

        -- Volume
        count(s.shipment_id)                            as total_shipments,
        count(case when s.shipment_status = 'DELIVERED' then 1 end)
                                                        as delivered_shipments,

        -- Revenue
        round(sum(s.cost_eur), 2)                       as total_spend_eur,
        round(avg(s.cost_eur), 2)                       as avg_shipment_value,

        -- Recency: days since last shipment
        datediff('day', max(cast(s.created_at as date)), current_date)
                                                        as days_since_last_shipment,

        -- First and last shipment dates
        min(cast(s.created_at as date))                 as first_shipment_date,
        max(cast(s.created_at as date))                 as last_shipment_date,

        -- Diversity metrics
        count(distinct s.carrier_id)                    as carriers_used,
        count(distinct s.product_category)              as product_categories

    from customers c
    left join shipments s on c.customer_id = s.customer_id
    group by 1, 2, 3, 4, 5, 6

),

-- RFM scoring: combines Recency, Frequency, and Monetary signals into a customer value score
rfm as (

    select
        *,
        -- Recency score: lower days since last shipment = higher score
        case
            when days_since_last_shipment <= 30  then 5
            when days_since_last_shipment <= 60  then 4
            when days_since_last_shipment <= 90  then 3
            when days_since_last_shipment <= 180 then 2
            else 1
        end as recency_score,

        -- Frequency score
        case
            when total_shipments >= 20 then 5
            when total_shipments >= 10 then 4
            when total_shipments >= 5  then 3
            when total_shipments >= 2  then 2
            else 1
        end as frequency_score,

        -- Monetary score
        case
            when total_spend_eur >= 10000 then 5
            when total_spend_eur >= 5000  then 4
            when total_spend_eur >= 2000  then 3
            when total_spend_eur >= 500   then 2
            else 1
        end as monetary_score

    from customer_stats

),

final as (

    select
        *,
        -- Combined RFM score (max 15)
        recency_score + frequency_score + monetary_score    as rfm_total_score,

        -- Customer health label based on RFM total
        case
            when recency_score + frequency_score + monetary_score >= 13 then 'VIP'
            when recency_score + frequency_score + monetary_score >= 10 then 'Loyal'
            when recency_score + frequency_score + monetary_score >= 7  then 'Active'
            when recency_score + frequency_score + monetary_score >= 4  then 'At Risk'
            else 'Dormant'
        end as customer_health

    from rfm

)

select * from final
order by rfm_total_score desc, total_spend_eur desc
