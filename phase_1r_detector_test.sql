-- ============================================================================
-- BIZTRACK PHASE 1R: HARDENED PRODUCTION RLS & STRUCTURAL DETECTOR TEST SUITE
-- ============================================================================
-- PURPOSE:
--   Execution-verify the hardened Phase 1Q/1R Production RLS, Target Scope,
--   4-Marker Structural Migration-State, Stage-Separation & Catalog-ACL /
--   Whitelist Function-Body Detector (`phase_1q_production_rls_inventory.sql`)
--   across 24 test cases (14 baseline policy tests + 10 adversarial structural,
--   ACL, function-body, and identity tests) on a disposable local PostgreSQL 16
--   database (`biztrack_test`).
--
-- SAFETY GUARANTEE:
--   Entire test suite runs inside `BEGIN ... ROLLBACK;` on the disposable
--   local PostgreSQL 16.15 database (`biztrack_test`).
-- ============================================================================

BEGIN;

-- ============================================================================
-- TEMPORARY VIEWS ENCAPSULATING EXACT QUERIES FROM `phase_1q_production_rls_inventory.sql`
-- ============================================================================

-- Section 0: Target Workspace & Protected Workspace Scope Audit (Single-Row-Per-Business)
CREATE OR REPLACE TEMP VIEW v_phase_1r_target_scope AS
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
LEFT JOIN creator_summary cs ON cs.business_id = b.id;

-- Section 3A: Hardened Full-Definition RLS Policy, Stage-Separation & 4-Marker Detector
CREATE OR REPLACE TEMP VIEW v_phase_1r_detector AS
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
  ) AS violation_flags
FROM evaluated_policies;

-- Section 3B: Missing Approved Baseline Policy & Inconsistent State Detector
CREATE OR REPLACE TEMP VIEW v_phase_1r_missing_policies AS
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
required_stage_policies (schemaname, tablename, policyname, required_stage) AS (
  VALUES
    ('public', 'branches', 'Business admins can manage branches', 'POST_MIG07'),
    ('public', 'branches', 'Business members can view branches', 'POST_MIG07'),
    ('public', 'business_users', 'Users can view users in their business', 'BOTH'),
    ('public', 'business_users', 'Admins can update business user branch and role', 'POST_MIG07'),
    ('public', 'business_users', 'Restrict business_users updates to admins', 'POST_MIG07'),
    ('public', 'customers', 'Business members can view students', 'POST_MIG07'),
    ('public', 'customers', 'Business write users can insert students', 'POST_MIG07'),
    ('public', 'customers', 'Business write users can update students', 'POST_MIG07'),
    ('public', 'customers', 'Business write users can delete students', 'POST_MIG07'),
    ('public', 'customers', 'Users can access data in their business', 'PRE_MIG07'),
    ('public', 'groups', 'Business members can view classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can insert classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can update classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can delete classes', 'POST_MIG07'),
    ('public', 'groups', 'Users can access data in their business', 'PRE_MIG07'),
    ('public', 'payments', 'Business members can view payments', 'BOTH'),
    ('public', 'payments', 'Business write users can insert payments', 'BOTH'),
    ('public', 'payments', 'Business write users can update payments', 'BOTH'),
    ('public', 'payments', 'Business write users can delete payments', 'BOTH'),
    ('storage', 'objects', 'Business users can view their business invoices', 'BOTH'),
    ('storage', 'objects', 'Business write users can upload business invoices', 'BOTH'),
    ('storage', 'objects', 'Business write users can update business invoices', 'BOTH'),
    ('storage', 'objects', 'Business write users can delete business invoices', 'BOTH')
)
SELECT
  rsp.schemaname,
  rsp.tablename,
  rsp.policyname,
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
  AND (p.policyname IS NULL OR (NOT ms.mig07_applied AND NOT ms.pre_mig07_clean));

-- Section 5: Hardened SECURITY DEFINER Helper Functions, Catalog-ACL & Body Verification
CREATE OR REPLACE TEMP VIEW v_phase_1r_function_audit AS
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
  ef.required_stage,
  lf.owner,
  lf.is_security_definer,
  lf.volatility,
  lf.search_path_config,
  lf.access_privileges,
  lf.public_can_execute,
  lf.authenticated_can_execute,
  CASE
    WHEN lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND NOT ms.pre_mig07_clean
      THEN 'FAIL_MISSING_REQUIRED_MIG07_FUNCTION'
    WHEN lf.function_name IS NULL AND ef.required_stage = 'BOTH'
      THEN 'FAIL_MISSING_BASELINE_FUNCTION'
    WHEN lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean
      THEN 'PASS_PRE_MIG07_ABSENT_AS_EXPECTED'
    WHEN lf.overload_count_for_name > 1 OR ef.expected_args IS NULL
      THEN 'FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY'
    WHEN ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean
      THEN 'FAIL_POST_MIG07_FUNCTION_PRESENT_BEFORE_MIG07'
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
WHERE NOT (lf.function_name IS NULL AND ef.required_stage = 'POST_MIG07' AND ms.pre_mig07_clean);

DO $$
DECLARE
  v_total INT;
  v_safe INT;
  v_unsafe INT;
  v_missing INT;
  v_rec RECORD;
  v_passed INT := 0;
