-- =============================================================
-- security.sql
-- Defines network rules and network policies.
--
-- Supported as of DCM Projects Preview (July 2026).
-- Reference: https://docs.snowflake.com/en/release-notes/2026/other/2026-07-16-dcm-projects-new-capabilities
--
-- Limitations to be aware of:
--   * DEFINE NETWORK RULE: TYPE and MODE are IMMUTABLE after creation.
--     To change either property, remove the DEFINE statement, deploy
--     to drop the rule, then redefine it with the new value.
--   * DEFINE NETWORK POLICY: You cannot replace a policy while it is
--     assigned to an account, user, or security integration. Unassign
--     the policy first, then redeploy, then reassign.
--   * Assigning the policy to an account/user/integration must be done
--     OUTSIDE of DCM. See post_deploy.sql for the ALTER ACCOUNT command.
-- =============================================================

-- -------------------------------------------------------------
-- Network Rules
-- One rule per environment, scoped to INGRESS (inbound connections).
-- The allowed_ips list is defined per environment in manifest.yml.
-- network_rule_name and network_policy_name are set in manifest.yml.
-- -------------------------------------------------------------
DEFINE NETWORK RULE {{db_name}}{{env_suffix}}.SECURITY.{{network_rule_name}}{{env_suffix}}
    TYPE       = IPV4
    VALUE_LIST = (
        {% for ip in allowed_ips %}'{{ip}}'{% if not loop.last %}, {% endif %}{% endfor %}
    )
    MODE    = INGRESS
    COMMENT = 'Allowed ingress IP ranges for {{env_suffix}} environment';

-- -------------------------------------------------------------
-- Network Policies
-- References the network rule defined above by fully qualified name.
-- After first deploy, run post_deploy.sql to assign to the account.
-- -------------------------------------------------------------
DEFINE NETWORK POLICY {{network_policy_name}}{{env_suffix}}
    ALLOWED_NETWORK_RULE_LIST = (
        '{{db_name}}{{env_suffix}}.SECURITY.{{network_rule_name}}{{env_suffix}}'
    )
    COMMENT = 'Network access policy for {{env_suffix}} environment';
