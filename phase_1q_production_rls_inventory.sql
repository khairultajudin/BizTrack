-- ============================================================================
-- BIZTRACK PHASE 1Q/1R: HARDENED READ-ONLY PRODUCTION TARGET, RLS, TRIGGER & GRANT INVENTORY
-- ============================================================================
-- STATUS: PREPARED & LOCALLY TESTED — NOT EXECUTED AGAINST PRODUCTION.
--
-- CONFIRMED PRODUCTION TARGET:
--   - Account Name:           NORHANA ABDUL RANI
--   - Email:                  akademikmega.admin@gmail.com
--   - Supabase Auth User ID:  d2b660bf-10d3-4d94-94ec-0b8f6e0908e6
--   - Supabase Business ID:   978d2b0c-6a2b-4c28-9000-71dc23f96781
--   - Business Name:          PUSAT TUISYEN AKADEMIK MEGA
--   - Supabase Project Ref:   vzbazjzxonbkfpjljjdq
--
-- PROTECTED WORKSPACE (DO NOT MODIFY):
--   - Supabase Business ID:   ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad (Akademik Mega)
--
-- PHASE 1R STATIC AUDIT & DETECTOR HARDENING IMPROVEMENTS:
--   1. Section 0 Unambiguous Single-Row-Per-Business Aggregation:
--      Aggregates `Creator` memberships per business (`creator_count`, `creator_user_ids`,
--      `creator_full_names`, `creator_profile_emails`). If multiple `Creator` rows exist
--      (`creator_count <> 1`), `matches_confirmed_target_identity` evaluates to `false`
--      and `target_identity_verdict` returns `'FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED'`.
--   2. Hardened 4-Marker Migration-State Detector (Section 1, Section 3A, Section 3B):
--      Distinguishes expected vs unexpected `branch_id` columns, expected-signature vs
--      overloaded/ambiguous functions (`mig07_total_named_function_count <> mig07_exact_function_count`),
--      and expected-table/enabled vs misplaced/duplicate/disabled triggers
--      (`mig07_total_named_trigger_count <> mig07_exact_trigger_count`).
--      Any missing, duplicate, overloaded, or misplaced object forces
--      `migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE'` (`FAIL_INCONSISTENT_MIGRATION_STATE`).
--   3. Catalog-Based ACL Inspection (`aclexplode(p.proacl)`):
--      Replaces `has_function_privilege('public', p.oid, 'EXECUTE')` with direct catalog
--      inspection of `p.proacl` (`grantee = 0::oid` for `PUBLIC` and `'authenticated'::regrole`
--      for `authenticated`) so pseudo-role `PUBLIC` checks are 100% immune to any user named `"public"`.
--   4. Required-Function Catalog Left-Join & Strict Whitelist Body Verification (Section 5):
--      Left-joins a 5-row `expected_mig07_functions` catalog against `pg_proc` to detect
--      missing functions (`FAIL_MISSING_REQUIRED_MIG07_FUNCTION`) and overloaded/duplicate
--      function names (`FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY`), and requires positive
--      branch-unfiltered `EXISTS (SELECT 1 FROM public.branches ... WHERE ... business_id = ...)`
--      whitelist matches alongside negative `is_active` blacklist checks.
--
-- SAFETY GUARANTEE:
--   This script contains strictly read-only SELECT queries. It performs zero writes,
--   zero temporary tables, zero DDL, and zero dynamic SQL.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 0. READ-ONLY TARGET WORKSPACE & PROTECTED WORKSPACE SCOPE AUDIT
--    Produces exactly 1 row per business (`public.businesses`) and explicitly
--    detects missing or duplicate `Creator` rows (`creator_count <> 1`).
-- ----------------------------------------------------------------------------
WITH creator_summary AS (
  SELECT
    bu.business_id,
    COUNT(*) AS creator_count,
    ARRAY_AGG(bu.user_id ORDER BY bu.user_id) AS creator_user_ids,
    STRING_AGG(COALESCE(pr.full_name, '<NULL>'), '; ' ORDER BY bu.user_id) AS creator_full_names,
    STRING_AGG(COALESCE(pr.email, '<NULL>'), '; ' ORDER BY bu.user_id) AS creator_profile_emails
  FROM public.business_users bu
  LEFT JOIN public.profiles pr ON pr.id = bu.user_id
  WHERE bu.role = 'Creator'
  GROUP BY bu.business_id
)
SELECT
  b.id AS business_id,
  b.name AS business_name,
  CASE
    WHEN b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid THEN 'PRODUCTION_TARGET'
    WHEN b.id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid THEN 'PROTECTED_WORKSPACE_DO_NOT_MODIFY'
    ELSE 'OTHER_NON_TARGET_WORKSPACE'
  END AS workspace_classification,
  COALESCE(cs.creator_count, 0) AS creator_count,
  CASE
    WHEN COALESCE(cs.creator_count, 0) = 1 THEN cs.creator_user_ids[1]
    ELSE NULL
  END AS creator_user_id,
  cs.creator_user_ids,
  cs.creator_full_names AS creator_full_name,
  cs.creator_profile_emails AS creator_profile_email,
  (
    b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid
    AND b.name = 'PUSAT TUISYEN AKADEMIK MEGA'
    AND COALESCE(cs.creator_count, 0) = 1
    AND cs.creator_user_ids = ARRAY['d2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid]
  ) AS matches_confirmed_target_identity,
  CASE
    WHEN b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid THEN
      CASE
        WHEN COALESCE(cs.creator_count, 0) = 0 THEN 'FAIL_MISSING_CREATOR_RECORD'
        WHEN COALESCE(cs.creator_count, 0) > 1 THEN 'FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED'
        WHEN b.name <> 'PUSAT TUISYEN AKADEMIK MEGA' THEN 'FAIL_TARGET_BUSINESS_NAME_MISMATCH'
        WHEN cs.creator_user_ids <> ARRAY['d2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid] THEN 'FAIL_TARGET_CREATOR_UID_MISMATCH'
        ELSE 'PASS_CONFIRMED_PRODUCTION_TARGET'
      END
    WHEN b.id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid THEN
      CASE
        WHEN COALESCE(cs.creator_count, 0) <> 1 THEN 'MANUAL_REVIEW_REQUIRED_CREATOR_ANOMALY'
        ELSE 'PASS_PROTECTED_WORKSPACE_IDENTIFIED'
      END
    ELSE
      CASE
        WHEN COALESCE(cs.creator_count, 0) <> 1 THEN 'MANUAL_REVIEW_REQUIRED_CREATOR_ANOMALY'
        ELSE 'PASS_NON_TARGET_WORKSPACE_IDENTIFIED'
      END
  END AS target_identity_verdict,
  (SELECT COUNT(*) FROM public.business_users bu WHERE bu.business_id = b.id) AS total_members,
  (SELECT COUNT(*) FROM public.groups g WHERE g.business_id = b.id) AS total_classes,
  (SELECT COUNT(*) FROM public.customers c WHERE c.business_id = b.id) AS total_students,
  (SELECT COUNT(*) FROM public.payments p WHERE p.business_id = b.id) AS total_payments
FROM public.businesses b
LEFT JOIN creator_summary cs ON cs.business_id = b.id
ORDER BY
  CASE
    WHEN b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid THEN 1
    WHEN b.id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid THEN 2
    ELSE 3
  END,
  b.created_at;

-- ----------------------------------------------------------------------------
-- 1. TABLE EXISTENCE, RLS ENABLED / FORCED STATUS & COMPOSITE MIGRATION STATE
-- ----------------------------------------------------------------------------
WITH structural_markers AS (
  SELECT
    EXISTS (
      SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'public' AND c.relname = 'branches' AND c.relkind = 'r'
    ) AS has_branches_table,
    (
      SELECT COUNT(*) FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name IN ('business_users', 'customers', 'groups', 'payments')
        AND column_name = 'branch_id'
        AND data_type = 'uuid'
    ) AS branch_id_column_count,
    (
      SELECT COUNT(*) FROM information_schema.columns
      WHERE table_schema = 'public'
        AND column_name = 'branch_id'
        AND (table_name NOT IN ('business_users', 'customers', 'groups', 'payments') OR data_type <> 'uuid')
    ) AS unexpected_branch_id_column_count,
    (
      SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
        AND (p.proname, pg_get_function_identity_arguments(p.oid)) IN (
          ('is_business_admin', 'p_business_id uuid'),
          ('has_branch_access', 'p_business_id uuid, p_record_branch_id uuid, p_require_write boolean'),
          ('protect_business_users_immutability', ''),
          ('check_student_class_branch', ''),
          ('enforce_operational_branch_id', '')
        )
    ) AS mig07_exact_function_count,
    (
      SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
        AND p.proname IN (
          'is_business_admin',
          'has_branch_access',
          'protect_business_users_immutability',
          'check_student_class_branch',
          'enforce_operational_branch_id'
        )
    ) AS mig07_total_named_function_count,
    (
      SELECT COUNT(*)
      FROM pg_trigger t
      JOIN pg_class c ON c.oid = t.tgrelid
      JOIN pg_namespace n ON n.oid = c.relnamespace
      JOIN pg_proc p ON p.oid = t.tgfoid
      WHERE NOT t.tgisinternal
        AND n.nspname = 'public'
        AND t.tgenabled = 'O'
        AND (t.tgname, c.relname, p.proname) IN (
          ('trg_protect_business_users_immutability', 'business_users', 'protect_business_users_immutability'),
          ('trg_check_student_class_branch', 'customers', 'check_student_class_branch'),
          ('trg_enforce_customer_branch', 'customers', 'enforce_operational_branch_id'),
          ('trg_enforce_group_branch', 'groups', 'enforce_operational_branch_id'),
          ('trg_enforce_payment_branch', 'payments', 'enforce_operational_branch_id')
        )
    ) AS mig07_exact_trigger_count,
    (
      SELECT COUNT(*)
      FROM pg_trigger t
      JOIN pg_class c ON c.oid = t.tgrelid
      JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE NOT t.tgisinternal
        AND n.nspname = 'public'
        AND t.tgname IN (
          'trg_protect_business_users_immutability',
          'trg_check_student_class_branch',
          'trg_enforce_customer_branch',
          'trg_enforce_group_branch',
          'trg_enforce_payment_branch'
        )
    ) AS mig07_total_named_trigger_count
)
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced,
  pg_get_userbyid(c.relowner) AS table_owner,
  sm.has_branches_table,
  sm.branch_id_column_count,
  sm.unexpected_branch_id_column_count,
  sm.mig07_exact_function_count AS mig07_function_count,
  sm.mig07_total_named_function_count,
  sm.mig07_exact_trigger_count AS mig07_trigger_count,
  sm.mig07_total_named_trigger_count,
  CASE
    WHEN sm.has_branches_table
         AND sm.branch_id_column_count = 4
         AND sm.unexpected_branch_id_column_count = 0
         AND sm.mig07_exact_function_count = 5
         AND sm.mig07_total_named_function_count = 5
         AND sm.mig07_exact_trigger_count = 5
         AND sm.mig07_total_named_trigger_count = 5
      THEN 'POST_MIG07_COMPLETE'
    WHEN NOT sm.has_branches_table
         AND sm.branch_id_column_count = 0
         AND sm.unexpected_branch_id_column_count = 0
         AND sm.mig07_exact_function_count = 0
         AND sm.mig07_total_named_function_count = 0
         AND sm.mig07_exact_trigger_count = 0
         AND sm.mig07_total_named_trigger_count = 0
      THEN 'PRE_MIG07_CLEAN'
    ELSE 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
  END AS migration_stage_status
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
CROSS JOIN structural_markers sm
WHERE (n.nspname = 'public' AND c.relname IN ('branches', 'business_users', 'customers', 'groups', 'payments'))
   OR (n.nspname = 'storage' AND c.relname = 'objects')
ORDER BY n.nspname, c.relname;

-- ----------------------------------------------------------------------------
-- 2. COMPLETE RAW RLS POLICY INVENTORY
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
-- 3A. HARDENED FULL-DEFINITION RLS POLICY, STAGE-SEPARATION & OR-BYPASS DETECTOR
--     - Inspects composite structural migration state (including overload &
--       misplaced-trigger detection)
--     - Enforces strict pre-cutover vs post-cutover stage separation
--     - Compares every live policy's complete 8-tuple definition against the
--       approved baseline
-- ----------------------------------------------------------------------------
WITH migration_state AS (
  SELECT
    has_branches_table,
    branch_id_column_count,
    unexpected_branch_id_column_count,
    mig07_exact_function_count,
    mig07_total_named_function_count,
    mig07_exact_trigger_count,
    mig07_total_named_trigger_count,
    (
      has_branches_table
      AND branch_id_column_count = 4
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 5
      AND mig07_total_named_function_count = 5
      AND mig07_exact_trigger_count = 5
      AND mig07_total_named_trigger_count = 5
    ) AS mig07_applied,
    (
      NOT has_branches_table
      AND branch_id_column_count = 0
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 0
      AND mig07_total_named_function_count = 0
      AND mig07_exact_trigger_count = 0
      AND mig07_total_named_trigger_count = 0
    ) AS pre_mig07_clean,
    CASE
      WHEN has_branches_table
           AND branch_id_column_count = 4
           AND unexpected_branch_id_column_count = 0
           AND mig07_exact_function_count = 5
           AND mig07_total_named_function_count = 5
           AND mig07_exact_trigger_count = 5
           AND mig07_total_named_trigger_count = 5
        THEN 'POST_MIG07'
      WHEN NOT has_branches_table
           AND branch_id_column_count = 0
           AND unexpected_branch_id_column_count = 0
           AND mig07_exact_function_count = 0
           AND mig07_total_named_function_count = 0
           AND mig07_exact_trigger_count = 0
           AND mig07_total_named_trigger_count = 0
        THEN 'PRE_MIG07'
      ELSE 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
    END AS migration_stage_status
  FROM (
    SELECT
      EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
          AND c.relname = 'branches'
          AND c.relkind = 'r'
      ) AS has_branches_table,
      (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name IN ('business_users', 'customers', 'groups', 'payments')
          AND column_name = 'branch_id'
          AND data_type = 'uuid'
      ) AS branch_id_column_count,
      (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'branch_id'
          AND (table_name NOT IN ('business_users', 'customers', 'groups', 'payments') OR data_type <> 'uuid')
      ) AS unexpected_branch_id_column_count,
      (
        SELECT COUNT(*)
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND (p.proname, pg_get_function_identity_arguments(p.oid)) IN (
            ('is_business_admin', 'p_business_id uuid'),
            ('has_branch_access', 'p_business_id uuid, p_record_branch_id uuid, p_require_write boolean'),
            ('protect_business_users_immutability', ''),
            ('check_student_class_branch', ''),
            ('enforce_operational_branch_id', '')
          )
      ) AS mig07_exact_function_count,
      (
        SELECT COUNT(*)
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.proname IN (
            'is_business_admin',
            'has_branch_access',
            'protect_business_users_immutability',
            'check_student_class_branch',
            'enforce_operational_branch_id'
          )
      ) AS mig07_total_named_function_count,
      (
        SELECT COUNT(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        JOIN pg_proc p ON p.oid = t.tgfoid
        WHERE NOT t.tgisinternal
          AND n.nspname = 'public'
          AND t.tgenabled = 'O'
          AND (t.tgname, c.relname, p.proname) IN (
            ('trg_protect_business_users_immutability', 'business_users', 'protect_business_users_immutability'),
            ('trg_check_student_class_branch', 'customers', 'check_student_class_branch'),
            ('trg_enforce_customer_branch', 'customers', 'enforce_operational_branch_id'),
            ('trg_enforce_group_branch', 'groups', 'enforce_operational_branch_id'),
            ('trg_enforce_payment_branch', 'payments', 'enforce_operational_branch_id')
          )
      ) AS mig07_exact_trigger_count,
      (
        SELECT COUNT(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE NOT t.tgisinternal
          AND n.nspname = 'public'
          AND t.tgname IN (
            'trg_protect_business_users_immutability',
            'trg_check_student_class_branch',
            'trg_enforce_customer_branch',
            'trg_enforce_group_branch',
            'trg_enforce_payment_branch'
          )
      ) AS mig07_total_named_trigger_count
  ) raw_markers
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
    ms.mig07_applied,
    ms.pre_mig07_clean,
    ms.migration_stage_status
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
    -- Strict stage separation:
    -- 1. If migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE', definition_matches_baseline is ALWAYS FALSE.
    -- 2. When migration_stage_status = 'PRE_MIG07' (pre_mig07_clean = true), ONLY 'BOTH', 'PRE_MIG07_REPLACE', and 'PRE_MIG07_DROP' match.
    -- 3. When migration_stage_status = 'POST_MIG07' (mig07_applied = true), ONLY 'BOTH' and 'POST_MIG07' match.
    (
      lp.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
      AND b.policyname IS NOT NULL
      AND lp.permissive = b.expected_permissive
      AND lp.roles = b.expected_roles
      AND lp.cmd = b.expected_cmd
      AND lp.qual_norm = b.expected_qual_norm
      AND lp.with_check_norm = b.expected_with_check_norm
      AND (
        b.baseline_stage = 'BOTH'
        OR (lp.mig07_applied AND b.baseline_stage = 'POST_MIG07')
        OR (lp.pre_mig07_clean AND b.baseline_stage IN ('PRE_MIG07_REPLACE', 'PRE_MIG07_DROP'))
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
      (
        apc.expected_permissive = lp.permissive
        AND apc.expected_roles = lp.roles
        AND apc.expected_cmd = lp.cmd
        AND apc.expected_qual_norm = lp.qual_norm
        AND apc.expected_with_check_norm = lp.with_check_norm
      ) DESC,
      (
        CASE
          WHEN lp.mig07_applied AND apc.baseline_stage IN ('POST_MIG07', 'BOTH') THEN 1
          WHEN lp.pre_mig07_clean AND apc.baseline_stage IN ('PRE_MIG07_REPLACE', 'PRE_MIG07_DROP', 'BOTH') THEN 1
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
  migration_stage_status,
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
    WHEN migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
      THEN 'FAIL_INCONSISTENT_MIGRATION_STATE'
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'PASS_PRE_MIG07_LEGACY_TO_DROP'
    WHEN definition_matches_baseline AND baseline_stage IN ('POST_MIG07', 'BOTH', 'PRE_MIG07_REPLACE')
      THEN 'PASS_EXPECTED_BASELINE'
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage IN ('PRE_MIG07_DROP', 'PRE_MIG07_REPLACE')
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'
    WHEN raw_tuple_matches_any_stage AND pre_mig07_clean AND baseline_stage = 'POST_MIG07'
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'
    WHEN is_known_policy_name AND NOT definition_matches_baseline
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'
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
    WHEN NOT is_known_policy_name AND (
      is_business_users_write
      OR NOT is_permissive
      OR grants_to_public
      OR is_for_all
      OR is_permissive
    )
      THEN 'FAIL_UNSAFE_POLICY_DETECTED'
    ELSE 'MANUAL_REVIEW_REQUIRED'
  END AS audit_verdict,
  CASE
    WHEN migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
      THEN 'UNSAFE_PARTIAL_OR_INCONSISTENT_MIGRATION_07_STATE'
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'LEGACY_PRE_MIG07_FOR_ALL_PUBLIC_POLICY (DROPPED_BY_MIG07)'
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_REPLACE'
      THEN 'EXPECTED_PRE_MIG07_BASELINE_POLICY (REPLACED_BY_MIG07)'
    WHEN definition_matches_baseline AND schemaname = 'public' AND tablename = 'business_users'
         AND policyname = 'Users can view users in their business' AND grants_to_public
      THEN 'EXPECTED_BASELINE_POLICY (MIG03_SELECT_PUBLIC_ROLE_WITH_AUTH_UID_FILTER)'
    WHEN definition_matches_baseline
      THEN 'EXPECTED_BASELINE_POLICY'
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07'
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage = 'PRE_MIG07_REPLACE'
      THEN 'UNSAFE_PRE_MIG07_UNISOLATED_POLICY_SURVIVED_MIG07'
    WHEN raw_tuple_matches_any_stage AND pre_mig07_clean AND baseline_stage = 'POST_MIG07'
      THEN 'UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07'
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
    ELSE 'MANUAL_REVIEW_REQUIRED'
  END AS audit_classification,
  COALESCE(
    NULLIF(
      array_to_string(
        ARRAY_REMOVE(
          ARRAY[
            CASE WHEN migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
              THEN 'INCONSISTENT_PARTIAL_MIGRATION_STATE' END,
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
            CASE WHEN raw_tuple_matches_any_stage AND pre_mig07_clean AND baseline_stage = 'POST_MIG07'
              THEN 'POST_MIG07_POLICY_ACTIVE_BEFORE_MIG07' END,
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
--     (Pre-Migration 07 or Post-Migration 07) has been dropped or omitted,
--     and flags inconsistent migration states.
-- ----------------------------------------------------------------------------
WITH migration_state AS (
  SELECT
    (
      has_branches_table
      AND branch_id_column_count = 4
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 5
      AND mig07_total_named_function_count = 5
      AND mig07_exact_trigger_count = 5
      AND mig07_total_named_trigger_count = 5
    ) AS mig07_applied,
    (
      NOT has_branches_table
      AND branch_id_column_count = 0
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 0
      AND mig07_total_named_function_count = 0
      AND mig07_exact_trigger_count = 0
      AND mig07_total_named_trigger_count = 0
    ) AS pre_mig07_clean
  FROM (
    SELECT
      EXISTS (
        SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public' AND c.relname = 'branches' AND c.relkind = 'r'
      ) AS has_branches_table,
      (
        SELECT COUNT(*) FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name IN ('business_users', 'customers', 'groups', 'payments')
          AND column_name = 'branch_id'
          AND data_type = 'uuid'
      ) AS branch_id_column_count,
      (
        SELECT COUNT(*) FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'branch_id'
          AND (table_name NOT IN ('business_users', 'customers', 'groups', 'payments') OR data_type <> 'uuid')
      ) AS unexpected_branch_id_column_count,
      (
        SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND (p.proname, pg_get_function_identity_arguments(p.oid)) IN (
            ('is_business_admin', 'p_business_id uuid'),
            ('has_branch_access', 'p_business_id uuid, p_record_branch_id uuid, p_require_write boolean'),
            ('protect_business_users_immutability', ''),
            ('check_student_class_branch', ''),
            ('enforce_operational_branch_id', '')
          )
      ) AS mig07_exact_function_count,
      (
        SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.proname IN (
            'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
            'check_student_class_branch', 'enforce_operational_branch_id'
          )
      ) AS mig07_total_named_function_count,
      (
        SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace JOIN pg_proc p ON p.oid = t.tgfoid
        WHERE NOT t.tgisinternal AND n.nspname = 'public' AND t.tgenabled = 'O'
          AND (t.tgname, c.relname, p.proname) IN (
            ('trg_protect_business_users_immutability', 'business_users', 'protect_business_users_immutability'),
            ('trg_check_student_class_branch', 'customers', 'check_student_class_branch'),
            ('trg_enforce_customer_branch', 'customers', 'enforce_operational_branch_id'),
            ('trg_enforce_group_branch', 'groups', 'enforce_operational_branch_id'),
            ('trg_enforce_payment_branch', 'payments', 'enforce_operational_branch_id')
          )
      ) AS mig07_exact_trigger_count,
      (
        SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE NOT t.tgisinternal AND n.nspname = 'public'
          AND t.tgname IN (
            'trg_protect_business_users_immutability', 'trg_check_student_class_branch',
            'trg_enforce_customer_branch', 'trg_enforce_group_branch', 'trg_enforce_payment_branch'
          )
      ) AS mig07_total_named_trigger_count
  ) raw_markers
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
    ('public', 'customers', 'Users can access data in their business', 'PRE_MIG07', 'PERMISSIVE', ARRAY['public']::name[], 'ALL'),
    ('public', 'groups', 'Business members can view classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'SELECT'),
    ('public', 'groups', 'Business write users can insert classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'INSERT'),
    ('public', 'groups', 'Business write users can update classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'UPDATE'),
    ('public', 'groups', 'Business write users can delete classes', 'POST_MIG07', 'PERMISSIVE', ARRAY['authenticated']::name[], 'DELETE'),
    ('public', 'groups', 'Users can access data in their business', 'PRE_MIG07', 'PERMISSIVE', ARRAY['public']::name[], 'ALL'),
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
    WHEN NOT ms.mig07_applied AND NOT ms.pre_mig07_clean THEN 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
    WHEN p.policyname IS NULL THEN 'MISSING_REQUIRED_BASELINE_POLICY'
    ELSE 'PRESENT'
  END AS presence_status
FROM required_stage_policies rsp
CROSS JOIN migration_state ms
LEFT JOIN pg_policies p
  ON p.schemaname = rsp.schemaname
 AND p.tablename = rsp.tablename
 AND p.policyname = rsp.policyname
WHERE (
  rsp.required_stage = 'BOTH'
  OR (ms.mig07_applied AND rsp.required_stage = 'POST_MIG07')
  OR (ms.pre_mig07_clean AND rsp.required_stage = 'PRE_MIG07')
  OR (NOT ms.mig07_applied AND NOT ms.pre_mig07_clean AND rsp.required_stage = 'POST_MIG07')
)
  AND (p.policyname IS NULL OR (NOT ms.mig07_applied AND NOT ms.pre_mig07_clean))
ORDER BY rsp.schemaname, rsp.tablename, rsp.policyname;

-- ----------------------------------------------------------------------------
-- 4. TABLE TRIGGERS & TRIGGER FUNCTIONS INVENTORY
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
-- 5. HARDENED SECURITY DEFINER HELPER FUNCTIONS, ACL & BODY VERIFICATION
--    - Left-joins expected function catalog to detect missing or overloaded
--      Migration 07 functions.
--    - Uses `aclexplode(p.proacl)` (`grantee = 0::oid`) for unambiguous
--      catalog-based PUBLIC EXECUTE detection.
--    - Enforces both positive branch-unfiltered existence patterns and
--      negative `is_active` downgrade patterns on function bodies.
-- ----------------------------------------------------------------------------
WITH migration_state AS (
  SELECT
    (
      has_branches_table
      AND branch_id_column_count = 4
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 5
      AND mig07_total_named_function_count = 5
      AND mig07_exact_trigger_count = 5
      AND mig07_total_named_trigger_count = 5
    ) AS mig07_applied,
    (
      NOT has_branches_table
      AND branch_id_column_count = 0
      AND unexpected_branch_id_column_count = 0
      AND mig07_exact_function_count = 0
      AND mig07_total_named_function_count = 0
      AND mig07_exact_trigger_count = 0
      AND mig07_total_named_trigger_count = 0
    ) AS pre_mig07_clean
  FROM (
    SELECT
      EXISTS (
        SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public' AND c.relname = 'branches' AND c.relkind = 'r'
      ) AS has_branches_table,
      (
        SELECT COUNT(*) FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name IN ('business_users', 'customers', 'groups', 'payments')
          AND column_name = 'branch_id' AND data_type = 'uuid'
      ) AS branch_id_column_count,
      (
        SELECT COUNT(*) FROM information_schema.columns
        WHERE table_schema = 'public' AND column_name = 'branch_id'
          AND (table_name NOT IN ('business_users', 'customers', 'groups', 'payments') OR data_type <> 'uuid')
      ) AS unexpected_branch_id_column_count,
      (
        SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND (p.proname, pg_get_function_identity_arguments(p.oid)) IN (
            ('is_business_admin', 'p_business_id uuid'),
            ('has_branch_access', 'p_business_id uuid, p_record_branch_id uuid, p_require_write boolean'),
            ('protect_business_users_immutability', ''),
            ('check_student_class_branch', ''),
            ('enforce_operational_branch_id', '')
          )
      ) AS mig07_exact_function_count,
      (
        SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.proname IN (
            'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
            'check_student_class_branch', 'enforce_operational_branch_id'
          )
      ) AS mig07_total_named_function_count,
      (
        SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace JOIN pg_proc p ON p.oid = t.tgfoid
        WHERE NOT t.tgisinternal AND n.nspname = 'public' AND t.tgenabled = 'O'
          AND (t.tgname, c.relname, p.proname) IN (
            ('trg_protect_business_users_immutability', 'business_users', 'protect_business_users_immutability'),
            ('trg_check_student_class_branch', 'customers', 'check_student_class_branch'),
            ('trg_enforce_customer_branch', 'customers', 'enforce_operational_branch_id'),
            ('trg_enforce_group_branch', 'groups', 'enforce_operational_branch_id'),
            ('trg_enforce_payment_branch', 'payments', 'enforce_operational_branch_id')
          )
      ) AS mig07_exact_trigger_count,
      (
        SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE NOT t.tgisinternal AND n.nspname = 'public'
          AND t.tgname IN (
            'trg_protect_business_users_immutability', 'trg_check_student_class_branch',
            'trg_enforce_customer_branch', 'trg_enforce_group_branch', 'trg_enforce_payment_branch'
          )
      ) AS mig07_total_named_trigger_count
  ) raw_markers
),
expected_functions (function_schema, function_name, expected_args, required_stage) AS (
  VALUES
    ('public', 'is_business_admin', 'p_business_id uuid', 'POST_MIG07'),
    ('public', 'has_branch_access', 'p_business_id uuid, p_record_branch_id uuid, p_require_write boolean', 'POST_MIG07'),
    ('public', 'protect_business_users_immutability', '', 'POST_MIG07'),
    ('public', 'check_student_class_branch', '', 'POST_MIG07'),
    ('public', 'enforce_operational_branch_id', '', 'POST_MIG07'),
    ('public', 'user_businesses', '', 'BOTH'),
    ('public', 'create_business', 'business_name text', 'BOTH'),
    ('public', 'handle_new_user', '', 'BOTH')
),
live_functions AS (
  SELECT
    n.nspname AS function_schema,
    p.proname AS function_name,
    pg_get_function_identity_arguments(p.oid) AS arguments,
    pg_get_userbyid(p.proowner) AS owner,
    p.prosecdef AS is_security_definer,
    p.provolatile AS volatility,
    p.proconfig AS search_path_config,
    p.proacl AS access_privileges,
    EXISTS (
      SELECT 1
      FROM aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) acl
      WHERE acl.grantee = 0::oid
        AND acl.privilege_type = 'EXECUTE'
    ) AS public_can_execute,
    EXISTS (
      SELECT 1
      FROM aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) acl
      WHERE acl.grantee IN (0::oid, to_regrole('authenticated')::oid)
        AND acl.privilege_type = 'EXECUTE'
    ) AS authenticated_can_execute,
    trim(regexp_replace(pg_get_functiondef(p.oid), '\s+', ' ', 'g')) AS fn_def_norm,
    COUNT(*) OVER (PARTITION BY n.nspname, p.proname) AS overload_count_for_name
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
)
SELECT
  COALESCE(ef.function_schema, lf.function_schema) AS function_schema,
  COALESCE(ef.function_name, lf.function_name) AS function_name,
  COALESCE(lf.arguments, ef.expected_args) AS arguments,
  lf.owner,
  lf.is_security_definer,
  lf.volatility,
  lf.search_path_config,
  lf.access_privileges,
  lf.public_can_execute,
  lf.authenticated_can_execute,
  CASE
    -- 1. Missing required function
    WHEN lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND NOT ms.pre_mig07_clean
      THEN 'FAIL_MISSING_REQUIRED_MIG07_FUNCTION'
    WHEN lf.function_name IS NULL AND ef.required_stage = 'BOTH'
      THEN 'FAIL_MISSING_BASELINE_FUNCTION'
    WHEN lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean
      THEN 'PASS_PRE_MIG07_ABSENT_AS_EXPECTED'

    -- 2. Duplicate / overloaded function name ambiguity
    WHEN lf.overload_count_for_name > 1 OR ef.expected_args IS NULL
      THEN 'FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY'

    -- 3. Migration 07 function present in pre-migration state
    WHEN ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean
      THEN 'FAIL_POST_MIG07_FUNCTION_PRESENT_BEFORE_MIG07'

    -- 4. SECURITY DEFINER, owner, search_path, PUBLIC revoke, and authenticated grant checks
    WHEN ef.required_stage = 'POST_MIG07' AND NOT lf.is_security_definer
      THEN 'FAIL_NOT_SECURITY_DEFINER'
    WHEN ef.required_stage = 'POST_MIG07' AND lf.owner <> 'postgres'
      THEN 'FAIL_OWNER_NOT_POSTGRES'
    WHEN ef.required_stage = 'POST_MIG07'
         AND (lf.search_path_config IS NULL OR NOT ('search_path=public, pg_temp' = ANY(lf.search_path_config)))
      THEN 'FAIL_SEARCH_PATH_NOT_PINNED'
    WHEN ef.required_stage = 'POST_MIG07' AND lf.public_can_execute
      THEN 'FAIL_PUBLIC_EXECUTE_NOT_REVOKED'
    WHEN ef.required_stage = 'POST_MIG07' AND NOT lf.authenticated_can_execute
      THEN 'FAIL_AUTHENTICATED_EXECUTE_MISSING'

    -- 5. Function body multi-branch downgrade & whitelist checks
    WHEN lf.function_name = 'has_branch_access'
         AND (
           lf.fn_def_norm ~* 'NOT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+(public\.)?branches[^)]*is_active'
           OR lf.fn_def_norm !~* 'NOT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+public\.branches\s+b\s+WHERE\s+b\.business_id\s*=\s*p_business_id\s*\)'
         )
      THEN 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY'
    WHEN lf.function_name IN ('enforce_operational_branch_id', 'check_student_class_branch')
         AND (
           lf.fn_def_norm ~* 'SELECT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+(public\.)?branches[^)]*is_active'
           OR lf.fn_def_norm !~* 'SELECT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+public\.branches\s+WHERE\s+business_id\s*=\s*NEW\.business_id\s*\)'
         )
      THEN 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY'

    ELSE 'PASS_FUNCTION_AUDIT'
  END AS function_security_verdict
FROM expected_functions ef
CROSS JOIN migration_state ms
FULL OUTER JOIN live_functions lf
  ON lf.function_schema = ef.function_schema
 AND lf.function_name = ef.function_name
 AND lf.arguments = ef.expected_args
WHERE NOT (lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean)
ORDER BY COALESCE(ef.function_name, lf.function_name), COALESCE(lf.arguments, ef.expected_args);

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
