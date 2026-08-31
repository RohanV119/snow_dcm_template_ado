-- =============================================================
-- post_deploy.sql
-- Runs automatically AFTER `snow dcm deploy` completes.
--
-- WARNING: This file does NOT support Jinja templating.
--          All values must be literal. For multi-environment CI/CD,
--          substitute <placeholders> using shell variable expansion
--          or your pipeline tool before passing to `snow sql -f`.
--
-- Usage:
--   snow sql -f post_deploy.sql -c <connection>
--
-- Full deployment order:
--   1. snow dcm deploy            (provisions DB, schemas, warehouse, network policy)
--   2. this file runs             (assigns network policy, deploys dbt, seeds + runs models)
-- =============================================================

-- =============================================================
-- Step 1: Assign the network policy to the account.
--
-- Replace <NETWORK_POLICY_NAME>_<ENV_SUFFIX> with the deployed
-- policy name, e.g. MY_POLICY_DEV, MY_POLICY_TEST, MY_POLICY.
--
-- NOTE: You cannot replace a policy while it is assigned.
-- If redeploying an updated policy, unset it first:
--   ALTER ACCOUNT UNSET NETWORK_POLICY;
-- then redeploy DCM, then re-run this file.
-- =============================================================
USE ROLE SECURITYADMIN;

ALTER ACCOUNT SET NETWORK_POLICY = <NETWORK_POLICY_NAME>_<ENV_SUFFIX>;

-- To assign to a specific user instead of the whole account:
-- ALTER USER <USERNAME> SET NETWORK_POLICY = <NETWORK_POLICY_NAME>_<ENV_SUFFIX>;

-- =============================================================
-- Step 2: Deploy the dbt project into Snowflake (CLI command).
--
-- Run this command from the project root BEFORE running this file.
-- The dbt project is co-located in sources/dbt/medallion_demo/.
-- The target schema (DBT_PROJECTS) is provisioned by DCM above.
--
-- Replace:
--   <PROJECT_DB>_<ENV_SUFFIX>  e.g. MYAPP_DB_DEV
--   <connection>               your named Snowflake CLI connection
--
-- Command:
--   snow dbt deploy MEDALLION_DEMO \
--     --source sources/dbt/medallion_demo \
--     --database <PROJECT_DB>_<ENV_SUFFIX> \
--     --schema   DBT_PROJECTS \
--     --default-env <env> \
--     -c <connection>
--
-- Re-run the same command to update (creates a new VERSION$N).
-- =============================================================

-- =============================================================
-- Step 3: Run dbt seed — loads CSV files into the RAW schema.
--
-- ENVIRONMENT must match an output name in profiles.yml:
--   dev | test | prod
-- =============================================================
USE ROLE <PROJECT_OWNER_ROLE>;

EXECUTE DBT PROJECT <PROJECT_DB>_<ENV_SUFFIX>.DBT_PROJECTS.MEDALLION_DEMO
    ARGS        = 'seed'
    ENVIRONMENT = '<env>';           -- 'dev', 'test', or 'prod'

-- =============================================================
-- Step 4: Run dbt models — materialises bronze → silver → gold.
--
-- dbt resolves the DAG automatically:
--   bronze views   → silver_orders_enriched table
--   silver table   → gold_daily_sales, gold_customer_ltv tables
-- =============================================================

EXECUTE DBT PROJECT <PROJECT_DB>_<ENV_SUFFIX>.DBT_PROJECTS.MEDALLION_DEMO
    ARGS        = 'run'
    ENVIRONMENT = '<env>';           -- 'dev', 'test', or 'prod'

-- =============================================================
-- Optional: run dbt tests after models are built.
-- =============================================================
-- EXECUTE DBT PROJECT <PROJECT_DB>_<ENV_SUFFIX>.DBT_PROJECTS.MEDALLION_DEMO
--     ARGS        = 'test'
--     ENVIRONMENT = '<env>';
