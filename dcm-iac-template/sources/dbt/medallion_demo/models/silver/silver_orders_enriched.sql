{{
    config(
        materialized = 'table',
        schema       = 'SILVER'
    )
}}

/*
  Silver layer: orders enriched with customer and product context.
  Derives revenue and margin columns. Excludes no data — filtering
  (e.g. status != 'pending') is deferred to the gold layer so
  analysts can still query in-flight orders from silver.
*/
select
    -- order identifiers
    o.order_id,
    o.order_date,
    o.status,

    -- line item metrics
    o.quantity,
    o.unit_price,
    round(o.quantity * o.unit_price,                    2) as gross_revenue,
    round(o.quantity * (o.unit_price - p.unit_cost),    2) as gross_margin,
    round(
        iff(o.unit_price = 0, null,
            (o.unit_price - p.unit_cost) / o.unit_price * 100
        ), 2
    )                                                       as margin_pct,

    -- customer context
    c.customer_id,
    c.customer_name,
    c.email,
    c.country,

    -- product context
    p.product_id,
    p.product_name,
    p.category,
    p.unit_cost

from {{ ref('bronze_orders') }}    o
left join {{ ref('bronze_customers') }} c on o.customer_id = c.customer_id
left join {{ ref('bronze_products') }}  p on o.product_id  = p.product_id
