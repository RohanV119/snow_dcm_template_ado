{{
    config(
        materialized = 'view',
        schema       = 'BRONZE'
    )
}}

/*
  Bronze layer: raw products with explicit casting.
  No business logic — just type safety and a stable column contract.
*/
select
    product_id::number(38, 0) as product_id,
    trim(product_name)        as product_name,
    trim(category)            as category,
    unit_cost::float          as unit_cost
from {{ ref('raw_products') }}
