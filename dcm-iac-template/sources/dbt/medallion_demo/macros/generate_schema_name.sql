/*
  generate_schema_name.sql
  Override dbt's default schema-naming behaviour so that model-level
  `+schema` config values are used verbatim (e.g. BRONZE → BRONZE,
  not <target_schema>_BRONZE).

  Without this macro, dbt appends the custom schema to the target
  schema, producing names like RAW_BRONZE — which does not match the
  DCM-provisioned schemas.
*/
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema | trim | upper }}
    {%- else -%}
        {{ custom_schema_name | trim | upper }}
    {%- endif -%}
{%- endmacro %}
