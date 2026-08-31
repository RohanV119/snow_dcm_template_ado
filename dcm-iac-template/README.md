# Snowflake DCM + dbt Medallion IaC Template

Infrastructure-as-Code template for provisioning Snowflake environments and running a dbt medallion pipeline, managed end-to-end with Snowflake DCM Projects and Azure DevOps.

---

## What this template gives you

Deploying this template to an account provisions:

| Object | What it is |
|--------|-----------|
| `<PROJECT_DB>_<ENV>` database | Isolated database per environment |
| `RAW` schema | Seed data landing zone |
| `BRONZE` schema | dbt views — type-safe raw data |
| `SILVER` schema | dbt tables — enriched and joined |
| `GOLD` schema | dbt tables — aggregated business metrics |
| `DBT_PROJECTS` schema | Hosts the native dbt project object |
| `SECURITY` schema | Hosts network rules |
| `<WH_NAME>_<ENV>` warehouse | Compute for dbt workloads |
| Network rule | IP allowlist for the environment |
| Network policy | Applies the allowlist (assigned separately) |
| dbt project object | Registered as a native Snowflake object |
| Bronze → Silver → Gold models | Built via `EXECUTE DBT PROJECT` |

---

## Prerequisites

### Tools (install once on your machine)

```bash
# Snowflake CLI >= 3.17
pip install snowflake-cli
snow --version

# Verify
snow --version   # must show 3.17.x or higher
```

### Snowflake account requirements

You need one of the following per environment (can be the same account with different project names):

- A **management database and schema** that already exist — this is where the DCM project object lives. DCM cannot create its own parent containers.
- A **project owner role** with these grants:
  - `CREATE DATABASE ON ACCOUNT`
  - `CREATE WAREHOUSE ON ACCOUNT`
  - `CREATE NETWORK POLICY ON ACCOUNT`
  - `CREATE DCM PROJECT ON SCHEMA <MGMT_DB>.<MGMT_SCHEMA>`
- A **Snowflake CLI connection** configured per account (in `~/.snowflake/connections.toml`)

### Azure DevOps requirements (for CI/CD)

