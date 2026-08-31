-- =============================================================
-- infrastructure.sql
-- Provisions the project database, medallion schemas, compute
-- warehouse, and the schema that hosts the dbt project object.
--
-- Jinja variables are resolved from manifest.yml templating configs.
-- Schema layout mirrors the medallion dbt project in sources/dbt/.
-- =============================================================

-- -------------------------------------------------------------
-- Database
-- NOTE: This database is different from the MGMT_DB that hosts
--       the DCM project object. DCM cannot define its own parent
--       database/schema — MGMT_DB must already exist.
-- -------------------------------------------------------------
DEFINE DATABASE {{db_name}}{{env_suffix}}
    COMMENT = 'Project database for the {{env_suffix}} environment';

-- -------------------------------------------------------------
-- Medallion schemas  (aligned with dbt layer configs)
-- -------------------------------------------------------------

-- dbt seed data (raw CSVs loaded by `dbt seed`)
DEFINE SCHEMA {{db_name}}{{env_suffix}}.RAW
    COMMENT = 'Raw seed data — source CSV loads from dbt seed';

-- dbt bronze layer (views, minimal casting)
DEFINE SCHEMA {{db_name}}{{env_suffix}}.BRONZE
    COMMENT = 'Bronze layer — type-safe views over raw seed data';

-- dbt silver layer (joined/cleaned tables)
DEFINE SCHEMA {{db_name}}{{env_suffix}}.SILVER
    COMMENT = 'Silver layer — enriched and joined tables';

-- dbt gold layer (aggregated business metrics, BI-ready)
DEFINE SCHEMA {{db_name}}{{env_suffix}}.GOLD
    WITH MANAGED ACCESS
    COMMENT = 'Gold layer — aggregated KPIs ready for BI consumption';

-- Schema that holds the deployed dbt project object
DEFINE SCHEMA {{db_name}}{{env_suffix}}.DBT_PROJECTS
    COMMENT = 'Registry for Snowflake-native dbt project objects';

-- Governance objects (network rules, policies)
DEFINE SCHEMA {{db_name}}{{env_suffix}}.SECURITY
    COMMENT = 'Security and governance objects (network rules, policies)';

-- -------------------------------------------------------------
-- Warehouse
-- INITIALLY_SUSPENDED is immutable after creation — set once here.
-- WAREHOUSE_SIZE and AUTO_SUSPEND are driven by env config.
-- -------------------------------------------------------------
DEFINE WAREHOUSE {{wh_name}}{{env_suffix}}
WITH
    WAREHOUSE_SIZE      = '{{wh_size}}'
    AUTO_SUSPEND        = {{wh_auto_suspend}}
    AUTO_RESUME         = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Compute warehouse for {{env_suffix}} (dbt + analytics workloads)';
