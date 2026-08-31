{{
    config(
        materialized = 'view',
        schema       = 'BRONZE'
    )
}}

/*
  Bronze layer: raw orders with explicit casting and column naming.
  No business logic — just type safety and a stable column contract.
*/
select
    order_id::number(38, 0)   as order_id,
    customer_id::number(38, 0) as customer_id,
    product_id::number(38, 0)  as product_id,
    quantity::number(38, 0)    as quantity,
    unit_price::float          as unit_price,
    order_date::date           as order_date,
    lower(trim(status))        as status
from {{ ref('raw_orders') }}