- An Azure DevOps project with pipeline permissions
- A **variable group** (see [Step 3: Azure DevOps setup](#step-3-azure-devops-setup))
- An Azure DevOps **environment** named `production` with an approval check configured

---

## File structure

```
dcm-iac-template/
│
├── manifest.yml                    ← Environment targets and Jinja templating variables
├── post_deploy.sql                 ← Runs after DCM deploy: assign network policy + dbt seed + dbt run
├── azure-pipelines.yml             ← Main CI/CD pipeline (DEV → TEST → PROD with approval gate)
├── azure-pipelines-pr.yml          ← PR validation pipeline (DEV only, dry-run)
├── .gitignore
│
├── pipeline/
│   └── steps/
│       ├── install-snow-cli.yml    ← Installs Snowflake CLI in the pipeline agent
│       ├── configure-connection.yml← Configures key-pair auth connection from secret variables
│       ├── dcm-plan-deploy.yml     ← Runs snow dcm plan then snow dcm deploy
│       ├── dbt-deploy.yml          ← Runs snow dbt deploy (registers/updates dbt project object)
│       ├── dbt-execute.yml         ← Runs EXECUTE DBT PROJECT seed + run
│       └── dbt-test.yml            ← Runs EXECUTE DBT PROJECT test
│
└── sources/                        ← Everything under sources/ is uploaded to Snowflake by DCM
    ├── definitions/
    │   ├── infrastructure.sql      ← DEFINE DATABASE, SCHEMAS, WAREHOUSE (Jinja templated)
    │   └── security.sql            ← DEFINE NETWORK RULE, DEFINE NETWORK POLICY (Jinja templated)
    ├── macros/                     ← Optional global Jinja macros shared across definition files
    └── dbt/
        └── <YOUR_DBT_PROJECT>/
            ├── dbt_project.yml
            ├── profiles.yml        ← Must be inside the project folder (not ~/.dbt/)
            ├── models/
            │   ├── bronze/         ← Views: type-safe raw data
            │   ├── silver/         ← Tables: joined and enriched
            │   └── gold/           ← Tables: aggregated KPIs
            ├── seeds/              ← CSV source data
            └── macros/
                └── generate_schema_name.sql  ← Ensures models write to BRONZE/SILVER/GOLD exactly
```

---

## Step 1: Fill in the placeholders

Replace all `<placeholder>` values in the files listed below. All other files (pipeline step templates, dbt models, macros) are already generic and do not need changes.

### `manifest.yml`

| Placeholder | Description | Example |
|-------------|-------------|---------|
| `<DEV_ACCOUNT_IDENTIFIER>` | Account identifier for DEV | `MYORG-MYACCOUNT_DEV` |
| `<TEST_ACCOUNT_IDENTIFIER>` | Account identifier for TEST | `MYORG-MYACCOUNT_TEST` |
| `<PROD_ACCOUNT_IDENTIFIER>` | Account identifier for PROD | `MYORG-MYACCOUNT_PROD` |
| `<MGMT_DB>` | Existing database that holds the DCM project object | `MYAPP_CONTROL` |
| `<MGMT_SCHEMA>` | Schema within MGMT_DB | `PROJECTS` |
| `<PROJECT_NAME>` | Base name for the DCM project object | `MYAPP` |
| `<PROJECT_OWNER_ROLE>` | Role that owns the DCM project | `DCM_DEPLOYER` |
| `<PROJECT_DB>` | Base name for the managed database | `MYAPP_DB` |
| `<WH_NAME>` | Base warehouse name | `MYAPP_WH` |
| `<PROD_WH_SIZE>` | Warehouse size for PROD | `MEDIUM` |
| `<NETWORK_RULE_NAME>` | Name of the network rule object | `MYAPP_NETWORK_RULE` |
| `<NETWORK_POLICY_NAME>` | Name of the network policy object | `MYAPP_NETWORK_POLICY` |
| `<DEV/TEST/PROD_ALLOWED_IP_*>` | CIDR ranges allowed per environment | `10.0.0.0/8` |
| `<DBT_PROJECT_NAME>` | Name of the dbt project Snowflake object | `MYAPP_DBT` |

> **Single account?** If deploying all three environments on the same Snowflake account, set the same `account_identifier` on all three targets and keep the unique `project_name` suffixes (`_DEV`, `_TEST`, no suffix for PROD).

### `sources/dbt/<YOUR_DBT_PROJECT>/profiles.yml`

Replace `env_var()` references with literal values for the deploy version, or keep `env_var()` and supply an `env.yml` for the template version. The `profiles.yml` must stay inside the dbt project folder — not in `~/.dbt/`.

| Field | Value |
|-------|-------|
| `account` | Your Snowflake account identifier |
| `user` | Snowflake user for dbt execution |
| `role` | Role with access to the project databases |
| `database` | Per-environment database name (e.g. `MYAPP_DB_DEV`) |
| `warehouse` | Per-environment warehouse (e.g. `MYAPP_WH_DEV`) |

### `post_deploy.sql`

Substitute `<PROJECT_DB>_<ENV_SUFFIX>`, `<DBT_PROJECT_NAME>`, and `<WH_NAME>_<ENV_SUFFIX>` with the literal values for your target environment. This file does not support Jinja.

### `azure-pipelines.yml` and `azure-pipelines-pr.yml`

| Placeholder | Description |
|-------------|-------------|
| `<VARIABLE_GROUP_NAME>` | Name of the Azure DevOps variable group |
| `<PROJECT_NAME>_cicd` | Name for the Snowflake CLI connection in the agent |
| `<DBT_PROJECT_NAME>` | dbt project object name (matches `profiles.yml` project name) |
| `<DBT_PROJECT_FOLDER>` | Path under `sources/dbt/` to the dbt project |
| `<PROJECT_DB>_DEV/TEST` | Database names per environment |
| `<WH_NAME>_DEV/TEST` | Warehouse names per environment |

---

## Step 2: One-time Snowflake setup

Run these commands once per account, before the first `snow dcm deploy`.

### 2a. Create the management schema (if it doesn't exist)

```sql
USE ROLE SYSADMIN;
CREATE DATABASE IF NOT EXISTS <MGMT_DB>;
CREATE SCHEMA  IF NOT EXISTS <MGMT_DB>.<MGMT_SCHEMA>;
```

### 2b. Grant required privileges to the project owner role

```sql
USE ROLE ACCOUNTADMIN;
GRANT CREATE DATABASE       ON ACCOUNT TO ROLE <PROJECT_OWNER_ROLE>;
GRANT CREATE WAREHOUSE      ON ACCOUNT TO ROLE <PROJECT_OWNER_ROLE>;
GRANT CREATE NETWORK POLICY ON ACCOUNT TO ROLE <PROJECT_OWNER_ROLE>;

USE ROLE SYSADMIN;
GRANT USAGE               ON DATABASE <MGMT_DB>               TO ROLE <PROJECT_OWNER_ROLE>;
GRANT USAGE               ON SCHEMA   <MGMT_DB>.<MGMT_SCHEMA>  TO ROLE <PROJECT_OWNER_ROLE>;
GRANT CREATE DCM PROJECT  ON SCHEMA   <MGMT_DB>.<MGMT_SCHEMA>  TO ROLE <PROJECT_OWNER_ROLE>;
GRANT CREATE STAGE        ON SCHEMA   <MGMT_DB>.<MGMT_SCHEMA>  TO ROLE <PROJECT_OWNER_ROLE>;
```

### 2c. Register DCM project objects (once per environment)

```bash
# DEV
snow dcm create <MGMT_DB>.<MGMT_SCHEMA>.<PROJECT_NAME>_DEV \
  --role <PROJECT_OWNER_ROLE> \
  -c <dev_connection>

# TEST
snow dcm create <MGMT_DB>.<MGMT_SCHEMA>.<PROJECT_NAME>_TEST \
  --role <PROJECT_OWNER_ROLE> \
  -c <test_connection>

# PROD
snow dcm create <MGMT_DB>.<MGMT_SCHEMA>.<PROJECT_NAME> \
  --role <PROJECT_OWNER_ROLE> \
  -c <prod_connection>
```

---

## Step 3: Azure DevOps setup (one-time)

### 3a. Create a Snowflake service account

In each target Snowflake account, create a dedicated CI/CD service user with key pair authentication:

```sql
USE ROLE USERADMIN;
CREATE USER <SERVICE_USER>
  DEFAULT_ROLE      = <PROJECT_OWNER_ROLE>
  DEFAULT_WAREHOUSE = <WH_NAME>
  COMMENT           = 'Azure DevOps CI/CD service account';

-- Generate an RSA key pair locally:
--   openssl genrsa -out snowflake_key.p8 2048
--   openssl rsa -in snowflake_key.p8 -pubout -out snowflake_key.pub
-- Then register the public key:
ALTER USER <SERVICE_USER>
  SET RSA_PUBLIC_KEY = '<paste_public_key_contents_here>';

USE ROLE SYSADMIN;
GRANT ROLE <PROJECT_OWNER_ROLE> TO USER <SERVICE_USER>;
```

### 3b. Create the Azure DevOps variable group

In Azure DevOps → Pipelines → Library → Variable groups, create a group named `<VARIABLE_GROUP_NAME>` with:

| Variable | Value | Secret? |
|----------|-------|---------|
| `SNOWFLAKE_ACCOUNT` | Your account identifier (e.g. `MYORG-MYACCOUNT_DEV`) | No |
| `SNOWFLAKE_USER` | The service account username | No |
| `SNOWFLAKE_PRIVATE_KEY` | Full contents of `snowflake_key.p8` (PEM format) | **Yes — lock this** |

### 3c. Create the `production` environment

In Azure DevOps → Pipelines → Environments:

1. Create environment named `production`
2. Add an **Approvals and checks** gate
3. Add your designated approvers (e.g. data engineering lead)

### 3d. Register the two pipelines

In Azure DevOps → Pipelines → New Pipeline:

1. Point to `azure-pipelines.yml` → name it `Medallion CI/CD`
2. Point to `azure-pipelines-pr.yml` → name it `Medallion PR Validation`

For the PR pipeline, go to **Branch policies** on `develop` and `main` and add `Medallion PR Validation` as a required build check.

---

## Step 4: First deployment (manual)

Run these once from your machine to deploy DEV end-to-end before the pipeline takes over.

```bash
# From the project root directory:

# 1. Dry-run — review what will be created
snow dcm plan --target DCM_DEV --role <PROJECT_OWNER_ROLE> -c <dev_connection>

# 2. Deploy infrastructure (DB, schemas, warehouse, network rule, network policy)
snow dcm deploy --target DCM_DEV --role <PROJECT_OWNER_ROLE> -c <dev_connection>

# 3. Register the dbt project as a native Snowflake object
snow dbt deploy <DBT_PROJECT_NAME> \
  --source sources/dbt/<YOUR_DBT_PROJECT> \
  --database <PROJECT_DB>_DEV \
  --schema   DBT_PROJECTS \
  --default-target dev \
  --role <PROJECT_OWNER_ROLE> \
  -c <dev_connection>

# 4. Load seed data + build bronze → silver → gold
snow sql -f post_deploy.sql --role <PROJECT_OWNER_ROLE> -c <dev_connection>
```

After this succeeds, push to `develop` and let the pipeline manage subsequent deployments.

---

## Day-to-day: engineer makes a dbt model change

```
1. git checkout -b feature/my-change
2. Edit a model in sources/dbt/<project>/models/
3. git push → open PR against develop

   Azure DevOps runs azure-pipelines-pr.yml:
     → DCM plan (dry-run, no changes applied)
     → dbt deploy (uploads changed model to DEV)
     → dbt run   (builds models in DEV)
     → dbt test  (runs schema tests — blocks merge if any fail)

4. PR reviewed and approved → merge to develop

   Azure DevOps runs azure-pipelines.yml:
     → Stage 1 DEV:  DCM deploy + dbt deploy + run + test  (auto)
     → Stage 2 TEST: DCM deploy + dbt deploy + run + test  (auto, after DEV)
     → Stage 3 PROD: ⏸ approval gate → deploy after approval (main branch only)

5. Release: merge develop → main
   → PROD stage runs after approval
```

---

## Day-to-day: engineer makes an infrastructure change

Same flow, but now the PR pipeline's **DCM plan** step shows the infrastructure diff — new schema, warehouse size change, updated network rule, etc. The plan output is visible in the Azure DevOps pipeline run log. No infrastructure changes are applied until the PR is merged and the main pipeline runs.

---

## Operational notes

### Network policy assignment
`DEFINE NETWORK POLICY` creates and manages the policy object. **Assigning** it to the account must be done outside DCM:

```sql
USE ROLE SECURITYADMIN;
ALTER ACCOUNT SET NETWORK_POLICY = <NETWORK_POLICY_NAME>_DEV;
-- To remove: ALTER ACCOUNT UNSET NETWORK_POLICY;
```

You cannot replace a network policy while it is assigned. To update the policy: unset it, redeploy, then reassign.

### Network rule immutability
`TYPE` and `MODE` on a `DEFINE NETWORK RULE` cannot be changed after creation. To change either: remove the `DEFINE` statement, run `snow dcm deploy` (drops the rule), then redefine it with the new value and deploy again.

### Faster iteration during development
Use `plan-delta` instead of a full plan to only evaluate definitions that changed:

```bash
snow dcm plan-delta --target DCM_DEV -c <dev_connection>
```

Always run a full `snow dcm plan` before deploying to TEST or PROD.

### Re-running dbt without infrastructure changes
If only dbt model data needs refreshing (no code changes), run `EXECUTE DBT PROJECT` directly:

```sql
EXECUTE DBT PROJECT <PROJECT_DB>_DEV.DBT_PROJECTS.<DBT_PROJECT_NAME> ARGS = 'run';
```

No `snow dcm deploy` or `snow dbt deploy` needed.

### Adding a scheduled dbt refresh
To run the pipeline on a schedule (e.g. nightly), add a Snowflake Task:

```sql
CREATE TASK <PROJECT_DB>_DEV.DBT_PROJECTS.RUN_MEDALLION_NIGHTLY
  WAREHOUSE = <WH_NAME>_DEV
  SCHEDULE  = 'USING CRON 0 6 * * * UTC'
AS
EXECUTE DBT PROJECT <PROJECT_DB>_DEV.DBT_PROJECTS.<DBT_PROJECT_NAME> ARGS = 'run';

ALTER TASK <PROJECT_DB>_DEV.DBT_PROJECTS.RUN_MEDALLION_NIGHTLY RESUME;
```

---

## Troubleshooting

| Error | Cause | Fix |
|-------|-------|-----|
| `Insufficient privileges to operate on schema 'PROJECTS'` | Role missing `CREATE DCM PROJECT` grant | Run Step 2b grants |
| `Invalid env.yml: unknown keys` | env.yml format is wrong | Use literal values in `profiles.yml` instead; remove env.yml |
| `environment 'dev' not found` | `EXECUTE DBT PROJECT ... ENVIRONMENT = 'dev'` requires env.yml | Drop the `ENVIRONMENT` clause; profiles.yml default target is used |
| `TYPE and MODE are immutable` | Trying to alter a network rule's type or mode | Remove `DEFINE`, deploy to drop, redefine with new values, deploy again |
| `Cannot replace policy while assigned` | Network policy is in use | `ALTER ACCOUNT UNSET NETWORK_POLICY`, redeploy, reassign |
| `syntax error ... unexpected '.'` | A `<placeholder>` left in a `.sql` definition file | Replace all `<placeholder>` patterns with real values or Jinja variables |
