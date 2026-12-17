-- ============================================================================
-- BIZTRACK PHASE 1O: READ-ONLY PRODUCTION RLS, TRIGGER & GRANT INVENTORY
-- ============================================================================
-- STATUS: PREPARED ONLY — NOT EXECUTED AGAINST PRODUCTION.
-- PURPOSE:
--   Inspect the complete live Row-Level Security (RLS) configuration,
--   table triggers, SECURITY DEFINER functions, and privilege grants for:
--     1. public.branches
--     2. public.business_users
--     3. public.customers
--     4. public.groups
--     5. public.payments
--     6. storage.objects
--
-- SAFETY GUARANTEE:
--   This script contains strictly read-only SELECT queries against PostgreSQL
--   system catalogs (pg_class, pg_policies, pg_trigger, pg_proc, and
--   information_schema). It performs zero writes or schema modifications.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. TABLE EXISTENCE & RLS ENABLED / FORCED STATUS
-- ----------------------------------------------------------------------------
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced,
  pg_get_userbyid(c.relowner) AS table_owner
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE (n.nspname = 'public' AND c.relname IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
   OR (n.nspname = 'storage' AND c.relname = 'objects')
ORDER BY n.nspname, c.relname;

-- ----------------------------------------------------------------------------
-- 2. COMPLETE RLS POLICY INVENTORY
--    Includes policy name, command, roles, permissive/restrictive mode,
--    USING expression (qual), and WITH CHECK expression (with_check).
-- ----------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  policyname,
  permissive AS permissive_or_restrictive,
  roles,
  cmd AS command,
  qual AS using_expression,
  with_check AS with_check_expression
FROM pg_policies
WHERE (schemaname = 'public' AND tablename IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
   OR (schemaname = 'storage' AND tablename = 'objects')
ORDER BY schemaname, tablename, cmd, policyname;

-- ----------------------------------------------------------------------------
-- 3. UNKNOWN LEGACY POLICY & OR-BYPASS CONFLICT DETECTOR
--    Flags any policy on the target tables that is NOT part of the expected
--    pre-migration (Migration 06) or post-migration (Migration 07) baseline,
--    or any broad FOR ALL / TO public policy that could cause an OR-bypass.
-- ----------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  CASE
    WHEN policyname = 'Users can access data in their business'
      THEN 'LEGACY_BROAD_POLICY (Must be dropped on customers/groups/payments/business_users by Migration 07)'
    WHEN schemaname = 'public' AND tablename = 'business_users' AND cmd IN ('ALL', 'UPDATE', 'INSERT', 'DELETE')
         AND policyname NOT IN (
           'Admins can update business user branch and role',
           'Restrict business_users updates to admins'
         )
      THEN 'POTENTIAL_ESCALATION_CONFLICT (Unexpected write policy on business_users)'
    WHEN policyname NOT IN (
      -- Expected public.branches policies
      'Business members can view branches',
      'Business admins can manage branches',
      -- Expected public.business_users policies
      'Users can view users in their business',
      'Admins can update business user branch and role',
      'Restrict business_users updates to admins',
      -- Expected public.customers policies
      'Business members can view students',
      'Business write users can insert students',
      'Business write users can update students',
      'Business write users can delete students',
      -- Expected public.groups policies
      'Business members can view classes',
      'Business write users can insert classes',
      'Business write users can update classes',
      'Business write users can delete classes',
      -- Expected public.payments policies
      'Business members can view payments',
      'Business write users can insert payments',
      'Business write users can update payments',
      'Business write users can delete payments',
      -- Expected storage.objects invoice policies
      'Business users can view their business invoices',
      'Business write users can upload business invoices',
      'Business write users can update business invoices',
      'Business write users can delete business invoices'
    )
      THEN 'UNKNOWN_POLICY_REQUIRES_REVIEW'
    ELSE 'EXPECTED_POLICY'
  END AS audit_classification,
  qual AS using_expression,
  with_check AS with_check_expression
FROM pg_policies
WHERE (schemaname = 'public' AND tablename IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
   OR (schemaname = 'storage' AND tablename = 'objects')
ORDER BY audit_classification DESC, schemaname, tablename, policyname;

-- ----------------------------------------------------------------------------
-- 4. TABLE TRIGGERS & TRIGGER FUNCTIONS INVENTORY
--    Inspects firing timing, events, function owner, SECURITY DEFINER status,
--    and pinned search_path configuration.
-- ----------------------------------------------------------------------------
SELECT
  n.nspname AS table_schema,
  c.relname AS table_name,
  t.tgname AS trigger_name,
  CASE t.tgenabled
    WHEN 'O' THEN 'ENABLED'
    WHEN 'D' THEN 'DISABLED'
    WHEN 'R' THEN 'REPLICA'
    WHEN 'A' THEN 'ALWAYS'
  END AS trigger_status,
  pg_get_triggerdef(t.oid, true) AS trigger_definition,
  p.proname AS function_name,
  pg_get_userbyid(p.proowner) AS function_owner,
  p.prosecdef AS is_security_definer,
  p.proconfig AS function_config_settings
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
WHERE NOT t.tgisinternal
  AND (
    (n.nspname = 'public' AND c.relname IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
    OR (n.nspname = 'storage' AND c.relname = 'objects')
  )
ORDER BY n.nspname, c.relname, t.tgname;

-- ----------------------------------------------------------------------------
-- 5. SECURITY DEFINER HELPER FUNCTIONS INVENTORY
-- ----------------------------------------------------------------------------
SELECT
  n.nspname AS function_schema,
  p.proname AS function_name,
  pg_get_function_identity_arguments(p.oid) AS arguments,
  pg_get_userbyid(p.proowner) AS owner,
  p.prosecdef AS is_security_definer,
  p.provolatile AS volatility,
  p.proconfig AS search_path_config,
  p.proacl AS access_privileges
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN (
    'user_businesses',
    'is_business_admin',
    'has_branch_access',
    'protect_business_users_immutability',
    'check_student_class_branch',
    'enforce_operational_branch_id',
    'create_business',
    'handle_new_user'
  )
ORDER BY p.proname;

-- ----------------------------------------------------------------------------
-- 6. TABLE-LEVEL PRIVILEGE GRANTS INVENTORY
-- ----------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  grantee,
  string_agg(privilege_type, ', ' ORDER BY privilege_type) AS granted_privileges,
  bool_or(is_grantable = 'YES') AS is_grantable
FROM information_schema.role_table_grants
WHERE (table_schema = 'public' AND table_name IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
   OR (table_schema = 'storage' AND table_name = 'objects')
GROUP BY table_schema, table_name, grantee
ORDER BY table_schema, table_name, grantee;
