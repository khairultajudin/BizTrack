-- ============================================================================
-- BIZTRACK PHASE 1P: HARDENED READ-ONLY PRODUCTION RLS, TRIGGER & GRANT INVENTORY
-- ============================================================================
-- STATUS: PREPARED & LOCALLY TESTED — NOT EXECUTED AGAINST PRODUCTION.
-- PURPOSE:
--   Inspect the complete live Row-Level Security (RLS) configuration,
--   full policy definitions (8-tuple baseline verification), table triggers,
--   SECURITY DEFINER functions, and privilege grants for:
--     1. public.branches
--     2. public.business_users
--     3. public.customers
--     4. public.groups
--     5. public.payments
--     6. storage.objects
--
-- PHASE 1P HARDENING IMPROVEMENTS (SECTION 3):
--   - Does NOT trust `policyname` alone.
--   - Explicitly inspects:
--       1. `permissive = 'PERMISSIVE'` vs `'RESTRICTIVE'`
--       2. `cmd = 'ALL'`
--       3. `roles` containing `'public'` (`'public'::name = ANY(roles)`)
--       4. Unexpected or tampered write policies on `public.business_users`
--       5. Unknown policy names
--       6. Expected policy names whose `cmd`, `roles`, `permissive`, `USING` (`qual`),
--          or `WITH CHECK` (`with_check`) definitions differ from the approved baseline
--   - Uses a default-deny (`ELSE 'MANUAL_REVIEW_REQUIRED'`) classification model:
--     a policy is only marked safe if all 8 attributes (`schemaname`, `tablename`,
--     `policyname`, `permissive`, `roles`, `cmd`, normalized `qual`, and normalized
--     `with_check`) exactly match the approved baseline for the current migration stage.
--
-- SAFETY GUARANTEE:
--   This script contains strictly read-only SELECT queries against PostgreSQL
--   system catalogs (`pg_class`, `pg_policies`, `pg_trigger`, `pg_proc`, and
--   `information_schema`). It performs zero writes or schema modifications.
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
-- 2. COMPLETE RAW RLS POLICY INVENTORY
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
-- 3A. HARDENED FULL-DEFINITION RLS POLICY & OR-BYPASS CONFLICT DETECTOR
--     Compares every live policy's complete 8-tuple definition against the
--     approved Migration 06 (pre-cutover) and Migration 07 (post-cutover)
--     baselines. Any uncertain policy returns MANUAL_REVIEW_REQUIRED.
-- ----------------------------------------------------------------------------
WITH migration_state AS (
  SELECT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'branches'
      AND c.relkind = 'r'
  ) AS mig07_applied
),
approved_policy_catalog (
  schemaname,
  tablename,
  policyname,
  baseline_stage,
  expected_permissive,
  expected_roles,
  expected_cmd,
  expected_qual_norm,
  expected_with_check_norm
) AS (
  VALUES
    -- ========================================================================
    -- 1. public.branches (Migration 07 Target Baseline)
    -- ========================================================================
    (
      'public', 'branches', 'Business admins can manage branches', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'ALL',
      'is_business_admin(business_id)',
      'is_business_admin(business_id)'
    ),
    (
      'public', 'branches', 'Business members can view branches', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = branches.business_id) AND (bu.user_id = auth.uid()) AND ((bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text])) OR ((bu.role = ''Staff''::text) AND (bu.branch_id IS NOT NULL) AND (bu.branch_id = branches.id)) OR ((bu.role = ''ReadOnly''::text) AND ((bu.branch_id IS NULL) OR (bu.branch_id = branches.id)))))))',
      '<NULL>'
    ),

    -- ========================================================================
    -- 2. public.business_users (Migration 03 Baseline + Migration 07 Hardening)
    -- ========================================================================
    (
      'public', 'business_users', 'Users can view users in their business', 'BOTH',
      'PERMISSIVE', ARRAY['public']::name[], 'SELECT',
      '(business_id IN ( SELECT user_businesses() AS user_businesses))',
      '<NULL>'
    ),
    (
      'public', 'business_users', 'Admins can update business user branch and role', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      'is_business_admin(business_id)',
      'is_business_admin(business_id)'
    ),
    (
      'public', 'business_users', 'Restrict business_users updates to admins', 'POST_MIG07',
      'RESTRICTIVE', ARRAY['authenticated']::name[], 'UPDATE',
      'is_business_admin(business_id)',
      'is_business_admin(business_id)'
    ),

    -- ========================================================================
    -- 3. public.customers (Migration 07 Target Baseline + Pre-Mig07 Legacy Drop)
    -- ========================================================================
    (
      'public', 'customers', 'Business members can view students', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      'has_branch_access(business_id, branch_id, false)',
      '<NULL>'
    ),
    (
      'public', 'customers', 'Business write users can insert students', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT',
      '<NULL>',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'customers', 'Business write users can update students', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      'has_branch_access(business_id, branch_id, true)',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'customers', 'Business write users can delete students', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      'has_branch_access(business_id, branch_id, true)',
      '<NULL>'
    ),
    (
      'public', 'customers', 'Users can access data in their business', 'PRE_MIG07_DROP',
      'PERMISSIVE', ARRAY['public']::name[], 'ALL',
      '(business_id IN ( SELECT user_businesses() AS user_businesses))',
      '<NULL>'
    ),

    -- ========================================================================
    -- 4. public.groups (Migration 07 Target Baseline + Pre-Mig07 Legacy Drop)
    -- ========================================================================
    (
      'public', 'groups', 'Business members can view classes', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      'has_branch_access(business_id, branch_id, false)',
      '<NULL>'
    ),
    (
      'public', 'groups', 'Business write users can insert classes', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT',
      '<NULL>',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'groups', 'Business write users can update classes', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      'has_branch_access(business_id, branch_id, true)',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'groups', 'Business write users can delete classes', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      'has_branch_access(business_id, branch_id, true)',
      '<NULL>'
    ),
    (
      'public', 'groups', 'Users can access data in their business', 'PRE_MIG07_DROP',
      'PERMISSIVE', ARRAY['public']::name[], 'ALL',
      '(business_id IN ( SELECT user_businesses() AS user_businesses))',
      '<NULL>'
    ),

    -- ========================================================================
    -- 5. public.payments (Migration 07 Target Baseline + Migration 06 Pre-Cutover)
    -- ========================================================================
    (
      'public', 'payments', 'Business members can view payments', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      'has_branch_access(business_id, branch_id, false)',
      '<NULL>'
    ),
    (
      'public', 'payments', 'Business write users can insert payments', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT',
      '<NULL>',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'payments', 'Business write users can update payments', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      'has_branch_access(business_id, branch_id, true)',
      'has_branch_access(business_id, branch_id, true)'
    ),
    (
      'public', 'payments', 'Business write users can delete payments', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      'has_branch_access(business_id, branch_id, true)',
      '<NULL>'
    ),
    (
      'public', 'payments', 'Business members can view payments', 'PRE_MIG07_REPLACE',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = payments.business_id) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text, ''ReadOnly''::text])))))',
      '<NULL>'
    ),
    (
      'public', 'payments', 'Business write users can insert payments', 'PRE_MIG07_REPLACE',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT',
      '<NULL>',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = payments.business_id) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text])))))'
    ),
    (
      'public', 'payments', 'Business write users can update payments', 'PRE_MIG07_REPLACE',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = payments.business_id) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text])))))',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = payments.business_id) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text])))))'
    ),
    (
      'public', 'payments', 'Business write users can delete payments', 'PRE_MIG07_REPLACE',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      '(EXISTS ( SELECT 1 FROM business_users bu WHERE ((bu.business_id = payments.business_id) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text])))))',
      '<NULL>'
    ),

    -- ========================================================================
    -- 6. storage.objects (Migration 06 + Migration 07 Hardened DELETE)
    -- ========================================================================
    (
      'storage', 'objects', 'Business users can view their business invoices', 'BOTH',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT',
      '((bucket_id = ''invoices''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text, ''ReadOnly''::text]))))) AND (EXISTS ( SELECT 1 FROM payments p WHERE (((p.id)::text = (storage.foldername(objects.name))[2]) AND ((p.business_id)::text = (storage.foldername(objects.name))[1])))))',
      '<NULL>'
    ),
    (
      'storage', 'objects', 'Business write users can upload business invoices', 'BOTH',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT',
      '<NULL>',
      '((bucket_id = ''invoices''::text) AND (lower(storage.extension(name)) = ''pdf''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text]))))) AND (EXISTS ( SELECT 1 FROM payments p WHERE (((p.id)::text = (storage.foldername(objects.name))[2]) AND ((p.business_id)::text = (storage.foldername(objects.name))[1])))))'
    ),
    (
      'storage', 'objects', 'Business write users can update business invoices', 'BOTH',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE',
      '((bucket_id = ''invoices''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text]))))) AND (EXISTS ( SELECT 1 FROM payments p WHERE (((p.id)::text = (storage.foldername(objects.name))[2]) AND ((p.business_id)::text = (storage.foldername(objects.name))[1])))))',
      '((bucket_id = ''invoices''::text) AND (lower(storage.extension(name)) = ''pdf''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text]))))) AND (EXISTS ( SELECT 1 FROM payments p WHERE (((p.id)::text = (storage.foldername(objects.name))[2]) AND ((p.business_id)::text = (storage.foldername(objects.name))[1])))))'
    ),
    (
      'storage', 'objects', 'Business write users can delete business invoices', 'POST_MIG07',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      '((bucket_id = ''invoices''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text]))))) AND (EXISTS ( SELECT 1 FROM payments p WHERE (((p.id)::text = (storage.foldername(objects.name))[2]) AND ((p.business_id)::text = (storage.foldername(objects.name))[1])))))',
      '<NULL>'
    ),
    (
      'storage', 'objects', 'Business write users can delete business invoices', 'PRE_MIG07_REPLACE',
      'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE',
      '((bucket_id = ''invoices''::text) AND (array_length(storage.foldername(name), 1) = 2) AND (EXISTS ( SELECT 1 FROM business_users bu WHERE (((bu.business_id)::text = (storage.foldername(objects.name))[1]) AND (bu.user_id = auth.uid()) AND (bu.role = ANY (ARRAY[''Creator''::text, ''Admin''::text, ''Staff''::text]))))))',
      '<NULL>'
    )
),
live_policies AS (
  SELECT
    p.schemaname,
    p.tablename,
    p.policyname,
    p.permissive,
    p.roles,
    p.cmd,
    p.qual,
    p.with_check,
    trim(regexp_replace(regexp_replace(COALESCE(p.qual, '<NULL>'), '\mpublic\.', '', 'g'), '\s+', ' ', 'g')) AS qual_norm,
    trim(regexp_replace(regexp_replace(COALESCE(p.with_check, '<NULL>'), '\mpublic\.', '', 'g'), '\s+', ' ', 'g')) AS with_check_norm,
    ms.mig07_applied
  FROM pg_policies p
  CROSS JOIN migration_state ms
  WHERE (p.schemaname = 'public' AND p.tablename IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
     OR (p.schemaname = 'storage' AND p.tablename = 'objects')
),
evaluated_policies AS (
  SELECT
    lp.*,
    b.baseline_stage,
    b.expected_permissive,
    b.expected_roles,
    b.expected_cmd,
    b.expected_qual_norm,
    b.expected_with_check_norm,
    (b.policyname IS NOT NULL) AS is_known_policy_name,
    (lp.permissive = 'PERMISSIVE') AS is_permissive,
    (lp.cmd = 'ALL') AS is_for_all,
    ('public'::name = ANY(lp.roles)) AS grants_to_public,
    (lp.schemaname = 'public' AND lp.tablename = 'business_users' AND lp.cmd IN ('ALL', 'INSERT', 'UPDATE', 'DELETE')) AS is_business_users_write,
    (
      b.policyname IS NOT NULL
      AND lp.permissive = b.expected_permissive
      AND lp.roles = b.expected_roles
      AND lp.cmd = b.expected_cmd
      AND lp.qual_norm = b.expected_qual_norm
      AND lp.with_check_norm = b.expected_with_check_norm
      AND (
        b.baseline_stage = 'BOTH'
        OR (lp.mig07_applied AND b.baseline_stage = 'POST_MIG07')
        OR (NOT lp.mig07_applied AND b.baseline_stage IN ('PRE_MIG07_REPLACE', 'PRE_MIG07_DROP', 'POST_MIG07'))
      )
    ) AS definition_matches_baseline,
    (
      b.policyname IS NOT NULL
      AND lp.permissive = b.expected_permissive
      AND lp.roles = b.expected_roles
      AND lp.cmd = b.expected_cmd
      AND lp.qual_norm = b.expected_qual_norm
      AND lp.with_check_norm = b.expected_with_check_norm
    ) AS raw_tuple_matches_any_stage
  FROM live_policies lp
  LEFT JOIN LATERAL (
    SELECT apc.*
    FROM approved_policy_catalog apc
    WHERE apc.schemaname = lp.schemaname
      AND apc.tablename = lp.tablename
      AND apc.policyname = lp.policyname
    ORDER BY
      -- Prefer exact full-tuple match first
      (
        apc.expected_permissive = lp.permissive
        AND apc.expected_roles = lp.roles
        AND apc.expected_cmd = lp.cmd
        AND apc.expected_qual_norm = lp.qual_norm
        AND apc.expected_with_check_norm = lp.with_check_norm
      ) DESC,
      -- Otherwise prefer the stage matching current database state (mig07_applied)
      (
        CASE
          WHEN lp.mig07_applied AND apc.baseline_stage IN ('POST_MIG07', 'BOTH') THEN 1
          WHEN NOT lp.mig07_applied AND apc.baseline_stage IN ('PRE_MIG07_REPLACE', 'PRE_MIG07_DROP', 'BOTH') THEN 1
          ELSE 0
        END
      ) DESC
    LIMIT 1
  ) b ON true
)
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  is_permissive,
  is_for_all,
  grants_to_public,
  is_business_users_write,
  is_known_policy_name,
  definition_matches_baseline,
  CASE
    -- ========================================================================
    -- 1. EXACT BASELINE MATCH FOR CURRENT MIGRATION STAGE
    -- ========================================================================
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'PASS_PRE_MIG07_LEGACY_TO_DROP'
    WHEN definition_matches_baseline AND baseline_stage IN ('POST_MIG07', 'BOTH', 'PRE_MIG07_REPLACE')
      THEN 'PASS_EXPECTED_BASELINE'

    -- ========================================================================
    -- 2. LEGACY PRE-MIG07 POLICY SURVIVED AFTER MIGRATION 07
    -- ========================================================================
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage IN ('PRE_MIG07_DROP', 'PRE_MIG07_REPLACE')
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'

    -- ========================================================================
    -- 3. KNOWN POLICY NAME WITH ALTERED / TAMPERED DEFINITION
    -- ========================================================================
    WHEN is_known_policy_name AND NOT definition_matches_baseline
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'

    -- ========================================================================
    -- 4. UNKNOWN POLICY ON storage.objects SCOPED TO A NON-INVOICES BUCKET
    --    Cannot be automatically verified as safe without human inspection.
    -- ========================================================================
    WHEN NOT is_known_policy_name
         AND schemaname = 'storage' AND tablename = 'objects'
         AND permissive = 'PERMISSIVE'
         AND cmd <> 'ALL'
         AND NOT grants_to_public
         AND (
           (qual_norm LIKE '%bucket_id =%' AND qual_norm NOT LIKE '%invoices%')
           OR (qual_norm = '<NULL>' AND with_check_norm LIKE '%bucket_id =%' AND with_check_norm NOT LIKE '%invoices%')
         )
      THEN 'MANUAL_REVIEW_REQUIRED'

    -- ========================================================================
    -- 5. CONFIRMED UNSAFE UNKNOWN POLICIES (WRITE ESCALATION / RESTRICTIVE /
    --    PUBLIC / FOR ALL / PERMISSIVE BYPASS)
    -- ========================================================================
    WHEN NOT is_known_policy_name AND (
      is_business_users_write
      OR NOT is_permissive
      OR grants_to_public
      OR is_for_all
      OR is_permissive
    )
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'

    -- ========================================================================
    -- 6. DEFAULT-DENY FALLBACK: NEVER SILENTLY CLASSIFY AS SAFE
    -- ========================================================================
    ELSE 'MANUAL_REVIEW_REQUIRED'
  END AS audit_verdict,
  CASE
    -- ========================================================================
    -- A. EXACT APPROVED BASELINE MATCHES
    -- ========================================================================
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'LEGACY_PRE_MIG07_FOR_ALL_PUBLIC_POLICY (DROPPED_BY_MIG07)'
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_REPLACE'
      THEN 'EXPECTED_PRE_MIG07_BASELINE_POLICY (REPLACED_BY_MIG07)'
    WHEN definition_matches_baseline AND schemaname = 'public' AND tablename = 'business_users'
         AND policyname = 'Users can view users in their business' AND grants_to_public
      THEN 'EXPECTED_BASELINE_POLICY (MIG03_SELECT_PUBLIC_ROLE_WITH_AUTH_UID_FILTER)'
    WHEN definition_matches_baseline
      THEN 'EXPECTED_BASELINE_POLICY'

    -- ========================================================================
    -- B. LEGACY PRE-MIG07 POLICY SURVIVED AFTER MIGRATION 07
    -- ========================================================================
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07'
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage = 'PRE_MIG07_REPLACE'
      THEN 'UNSAFE_PRE_MIG07_UNISOLATED_POLICY_SURVIVED_MIG07'

    -- ========================================================================
    -- C. EXPECTED POLICY NAME WITH TAMPERED / MISMATCHED DEFINITION
    -- ========================================================================
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND is_for_all AND expected_cmd <> 'ALL'
      THEN 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND grants_to_public AND NOT ('public'::name = ANY(expected_roles))
      THEN 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND permissive <> expected_permissive AND NOT is_permissive
      THEN 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_RESTRICTIVE'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND permissive <> expected_permissive AND is_permissive
      THEN 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_PERMISSIVE'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND is_business_users_write
      THEN 'UNSAFE_BUSINESS_USERS_WRITE_POLICY_TAMPERED'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND cmd <> expected_cmd
      THEN 'UNSAFE_EXPECTED_POLICY_CMD_MISMATCH'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND roles <> expected_roles
      THEN 'UNSAFE_EXPECTED_POLICY_ROLES_MISMATCH'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND qual_norm <> expected_qual_norm
      THEN 'UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH'
    WHEN is_known_policy_name AND NOT definition_matches_baseline AND with_check_norm <> expected_with_check_norm
      THEN 'UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH'

    -- ========================================================================
    -- D. UNKNOWN POLICY NAMES
    -- ========================================================================
    WHEN NOT is_known_policy_name AND is_business_users_write
      THEN 'UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY'
    WHEN NOT is_known_policy_name AND NOT is_permissive
      THEN 'UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY'
    WHEN NOT is_known_policy_name AND grants_to_public
      THEN 'UNSAFE_POLICY_GRANTED_TO_PUBLIC'
    WHEN NOT is_known_policy_name AND is_permissive AND is_for_all
      THEN 'UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY'
    WHEN NOT is_known_policy_name
         AND schemaname = 'storage' AND tablename = 'objects'
         AND is_permissive
         AND NOT is_for_all
         AND NOT grants_to_public
         AND (
           (qual_norm LIKE '%bucket_id =%' AND qual_norm NOT LIKE '%invoices%')
           OR (qual_norm = '<NULL>' AND with_check_norm LIKE '%bucket_id =%' AND with_check_norm NOT LIKE '%invoices%')
         )
      THEN 'MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)'
    WHEN NOT is_known_policy_name AND is_permissive AND cmd = 'SELECT'
      THEN 'UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY'
    WHEN NOT is_known_policy_name AND is_permissive AND cmd IN ('INSERT', 'UPDATE', 'DELETE')
      THEN 'UNSAFE_UNKNOWN_PERMISSIVE_WRITE_POLICY'

    -- ========================================================================
    -- E. DEFAULT-DENY FALLBACK
    -- ========================================================================
    ELSE 'MANUAL_REVIEW_REQUIRED'
  END AS audit_classification,
  COALESCE(
    NULLIF(
      array_to_string(
        ARRAY_REMOVE(
          ARRAY[
            CASE WHEN NOT is_known_policy_name THEN 'UNKNOWN_POLICY_NAME' END,
            CASE WHEN NOT is_known_policy_name AND EXISTS (
              SELECT 1 FROM approved_policy_catalog apc2 WHERE apc2.policyname = evaluated_policies.policyname
            ) THEN 'REUSED_EXPECTED_NAME_ON_WRONG_TABLE' END,
            CASE WHEN is_known_policy_name AND permissive <> expected_permissive
              THEN format('PERMISSIVE_MISMATCH(expected=%s,actual=%s)', expected_permissive, permissive) END,
            CASE WHEN is_known_policy_name AND cmd <> expected_cmd
              THEN format('CMD_MISMATCH(expected=%s,actual=%s)', expected_cmd, cmd) END,
            CASE WHEN is_known_policy_name AND roles <> expected_roles
              THEN format('ROLES_MISMATCH(expected=%s,actual=%s)', expected_roles::text, roles::text) END,
            CASE WHEN is_known_policy_name AND qual_norm <> expected_qual_norm
              THEN 'USING_EXPRESSION_MISMATCH' END,
            CASE WHEN is_known_policy_name AND with_check_norm <> expected_with_check_norm
              THEN 'WITH_CHECK_EXPRESSION_MISMATCH' END,
            CASE WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage IN ('PRE_MIG07_DROP', 'PRE_MIG07_REPLACE')
              THEN 'STALE_PRE_MIG07_POLICY_ACTIVE_POST_MIG07' END,
            CASE WHEN is_for_all AND (NOT is_known_policy_name OR expected_cmd <> 'ALL' OR baseline_stage = 'PRE_MIG07_DROP')
              THEN 'BROAD_FOR_ALL_COMMAND' END,
            CASE WHEN grants_to_public AND NOT (definition_matches_baseline AND baseline_stage = 'BOTH')
              THEN 'GRANTED_TO_PUBLIC_ROLE' END,
            CASE WHEN is_business_users_write AND NOT definition_matches_baseline
              THEN 'UNAUTHORIZED_BUSINESS_USERS_WRITE' END,
            CASE WHEN NOT is_permissive AND NOT definition_matches_baseline
              THEN 'UNEXPECTED_RESTRICTIVE_POLICY' END
          ],
          NULL
        ),
        '; '
      ),
      ''
    ),
    'NONE'
  ) AS violation_flags,
  qual AS actual_using_expression,
  with_check AS actual_with_check_expression,
  expected_qual_norm AS expected_using_normalized,
  expected_with_check_norm AS expected_with_check_normalized
FROM evaluated_policies
ORDER BY
  CASE
    WHEN definition_matches_baseline THEN 2
    ELSE 0
  END,
  schemaname,
  tablename,
  policyname;

-- ----------------------------------------------------------------------------
-- 3B. MISSING APPROVED BASELINE POLICY DETECTOR
--     Verifies that no required baseline policy for the current stage
--     (Pre-Migration 07 or Post-Migration 07) has been dropped or omitted.
-- ----------------------------------------------------------------------------
WITH migration_state AS (
  SELECT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'branches'
      AND c.relkind = 'r'
  ) AS mig07_applied
),
required_stage_policies (schemaname, tablename, policyname, required_stage, expected_permissive, expected_roles, expected_cmd) AS (
  VALUES
    ('public', 'branches', 'Business admins can manage branches', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'ALL'),
    ('public', 'branches', 'Business members can view branches', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('public', 'business_users', 'Users can view users in their business', 'BOTH', 'PERMISSIVE', ARRAY['public']::name[], 'SELECT'),
    ('public', 'business_users', 'Admins can update business user branch and role', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'business_users', 'Restrict business_users updates to admins', 'POST_MIG07', 'RESTRICTIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'customers', 'Business members can view students', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('public', 'customers', 'Business write users can insert students', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT'),
    ('public', 'customers', 'Business write users can update students', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'customers', 'Business write users can delete students', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE'),
    ('public', 'groups', 'Business members can view classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('public', 'groups', 'Business write users can insert classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT'),
    ('public', 'groups', 'Business write users can update classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'groups', 'Business write users can delete classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE'),
    ('public', 'payments', 'Business members can view payments', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('public', 'payments', 'Business write users can insert payments', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT'),
    ('public', 'payments', 'Business write users can update payments', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'payments', 'Business write users can delete payments', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE'),
    ('storage', 'objects', 'Business users can view their business invoices', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('storage', 'objects', 'Business write users can upload business invoices', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT'),
    ('storage', 'objects', 'Business write users can update business invoices', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('storage', 'objects', 'Business write users can delete business invoices', 'BOTH', 'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE')
)
SELECT
  rsp.schemaname,
  rsp.tablename,
  rsp.policyname,
  rsp.required_stage,
  rsp.expected_permissive,
  rsp.expected_roles,
  rsp.expected_cmd,
  CASE
    WHEN p.policyname IS NULL THEN 'MISSING_REQUIRED_BASELINE_POLICY'
    ELSE 'PRESENT'
  END AS presence_status
FROM required_stage_policies rsp
CROSS JOIN migration_state ms
LEFT JOIN pg_policies p
  ON p.schemaname = rsp.schemaname
 AND p.tablename = rsp.tablename
 AND p.policyname = rsp.policyname
WHERE (rsp.required_stage = 'BOTH' OR (ms.mig07_applied AND rsp.required_stage = 'POST_MIG07'))
  AND p.policyname IS NULL
ORDER BY rsp.schemaname, rsp.tablename, rsp.policyname;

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
