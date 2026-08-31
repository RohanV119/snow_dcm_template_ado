{{
    config(
        materialized = 'view',
        schema       = 'BRONZE'
    )
}}

/*
  Bronze layer: raw customers with explicit casting and email normalisation.
  No business logic — just type safety and a stable column contract.
*/
select
    customer_id::number(38, 0) as customer_id,
    trim(customer_name)        as customer_name,
    lower(trim(email))         as email,
    upper(trim(country))       as country,
    created_at::date           as created_at
from {{ ref('raw_customers') }}