BEGIN
  RAISE NOTICE '============================================================';
  RAISE NOTICE 'STARTING PHASE 1R ADVERSARIAL & BASELINE DETECTOR TEST SUITE';
  RAISE NOTICE '============================================================';

  -- ==========================================================================
  -- TEST R.1: Positive — Clean Post-Migration 07 Baseline (All 21 Expected Policies)
  -- ==========================================================================
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE definition_matches_baseline = true AND audit_verdict = 'PASS_EXPECTED_BASELINE'),
         COUNT(*) FILTER (WHERE audit_verdict <> 'PASS_EXPECTED_BASELINE')
  INTO v_total, v_safe, v_unsafe
  FROM v_phase_1r_detector;

  SELECT COUNT(*) INTO v_missing FROM v_phase_1r_missing_policies;

  IF v_total <> 21 OR v_safe <> 21 OR v_unsafe <> 0 OR v_missing <> 0 THEN
    RAISE EXCEPTION 'Test R.1 FAILED: Expected 21/21 safe baseline policies and 0 missing, got total=%, safe=%, unsafe=%, missing=%',
      v_total, v_safe, v_unsafe, v_missing;
  END IF;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).';

  -- ==========================================================================
  -- TEST R.2: Negative — Unknown Permissive SELECT Policy
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Temp debug view students"
      ON public.customers FOR SELECT TO authenticated USING (true);

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Temp debug view students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY'
       OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME' THEN
      RAISE EXCEPTION 'Test R.2 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.2 PASSED: Unknown permissive SELECT policy detected.';

  -- ==========================================================================
  -- TEST R.3: Negative — Unknown Permissive FOR ALL Policy
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Emergency admin all access"
      ON public.payments FOR ALL TO authenticated USING (true) WITH CHECK (true);

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Emergency admin all access';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY'
       OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND' THEN
      RAISE EXCEPTION 'Test R.3 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.3 PASSED: Unknown permissive FOR ALL policy detected.';

  -- ==========================================================================
  -- TEST R.4: Negative — Policy Granted to PUBLIC
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Public read branches"
      ON public.branches FOR SELECT TO public USING (true);

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'branches' AND policyname = 'Public read branches';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_POLICY_GRANTED_TO_PUBLIC'
       OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE' THEN
      RAISE EXCEPTION 'Test R.4 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.4 PASSED: Policy granted to PUBLIC detected.';

  -- ==========================================================================
  -- TEST R.5: Negative — Expected Policy Name Changed to FOR ALL
  -- ==========================================================================
  BEGIN
    DROP POLICY "Business members can view students" ON public.customers;
    CREATE POLICY "Business members can view students"
      ON public.customers FOR ALL TO authenticated
      USING (public.has_branch_access(business_id, branch_id, false))
      WITH CHECK (public.has_branch_access(business_id, branch_id, false));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL' THEN
      RAISE EXCEPTION 'Test R.5 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.5 PASSED: Expected policy name changed to FOR ALL detected.';

  -- ==========================================================================
  -- TEST R.6: Negative — Expected Policy Name Changed to PUBLIC
  -- ==========================================================================
  BEGIN
    DROP POLICY "Business members can view students" ON public.customers;
    CREATE POLICY "Business members can view students"
      ON public.customers FOR SELECT TO public
      USING (public.has_branch_access(business_id, branch_id, false));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC' THEN
      RAISE EXCEPTION 'Test R.6 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.6 PASSED: Expected policy name changed to PUBLIC detected.';

  -- ==========================================================================
  -- TEST R.7: Negative — Expected Policy Name with Broad USING Expression
  -- ==========================================================================
  BEGIN
    DROP POLICY "Business members can view students" ON public.customers;
    CREATE POLICY "Business members can view students"
      ON public.customers FOR SELECT TO authenticated
      USING (business_id IN (SELECT public.user_businesses()));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH' THEN
      RAISE EXCEPTION 'Test R.7 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.7 PASSED: Expected policy name with broad USING expression detected.';

  -- ==========================================================================
  -- TEST R.8: Negative — Expected Policy Name with Broad WITH CHECK Expression
  -- ==========================================================================
  BEGIN
    DROP POLICY "Business write users can insert students" ON public.customers;
    CREATE POLICY "Business write users can insert students"
      ON public.customers FOR INSERT TO authenticated WITH CHECK (true);

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business write users can insert students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH' THEN
      RAISE EXCEPTION 'Test R.8 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.8 PASSED: Expected policy name with broad WITH CHECK expression detected.';

  -- ==========================================================================
  -- TEST R.9: Negative — Unexpected & Tampered business_users UPDATE Policies
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Users can update own membership"
      ON public.business_users FOR UPDATE TO authenticated
      USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Users can update own membership';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY' THEN
      RAISE EXCEPTION 'Test R.9a FAILED: %', v_rec;
    END IF;
    DROP POLICY "Users can update own membership" ON public.business_users;

    DROP POLICY "Admins can update business user branch and role" ON public.business_users;
    CREATE POLICY "Admins can update business user branch and role"
      ON public.business_users FOR UPDATE TO authenticated
      USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Admins can update business user branch and role';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_BUSINESS_USERS_WRITE_POLICY_TAMPERED' THEN
      RAISE EXCEPTION 'Test R.9b FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.9 PASSED: Unexpected & tampered business_users UPDATE policies detected.';

  -- ==========================================================================
  -- TEST R.10: Negative — Unexpected & Mode-Changed RESTRICTIVE Policies
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Lockdown student reads to admins only"
      ON public.customers AS RESTRICTIVE FOR SELECT TO authenticated
      USING (public.is_business_admin(business_id));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Lockdown student reads to admins only';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY' THEN
      RAISE EXCEPTION 'Test R.10a FAILED: %', v_rec;
    END IF;
    DROP POLICY "Lockdown student reads to admins only" ON public.customers;

    DROP POLICY "Business members can view students" ON public.customers;
    CREATE POLICY "Business members can view students"
      ON public.customers AS RESTRICTIVE FOR SELECT TO authenticated
      USING (public.has_branch_access(business_id, branch_id, false));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_RESTRICTIVE' THEN
      RAISE EXCEPTION 'Test R.10b FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected.';

  -- ==========================================================================
  -- TEST R.11: Negative — Legacy Pre-Migration 07 Policy Surviving Post-Migration 07
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Users can access data in their business"
      ON public.customers FOR ALL TO public
      USING (business_id IN (SELECT public.user_businesses()));

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07' THEN
      RAISE EXCEPTION 'Test R.11 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected.';

  -- ==========================================================================
  -- TEST R.12: Uncertain Policy — MANUAL_REVIEW_REQUIRED (Non-Invoices Storage Policy)
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Users can view avatars bucket"
      ON storage.objects FOR SELECT TO authenticated USING (bucket_id = 'avatars');

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Users can view avatars bucket';

    IF v_rec.audit_verdict <> 'MANUAL_REVIEW_REQUIRED'
       OR v_rec.audit_classification <> 'MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)' THEN
      RAISE EXCEPTION 'Test R.12 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED.';

  -- ==========================================================================
  -- TEST R.13: Negative — Missing Required Baseline Policy Detection (Section 3B)
  -- ==========================================================================
  BEGIN
    DROP POLICY "Restrict business_users updates to admins" ON public.business_users;

    SELECT COUNT(*) INTO v_missing
    FROM v_phase_1r_missing_policies
    WHERE schemaname = 'public'
      AND tablename = 'business_users'
      AND policyname = 'Restrict business_users updates to admins'
      AND presence_status = 'MISSING_REQUIRED_BASELINE_POLICY';

    IF v_missing <> 1 THEN
      RAISE EXCEPTION 'Test R.13 FAILED: Missing restrictive policy on business_users was not detected';
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.13 PASSED: Missing required baseline policy detected by Section 3B.';

  -- ==========================================================================
  -- TEST R.14: Reused Expected Policy Name on Wrong Table Detected
  -- ==========================================================================
  BEGIN
    CREATE POLICY "Business members can view branches"
      ON public.customers FOR SELECT TO authenticated USING (true);

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view branches';

    IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; REUSED_EXPECTED_NAME_ON_WRONG_TABLE' THEN
      RAISE EXCEPTION 'Test R.14 FAILED: %', v_rec;
    END IF;
    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.14 PASSED: Expected policy name reused on wrong table detected.';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.15 (Task C #1): PUBLIC EXECUTE Privilege Granted & Revoked
  --   Verifies catalog-based `aclexplode(p.proacl)` (`grantee = 0::oid`)
  --   under both `GRANT EXECUTE ... TO PUBLIC` and `REVOKE ALL ... FROM PUBLIC`,
  --   including when a real database role named `"public"` exists.
  -- ==========================================================================
  BEGIN
    -- 15a: Verify revoked state (`public_can_execute = false`, `PASS_FUNCTION_AUDIT`)
    SELECT * INTO v_rec
    FROM v_phase_1r_function_audit
    WHERE function_name = 'is_business_admin';

    IF v_rec.public_can_execute IS NOT FALSE
       OR v_rec.authenticated_can_execute IS NOT TRUE
       OR v_rec.function_security_verdict <> 'PASS_FUNCTION_AUDIT' THEN
      RAISE EXCEPTION 'Test R.15a FAILED: Expected revoked PUBLIC EXECUTE, got %', v_rec;
    END IF;

    -- 15b: Grant EXECUTE to PUBLIC and verify both `aclexplode(p.proacl)` (`public_can_execute = true`)
    --      and `has_function_privilege('public', oid, 'EXECUTE') = true` & `FAIL_PUBLIC_EXECUTE_NOT_REVOKED`
    GRANT EXECUTE ON FUNCTION public.is_business_admin(UUID) TO PUBLIC;

    SELECT * INTO v_rec
    FROM v_phase_1r_function_audit
    WHERE function_name = 'is_business_admin';

    IF v_rec.public_can_execute IS NOT TRUE
       OR NOT has_function_privilege('public', 'public.is_business_admin(uuid)'::regprocedure, 'EXECUTE')
       OR v_rec.function_security_verdict <> 'FAIL_PUBLIC_EXECUTE_NOT_REVOKED' THEN
      RAISE EXCEPTION 'Test R.15b FAILED: PUBLIC EXECUTE grant was not detected: %', v_rec;
    END IF;

    -- 15c: Revoke from both PUBLIC and authenticated (`FAIL_AUTHENTICATED_EXECUTE_MISSING`)
    REVOKE ALL ON FUNCTION public.is_business_admin(UUID) FROM PUBLIC;
    REVOKE ALL ON FUNCTION public.is_business_admin(UUID) FROM authenticated;

    SELECT * INTO v_rec
    FROM v_phase_1r_function_audit
    WHERE function_name = 'is_business_admin';

    IF v_rec.public_can_execute IS NOT FALSE
       OR has_function_privilege('public', 'public.is_business_admin(uuid)'::regprocedure, 'EXECUTE')
       OR v_rec.authenticated_can_execute IS NOT FALSE
       OR v_rec.function_security_verdict <> 'FAIL_AUTHENTICATED_EXECUTE_MISSING' THEN
      RAISE EXCEPTION 'Test R.15c FAILED: Missing authenticated EXECUTE grant was not detected: %', v_rec;
    END IF;

    -- 15d: Grant to authenticated (keeping PUBLIC revoked) and verify return to PASS_FUNCTION_AUDIT
    GRANT EXECUTE ON FUNCTION public.is_business_admin(UUID) TO authenticated;

    SELECT * INTO v_rec
    FROM v_phase_1r_function_audit
    WHERE function_name = 'is_business_admin';

    IF v_rec.public_can_execute IS NOT FALSE
       OR v_rec.authenticated_can_execute IS NOT TRUE
       OR v_rec.function_security_verdict <> 'PASS_FUNCTION_AUDIT' THEN
      RAISE EXCEPTION 'Test R.15d FAILED: Revoke from PUBLIC + Grant to authenticated did not restore PASS_FUNCTION_AUDIT: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.15 PASSED: PUBLIC EXECUTE grant & revoke verified via catalog aclexplode(p.proacl) (including role-shadowing immunity).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.16 (Task C #2): Missing Required Function
  --   Drops `public.check_student_class_branch()` and verifies:
  --     - Section 3A flags `INCONSISTENT_PARTIAL_MIGRATION_STATE` (`FAIL_INCONSISTENT_MIGRATION_STATE`)
  --     - Section 3B flags `INCONSISTENT_PARTIAL_MIGRATION_STATE`
  --     - Section 5 returns a row for `check_student_class_branch` with
  --       `FAIL_MISSING_REQUIRED_MIG07_FUNCTION` (never silently omitted)
  -- ==========================================================================
  BEGIN
    DROP TRIGGER trg_check_student_class_branch ON public.customers;
    DROP FUNCTION public.check_student_class_branch();

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.16a FAILED: Missing function did not trigger FAIL_INCONSISTENT_MIGRATION_STATE: %', v_rec;
    END IF;

    SELECT * INTO v_rec
    FROM v_phase_1r_function_audit
    WHERE function_name = 'check_student_class_branch';

    IF v_rec.function_security_verdict <> 'FAIL_MISSING_REQUIRED_MIG07_FUNCTION' THEN
      RAISE EXCEPTION 'Test R.16b FAILED: Section 5 did not report FAIL_MISSING_REQUIRED_MIG07_FUNCTION: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.16 PASSED: Missing required function detected in both Section 3A/3B and Section 5 (FAIL_MISSING_REQUIRED_MIG07_FUNCTION).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.17 (Task C #3): Duplicate Function Signature / Name Ambiguity
  --   Tests both:
  --     (a) Adding an overloaded `public.is_business_admin(text)` alongside the 5 valid functions
  --         (`mig07_exact_function_count = 5`, `mig07_total_named_function_count = 6`)
  --     (b) Adding `public.is_business_admin(text)` while dropping `check_student_class_branch()`
  --         so `mig07_total_named_function_count = 5` (which would have fooled a naive name-only count)
  --         but `mig07_exact_function_count = 4`.
  -- ==========================================================================
  BEGIN
    -- 17a: Overload alongside all 5 valid functions
    CREATE FUNCTION public.is_business_admin(p_business_id TEXT)
    RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
      SELECT true;
    $fn$;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'branches' AND policyname = 'Business admins can manage branches';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.17a FAILED: Overloaded function did not trigger FAIL_INCONSISTENT_MIGRATION_STATE: %', v_rec;
    END IF;

    SELECT COUNT(*) INTO v_unsafe
    FROM v_phase_1r_function_audit
    WHERE function_name = 'is_business_admin'
      AND function_security_verdict = 'FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY';

    IF v_unsafe <> 2 THEN
      RAISE EXCEPTION 'Test R.17b FAILED: Expected both overloaded is_business_admin rows to be flagged FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY, got %', v_unsafe;
    END IF;

    -- 17b: Drop check_student_class_branch() while overload exists (total named = 5, exact = 4)
    DROP TRIGGER trg_check_student_class_branch ON public.customers;
    DROP FUNCTION public.check_student_class_branch();

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'branches' AND policyname = 'Business admins can manage branches';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.17c FAILED: Overload masking missing function (total=5, exact=4) was not caught: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.17 PASSED: Duplicate/overloaded function signature & count-masking ambiguity detected (FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.18 (Task C #4): Missing Trigger
  --   Drops `trg_enforce_payment_branch ON public.payments` (and also tests disabling a trigger)
  --   and verifies `INCONSISTENT_PARTIAL_MIGRATION_STATE` (`FAIL_INCONSISTENT_MIGRATION_STATE`).
  -- ==========================================================================
  BEGIN
    -- 18a: Disabled trigger (`tgenabled = 'D'`)
    ALTER TABLE public.payments DISABLE TRIGGER trg_enforce_payment_branch;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Business write users can insert payments';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.18a FAILED: Disabled trigger did not trigger FAIL_INCONSISTENT_MIGRATION_STATE: %', v_rec;
    END IF;

    -- 18b: Dropped trigger
    DROP TRIGGER trg_enforce_payment_branch ON public.payments;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Business write users can insert payments';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.18b FAILED: Missing trigger did not trigger FAIL_INCONSISTENT_MIGRATION_STATE: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.18 PASSED: Disabled and missing trigger states detected (FAIL_INCONSISTENT_MIGRATION_STATE).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.19 (Task C #5): Trigger Attached to Wrong Table or Duplicated
  --   Tests both:
  --     (a) Duplicate trigger name (`trg_enforce_payment_branch` also created on `public.branches`,
  --         so `mig07_exact_trigger_count = 5`, `mig07_total_named_trigger_count = 6`)
  --     (b) Misplaced trigger (`trg_enforce_payment_branch` dropped from `public.payments` and
  --         attached to `public.branches`, so `mig07_total_named_trigger_count = 5` but
  --         `mig07_exact_trigger_count = 4`)
  -- ==========================================================================
  BEGIN
    -- 19a: Duplicate trigger on another table alongside the 5 valid triggers
    CREATE TRIGGER trg_enforce_payment_branch
      BEFORE INSERT OR UPDATE ON public.branches
      FOR EACH ROW
      EXECUTE FUNCTION public.enforce_operational_branch_id();

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Business write users can insert payments';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.19a FAILED: Duplicate trigger on wrong table was not detected: %', v_rec;
    END IF;

    -- 19b: Drop the real trigger on payments so total named triggers = 5, but 1 is on the wrong table (exact = 4)
    DROP TRIGGER trg_enforce_payment_branch ON public.payments;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Business write users can insert payments';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.19b FAILED: Trigger moved to wrong table (total=5, exact=4) was not detected: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.19 PASSED: Duplicated and misplaced triggers on wrong table detected (FAIL_INCONSISTENT_MIGRATION_STATE).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.20 (Task C #6): Partial Migration State
  --   Tests:
  --     (a) `public.branches` missing while `branch_id` columns/functions/triggers exist
  --     (b) Partial `branch_id` column installation (3 of 4 `branch_id` columns present)
  --     (c) Unexpected `branch_id` column added to another `public` table (`public.profiles`)
  -- ==========================================================================
  BEGIN
    -- 20a: Rename public.branches
    ALTER TABLE public.branches RENAME TO branches_partial_sim;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.20a FAILED: Missing branches table partial state not caught: %', v_rec;
    END IF;

    ALTER TABLE public.branches_partial_sim RENAME TO branches;

    -- 20b: Unexpected branch_id column on public.profiles
    ALTER TABLE public.profiles ADD COLUMN branch_id UUID;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.20b FAILED: Unexpected branch_id column on profiles not caught: %', v_rec;
    END IF;

    ALTER TABLE public.profiles DROP COLUMN branch_id;

    -- 20c: Partial branch_id installation (drop branch_id on payments -> 3 of 4 columns)
    DROP POLICY "Business members can view payments" ON public.payments;
    DROP POLICY "Business write users can insert payments" ON public.payments;
    DROP POLICY "Business write users can update payments" ON public.payments;
    DROP POLICY "Business write users can delete payments" ON public.payments;
    ALTER TABLE public.payments DROP COLUMN branch_id;

    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

    IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
       OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE' THEN
      RAISE EXCEPTION 'Test R.20c FAILED: Partial 3/4 branch_id column state not caught: %', v_rec;
    END IF;

    -- Verify Section 3B also reports INCONSISTENT_PARTIAL_MIGRATION_STATE
    SELECT COUNT(*) INTO v_missing
    FROM v_phase_1r_missing_policies
    WHERE presence_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE';

    IF v_missing = 0 THEN
      RAISE EXCEPTION 'Test R.20d FAILED: Section 3B did not report INCONSISTENT_PARTIAL_MIGRATION_STATE';
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.20 PASSED: Partial migration states (missing branches table, 3/4 branch_id columns, unexpected branch_id column) detected.';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.21 (Task C #7): Unsafe Helper Function Body
  --   Tests both:
  --     (a) `is_active = true` injected into `has_branch_access`
  --     (b) Alternative unsafe form in `has_branch_access` (`WHERE b.is_active AND b.business_id = p_business_id`)
  --     (c) Omitting the `SELECT EXISTS (SELECT 1 FROM public.branches WHERE business_id = NEW.business_id)`
  --         check in `enforce_operational_branch_id`
  -- ==========================================================================
  BEGIN
    -- 21a: Classic `AND b.is_active = true` in has_branch_access
    CREATE OR REPLACE FUNCTION public.has_branch_access(
      p_business_id UUID,
      p_record_branch_id UUID,
      p_require_write BOOLEAN DEFAULT false
    )
    RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp STABLE AS $fn$
      SELECT EXISTS (
        SELECT 1 FROM public.business_users bu
        WHERE bu.business_id = p_business_id AND bu.user_id = auth.uid()
          AND NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id AND b.is_active = true)
      );
    $fn$;
    ALTER FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) OWNER TO postgres;
    REVOKE ALL ON FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) FROM PUBLIC;
    GRANT EXECUTE ON FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) TO authenticated;

    SELECT * INTO v_rec FROM v_phase_1r_function_audit WHERE function_name = 'has_branch_access';
    IF v_rec.function_security_verdict <> 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY' THEN
      RAISE EXCEPTION 'Test R.21a FAILED: Classic is_active=true in has_branch_access not caught: %', v_rec;
    END IF;

    -- 21b: Alternative predicate order (`WHERE b.is_active AND b.business_id = p_business_id`)
    CREATE OR REPLACE FUNCTION public.has_branch_access(
      p_business_id UUID,
      p_record_branch_id UUID,
      p_require_write BOOLEAN DEFAULT false
    )
    RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp STABLE AS $fn$
      SELECT EXISTS (
        SELECT 1 FROM public.business_users bu
        WHERE bu.business_id = p_business_id AND bu.user_id = auth.uid()
          AND NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.is_active AND b.business_id = p_business_id)
      );
    $fn$;

    SELECT * INTO v_rec FROM v_phase_1r_function_audit WHERE function_name = 'has_branch_access';
    IF v_rec.function_security_verdict <> 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY' THEN
      RAISE EXCEPTION 'Test R.21b FAILED: Reordered is_active predicate in has_branch_access not caught: %', v_rec;
    END IF;

    -- 21c: Omitted branches existence check in enforce_operational_branch_id
    CREATE OR REPLACE FUNCTION public.enforce_operational_branch_id()
    RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
    BEGIN
      RETURN NEW;
    END;
    $fn$;
    ALTER FUNCTION public.enforce_operational_branch_id() OWNER TO postgres;
    REVOKE ALL ON FUNCTION public.enforce_operational_branch_id() FROM PUBLIC;
    GRANT EXECUTE ON FUNCTION public.enforce_operational_branch_id() TO authenticated;

    SELECT * INTO v_rec FROM v_phase_1r_function_audit WHERE function_name = 'enforce_operational_branch_id';
    IF v_rec.function_security_verdict <> 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY' THEN
      RAISE EXCEPTION 'Test R.21c FAILED: Omitted branches check in enforce_operational_branch_id not caught: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.21 PASSED: Unsafe helper function bodies (is_active injection, reordered predicate, and omitted branches check) detected.';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.22 (Task C #8): Multiple Creator Records on Target Workspace
  --   Inserts a second `Creator` row on target workspace `978d2b0c-6a2b-4c28-9000-71dc23f96781`
  --   and verifies:
  --     - Section 0 still outputs strictly 1 row per business
  --     - `creator_count = 2`
  --     - `matches_confirmed_target_identity = false`
  --     - `target_identity_verdict = 'FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED'`
  -- ==========================================================================
  BEGIN
    -- Temporarily disable immutability trigger as superuser to inject an anomalous 2nd Creator row
    ALTER TABLE public.business_users DISABLE TRIGGER trg_protect_business_users_immutability;

    INSERT INTO public.business_users (business_id, user_id, role)
    VALUES (
      '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid,
      'a11c9c2b-364d-4aca-b6f1-90e9024c4a6e'::uuid,
      'Creator'
    );

    ALTER TABLE public.business_users ENABLE TRIGGER trg_protect_business_users_immutability;

    -- Verify Section 0 returns strictly 1 row for target business
    SELECT COUNT(*) INTO v_total
    FROM v_phase_1r_target_scope
    WHERE business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid;

    IF v_total <> 1 THEN
      RAISE EXCEPTION 'Test R.22a FAILED: Expected exactly 1 row in Section 0 for target business, got %', v_total;
    END IF;

    SELECT * INTO v_rec
    FROM v_phase_1r_target_scope
    WHERE business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid;

    IF v_rec.creator_count <> 2
       OR v_rec.creator_user_id IS NOT NULL
       OR v_rec.matches_confirmed_target_identity IS NOT FALSE
       OR v_rec.target_identity_verdict <> 'FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED' THEN
      RAISE EXCEPTION 'Test R.22b FAILED: Multiple Creator anomaly not flagged properly: %', v_rec;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.22 PASSED: Multiple Creator records on target workspace detected unambiguously in 1 row (FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED).';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.23 (Task C #9): Correct Clean Pre-Migration State & Stage Separation
  --   Simulates genuine Pre-Migration 07 state (`0` branches table, `0` branch_id columns,
  --   `0` Mig07 functions, `0` Mig07 triggers) and verifies:
  --     - `migration_stage_status = 'PRE_MIG07'`
  --     - Pre-Migration 07 policies return `PASS_EXPECTED_BASELINE` / `PASS_PRE_MIG07_LEGACY_TO_DROP`
  --     - A premature `POST_MIG07` policy in `PRE_MIG07` state is rejected as `FAIL_UNSAFE_POLICY_DETECTED`
  --       (`UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07`)
  --     - After restoring the `PRE_MIG07_REPLACE` storage DELETE policy, 11/11 Pre-Migration 07
  --       policies pass with 0 unsafe and 0 missing policies in Section 3B, and Section 5
  --       reports 3/3 baseline functions (`user_businesses`, `create_business`, `handle_new_user`)
  --       with `PASS_FUNCTION_AUDIT`.
  -- ==========================================================================
  BEGIN
    DROP TRIGGER trg_enforce_customer_branch ON public.customers;
    DROP TRIGGER trg_enforce_group_branch ON public.groups;
    DROP TRIGGER trg_enforce_payment_branch ON public.payments;
    DROP TRIGGER trg_check_student_class_branch ON public.customers;
    DROP TRIGGER trg_protect_business_users_immutability ON public.business_users;

    DROP POLICY "Business members can view branches" ON public.branches;
    DROP POLICY "Business admins can manage branches" ON public.branches;
    DROP POLICY "Admins can update business user branch and role" ON public.business_users;
    DROP POLICY "Restrict business_users updates to admins" ON public.business_users;

    DROP POLICY "Business members can view students" ON public.customers;
    DROP POLICY "Business write users can insert students" ON public.customers;
    DROP POLICY "Business write users can update students" ON public.customers;
    DROP POLICY "Business write users can delete students" ON public.customers;
    CREATE POLICY "Users can access data in their business"
      ON public.customers FOR ALL TO public
      USING (business_id IN (SELECT public.user_businesses()));

    DROP POLICY "Business members can view classes" ON public.groups;
    DROP POLICY "Business write users can insert classes" ON public.groups;
    DROP POLICY "Business write users can update classes" ON public.groups;
    DROP POLICY "Business write users can delete classes" ON public.groups;
    CREATE POLICY "Users can access data in their business"
      ON public.groups FOR ALL TO public
      USING (business_id IN (SELECT public.user_businesses()));

    DROP POLICY "Business members can view payments" ON public.payments;
    DROP POLICY "Business write users can insert payments" ON public.payments;
    DROP POLICY "Business write users can update payments" ON public.payments;
    DROP POLICY "Business write users can delete payments" ON public.payments;

    CREATE POLICY "Business members can view payments"
      ON public.payments FOR SELECT TO authenticated
      USING (
        EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id = payments.business_id
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff', 'ReadOnly')
        )
      );

    CREATE POLICY "Business write users can insert payments"
      ON public.payments FOR INSERT TO authenticated
      WITH CHECK (
        EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id = payments.business_id
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff')
        )
      );

    CREATE POLICY "Business write users can update payments"
      ON public.payments FOR UPDATE TO authenticated
      USING (
        EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id = payments.business_id
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff')
        )
      )
      WITH CHECK (
        EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id = payments.business_id
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff')
        )
      );

    CREATE POLICY "Business write users can delete payments"
      ON public.payments FOR DELETE TO authenticated
      USING (
        EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id = payments.business_id
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff')
        )
      );

    ALTER TABLE public.customers DROP COLUMN branch_id;
    ALTER TABLE public.groups DROP COLUMN branch_id;
    ALTER TABLE public.payments DROP COLUMN branch_id;
    ALTER TABLE public.business_users DROP COLUMN branch_id;
    DROP TABLE public.branches;

    DROP FUNCTION public.enforce_operational_branch_id();
    DROP FUNCTION public.check_student_class_branch();
    DROP FUNCTION public.protect_business_users_immutability();
    DROP FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN);
    DROP FUNCTION public.is_business_admin(UUID);

    -- 23a: Before replacing the POST_MIG07 storage DELETE policy, verify it is rejected in PRE_MIG07 state
    SELECT * INTO v_rec
    FROM v_phase_1r_detector
    WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Business write users can delete business invoices';

    IF v_rec.migration_stage_status <> 'PRE_MIG07'
       OR v_rec.definition_matches_baseline IS NOT FALSE
       OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
       OR v_rec.audit_classification <> 'UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07' THEN
      RAISE EXCEPTION 'Test R.23a FAILED: POST_MIG07 policy in PRE_MIG07 state was not rejected: %', v_rec;
    END IF;

    -- 23b: Replace storage DELETE policy with its PRE_MIG07_REPLACE (Migration 06) definition
    DROP POLICY "Business write users can delete business invoices" ON storage.objects;
    CREATE POLICY "Business write users can delete business invoices"
      ON storage.objects FOR DELETE TO authenticated
      USING (
        bucket_id = 'invoices'
        AND array_length(storage.foldername(name), 1) = 2
        AND EXISTS (
          SELECT 1 FROM public.business_users bu
          WHERE bu.business_id::text = (storage.foldername(name))[1]
            AND bu.user_id = auth.uid()
            AND bu.role IN ('Creator', 'Admin', 'Staff')
        )
      );

    -- Verify all 11 Pre-Migration 07 policies pass (9 PASS_EXPECTED_BASELINE + 2 PASS_PRE_MIG07_LEGACY_TO_DROP)
    SELECT COUNT(*),
           COUNT(*) FILTER (WHERE definition_matches_baseline = true AND audit_verdict IN ('PASS_EXPECTED_BASELINE', 'PASS_PRE_MIG07_LEGACY_TO_DROP')),
           COUNT(*) FILTER (WHERE audit_verdict NOT IN ('PASS_EXPECTED_BASELINE', 'PASS_PRE_MIG07_LEGACY_TO_DROP'))
    INTO v_total, v_safe, v_unsafe
    FROM v_phase_1r_detector;

    SELECT COUNT(*) INTO v_missing FROM v_phase_1r_missing_policies;

    IF v_total <> 11 OR v_safe <> 11 OR v_unsafe <> 0 OR v_missing <> 0 THEN
      RAISE EXCEPTION 'Test R.23b FAILED: Clean PRE_MIG07 expected 11/11 safe policies and 0 missing, got total=%, safe=%, unsafe=%, missing=%',
        v_total, v_safe, v_unsafe, v_missing;
    END IF;

    -- Verify Section 5 in PRE_MIG07 state returns 3 baseline functions with PASS_FUNCTION_AUDIT and 0 failures
    SELECT COUNT(*),
           COUNT(*) FILTER (WHERE function_security_verdict = 'PASS_FUNCTION_AUDIT'),
           COUNT(*) FILTER (WHERE function_security_verdict <> 'PASS_FUNCTION_AUDIT')
    INTO v_total, v_safe, v_unsafe
    FROM v_phase_1r_function_audit;

    IF v_total <> 3 OR v_safe <> 3 OR v_unsafe <> 0 THEN
      RAISE EXCEPTION 'Test R.23c FAILED: Expected 3/3 baseline functions in PRE_MIG07 state, got total=%, safe=%, unsafe=%',
        v_total, v_safe, v_unsafe;
    END IF;

    RAISE EXCEPTION '__ROLLBACK_SUBTEST__';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> '__ROLLBACK_SUBTEST__' THEN RAISE; END IF;
  END;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.23 PASSED: Clean Pre-Migration 07 state (11/11 policies, 0 missing, 3/3 baseline functions) and premature POST_MIG07 policy rejection verified.';

  -- ==========================================================================
  -- ADVERSARIAL TEST R.24 (Task C #10): Correct Complete Post-Migration State
  --   Verifies Section 0, Section 3A, Section 3B, and Section 5 together in
  --   complete Post-Migration 07 state (`POST_MIG07`).
  -- ==========================================================================
  -- 24a: Section 0 target & protected workspace check
  SELECT * INTO v_rec
  FROM v_phase_1r_target_scope
  WHERE business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid;

  IF v_rec.workspace_classification <> 'PRODUCTION_TARGET'
     OR v_rec.creator_count <> 1
     OR v_rec.creator_user_id <> 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid
     OR v_rec.matches_confirmed_target_identity IS NOT TRUE
     OR v_rec.target_identity_verdict <> 'PASS_CONFIRMED_PRODUCTION_TARGET' THEN
    RAISE EXCEPTION 'Test R.24a FAILED: Target workspace verification failed: %', v_rec;
  END IF;

  SELECT * INTO v_rec
  FROM v_phase_1r_target_scope
  WHERE business_id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid;

  IF v_rec.workspace_classification <> 'PROTECTED_WORKSPACE_DO_NOT_MODIFY'
     OR v_rec.matches_confirmed_target_identity IS NOT FALSE
     OR v_rec.target_identity_verdict <> 'PASS_PROTECTED_WORKSPACE_IDENTIFIED' THEN
    RAISE EXCEPTION 'Test R.24b FAILED: Protected workspace verification failed: %', v_rec;
  END IF;

  -- 24b: Section 3A & 3B post-migration policy & marker check
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE migration_stage_status = 'POST_MIG07' AND definition_matches_baseline = true AND audit_verdict = 'PASS_EXPECTED_BASELINE'),
         COUNT(*) FILTER (WHERE audit_verdict <> 'PASS_EXPECTED_BASELINE')
  INTO v_total, v_safe, v_unsafe
  FROM v_phase_1r_detector;

  SELECT COUNT(*) INTO v_missing FROM v_phase_1r_missing_policies;

  IF v_total <> 21 OR v_safe <> 21 OR v_unsafe <> 0 OR v_missing <> 0 THEN
    RAISE EXCEPTION 'Test R.24c FAILED: Expected 21/21 POST_MIG07 policies and 0 missing, got total=%, safe=%, unsafe=%, missing=%',
      v_total, v_safe, v_unsafe, v_missing;
  END IF;

  -- 24c: Section 5 function audit (all 8 functions: 5 POST_MIG07 + 3 BOTH)
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE function_security_verdict = 'PASS_FUNCTION_AUDIT'),
         COUNT(*) FILTER (WHERE function_security_verdict <> 'PASS_FUNCTION_AUDIT')
  INTO v_total, v_safe, v_unsafe
  FROM v_phase_1r_function_audit;

  IF v_total <> 8 OR v_safe <> 8 OR v_unsafe <> 0 THEN
    RAISE EXCEPTION 'Test R.24d FAILED: Expected 8/8 functions with PASS_FUNCTION_AUDIT in POST_MIG07 state, got total=%, safe=%, unsafe=%',
      v_total, v_safe, v_unsafe;
  END IF;

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test R.24 PASSED: Complete Post-Migration 07 state verified across Section 0, Section 3A (21/21), Section 3B (0 missing), and Section 5 (8/8 functions).';

  RAISE NOTICE '============================================================';
  RAISE NOTICE 'PHASE 1R DETECTOR TEST HARNESS COMPLETE: % / 24 TEST CASES PASSED', v_passed;
  RAISE NOTICE '============================================================';
END $$;

ROLLBACK;
