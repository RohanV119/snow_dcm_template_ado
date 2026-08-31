{{
    config(
        materialized = 'table',
        schema       = 'GOLD'
    )
}}

/*
  Gold layer: daily sales summary.
  Excludes pending orders — only settled/completed/shipped rows.
  Intended for BI dashboards and executive reporting.
*/
select
    order_date,
    count(distinct order_id)        as total_orders,
    sum(quantity)                   as total_units_sold,
    round(sum(gross_revenue),   2)  as total_revenue,
    round(sum(gross_margin),    2)  as total_margin,
    round(avg(gross_revenue),   2)  as avg_order_value,
    round(
        iff(sum(gross_revenue) = 0, null,
            sum(gross_margin) / sum(gross_revenue) * 100
        ), 2
    )                               as overall_margin_pct
from {{ ref('silver_orders_enriched') }}
where status != 'pending'
group by order_date
order by order_date
