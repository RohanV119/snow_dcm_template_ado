{{
    config(
        materialized = 'table',
        schema       = 'GOLD'
    )
}}

/*
  Gold layer: customer lifetime value summary.
  Aggregates all settled orders per customer for retention and
  segmentation analysis. Excludes pending orders.
*/
select
    customer_id,
    customer_name,
    country,

    -- order activity
    count(distinct order_id)                        as total_orders,
    sum(quantity)                                   as total_units_purchased,

    -- revenue metrics
    round(sum(gross_revenue),                   2)  as lifetime_revenue,
    round(sum(gross_margin),                    2)  as lifetime_margin,
    round(avg(gross_revenue),                   2)  as avg_order_value,

    -- engagement timeline
    min(order_date)                                 as first_order_date,
    max(order_date)                                 as last_order_date,
    datediff('day', min(order_date), max(order_date)) as customer_tenure_days,

    -- simple RFM recency flag (days since last order)
    datediff('day', max(order_date), current_date()) as days_since_last_order

from {{ ref('silver_orders_enriched') }}
where status != 'pending'
group by customer_id, customer_name, country
order by lifetime_revenue desc
