-- ============================================================================
-- BIZTRACK PHASE 1Q: PRODUCTION TARGET & RLS INVENTORY DETECTOR TEST HARNESS
-- ============================================================================
-- PURPOSE:
--   Execution-verify the hardened Phase 1Q Production RLS, Target Scope,
--   Composite Migration-State, Stage-Separation & Function-Body Detector
--   (`phase_1q_production_rls_inventory.sql`) across 19 test cases on a
--   disposable local PostgreSQL 16 database (`biztrack_test`).
--
-- SAFETY GUARANTEE:
--   Entire test suite runs inside `BEGIN ... ROLLBACK;` so the local test
--   database is left completely unchanged after verification.
-- ============================================================================

BEGIN;

-- Create temporary views encapsulating the exact Section 0, Section 3A,
-- Section 3B & Section 5 queries from `phase_1q_production_rls_inventory.sql`.
CREATE OR REPLACE TEMP VIEW v_phase_1q_target_scope AS
SELECT
  b.id AS business_id,
  b.name AS business_name,
  CASE
    WHEN b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid THEN 'PRODUCTION_TARGET'
    WHEN b.id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid THEN 'PROTECTED_WORKSPACE_DO_NOT_MODIFY'
    ELSE 'OTHER_NON_TARGET_WORKSPACE'
  END AS workspace_classification,
  bu_creator.user_id AS creator_user_id,
  pr.full_name AS creator_full_name,
  pr.email AS creator_profile_email,
  (
    b.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid
    AND b.name = 'PUSAT TUISYEN AKADEMIK MEGA'
    AND bu_creator.user_id = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid
  ) AS matches_confirmed_target_identity,
  (SELECT COUNT(*) FROM public.business_users bu WHERE bu.business_id = b.id) AS total_members,
  (SELECT COUNT(*) FROM public.groups g WHERE g.business_id = b.id) AS total_classes,
  (SELECT COUNT(*) FROM public.customers c WHERE c.business_id = b.id) AS total_students,
  (SELECT COUNT(*) FROM public.payments p WHERE p.business_id = b.id) AS total_payments
FROM public.businesses b
LEFT JOIN public.business_users bu_creator
  ON bu_creator.business_id = b.id
 AND bu_creator.role = 'Creator'
LEFT JOIN public.profiles pr
  ON pr.id = bu_creator.user_id;

CREATE OR REPLACE TEMP VIEW v_phase_1q_detector AS
WITH migration_state AS (
  SELECT
    has_branches_table,
    branch_id_column_count,
    mig07_function_count,
    mig07_trigger_count,
    (
      has_branches_table
      AND branch_id_column_count = 4
      AND mig07_function_count = 5
      AND mig07_trigger_count = 5
    ) AS mig07_applied,
    (
      NOT has_branches_table
      AND branch_id_column_count = 0
      AND mig07_function_count = 0
      AND mig07_trigger_count = 0
    ) AS pre_mig07_clean,
    CASE
      WHEN has_branches_table
           AND branch_id_column_count = 4
           AND mig07_function_count = 5
           AND mig07_trigger_count = 5
        THEN 'POST_MIG07'
      WHEN NOT has_branches_table
           AND branch_id_column_count = 0
           AND mig07_function_count = 0
           AND mig07_trigger_count = 0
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
      ) AS branch_id_column_count,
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
      ) AS mig07_function_count,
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
      ) AS mig07_trigger_count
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

CREATE OR REPLACE TEMP VIEW v_phase_1q_missing_policies AS
WITH migration_state AS (
  SELECT
    (
      has_branches_table
      AND branch_id_column_count = 4
      AND mig07_function_count = 5
      AND mig07_trigger_count = 5
    ) AS mig07_applied,
    (
      NOT has_branches_table
      AND branch_id_column_count = 0
      AND mig07_function_count = 0
      AND mig07_trigger_count = 0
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
      ) AS branch_id_column_count,
      (
        SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.proname IN (
            'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
            'check_student_class_branch', 'enforce_operational_branch_id'
          )
      ) AS mig07_function_count,
      (
        SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE NOT t.tgisinternal AND n.nspname = 'public'
          AND t.tgname IN (
            'trg_protect_business_users_immutability', 'trg_check_student_class_branch',
            'trg_enforce_customer_branch', 'trg_enforce_group_branch', 'trg_enforce_payment_branch'
          )
      ) AS mig07_trigger_count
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
  AND p.policyname IS NULL;

CREATE OR REPLACE TEMP VIEW v_phase_1q_function_audit AS
SELECT
  n.nspname AS function_schema,
  p.proname AS function_name,
  pg_get_userbyid(p.proowner) AS owner,
  p.prosecdef AS is_security_definer,
  p.proconfig AS search_path_config,
  has_function_privilege('public', p.oid, 'EXECUTE') AS public_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  CASE
    WHEN p.proname IN (
      'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
      'check_student_class_branch', 'enforce_operational_branch_id'
    ) AND NOT p.prosecdef
      THEN 'FAIL_NOT_SECURITY_DEFINER'
    WHEN p.proname IN (
      'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
      'check_student_class_branch', 'enforce_operational_branch_id'
    ) AND pg_get_userbyid(p.proowner) <> 'postgres'
      THEN 'FAIL_OWNER_NOT_POSTGRES'
    WHEN p.proname IN (
      'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
      'check_student_class_branch', 'enforce_operational_branch_id'
    ) AND (p.proconfig IS NULL OR NOT ('search_path=public, pg_temp' = ANY(p.proconfig)))
      THEN 'FAIL_SEARCH_PATH_NOT_PINNED'
    WHEN p.proname IN (
      'is_business_admin', 'has_branch_access', 'protect_business_users_immutability',
      'check_student_class_branch', 'enforce_operational_branch_id'
    ) AND has_function_privilege('public', p.oid, 'EXECUTE')
      THEN 'FAIL_PUBLIC_EXECUTE_NOT_REVOKED'
    WHEN p.proname = 'has_branch_access'
         AND pg_get_functiondef(p.oid) ~* 'NOT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+public\.branches[^)]*is_active'
      THEN 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY'
    WHEN p.proname IN ('enforce_operational_branch_id', 'check_student_class_branch')
         AND pg_get_functiondef(p.oid) ~* 'SELECT\s+EXISTS\s*\(\s*SELECT\s+1\s+FROM\s+public\.branches[^)]*is_active'
      THEN 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY'
    ELSE 'PASS_FUNCTION_AUDIT'
  END AS function_security_verdict
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN (
    'is_business_admin',
    'has_branch_access',
    'protect_business_users_immutability',
    'check_student_class_branch',
    'enforce_operational_branch_id'
  );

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
  RAISE NOTICE 'STARTING PHASE 1Q TARGET & RLS INVENTORY DETECTOR TEST SUITE';
  RAISE NOTICE '============================================================';

  -- ==========================================================================
  -- TEST Q.1: Positive — Clean Post-Migration 07 Baseline (All 21 Expected Policies)
  -- ==========================================================================
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE definition_matches_baseline = true AND audit_verdict = 'PASS_EXPECTED_BASELINE'),
         COUNT(*) FILTER (WHERE audit_verdict <> 'PASS_EXPECTED_BASELINE')
  INTO v_total, v_safe, v_unsafe
  FROM v_phase_1q_detector;

  SELECT COUNT(*) INTO v_missing FROM v_phase_1q_missing_policies;

  IF v_total <> 21 OR v_safe <> 21 OR v_unsafe <> 0 OR v_missing <> 0 THEN
    RAISE EXCEPTION 'Test Q.1 FAILED: Expected 21/21 safe baseline policies and 0 missing, got total=%, safe=%, unsafe=%, missing=%',
      v_total, v_safe, v_unsafe, v_missing;
  END IF;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).';

  -- ==========================================================================
  -- TEST Q.2: Negative — Unknown Permissive SELECT Policy
  -- ==========================================================================
  CREATE POLICY "Temp debug view students"
    ON public.customers FOR SELECT TO authenticated USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Temp debug view students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME' THEN
    RAISE EXCEPTION 'Test Q.2 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Temp debug view students" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.2 PASSED: Unknown permissive SELECT policy detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.3: Negative — Unknown Permissive FOR ALL Policy
  -- ==========================================================================
  CREATE POLICY "Emergency admin all access"
    ON public.payments FOR ALL TO authenticated USING (true) WITH CHECK (true);

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Emergency admin all access';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND' THEN
    RAISE EXCEPTION 'Test Q.3 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Emergency admin all access" ON public.payments;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.3 PASSED: Unknown permissive FOR ALL policy detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.4: Negative — Policy Granted to PUBLIC
  -- ==========================================================================
  CREATE POLICY "Public read branches"
    ON public.branches FOR SELECT TO public USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'branches' AND policyname = 'Public read branches';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_POLICY_GRANTED_TO_PUBLIC'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE' THEN
    RAISE EXCEPTION 'Test Q.4 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Public read branches" ON public.branches;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.4 PASSED: Policy granted to PUBLIC detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.5: Negative — Expected Policy Name Changed to FOR ALL
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR ALL TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false))
    WITH CHECK (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL' THEN
    RAISE EXCEPTION 'Test Q.5 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.5 PASSED: Expected policy name changed to FOR ALL detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.6: Negative — Expected Policy Name Changed to PUBLIC
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO public
    USING (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC' THEN
    RAISE EXCEPTION 'Test Q.6 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.6 PASSED: Expected policy name changed to PUBLIC detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.7: Negative — Expected Policy Name with Broad USING Expression
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO authenticated
    USING (business_id IN (SELECT public.user_businesses()));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH' THEN
    RAISE EXCEPTION 'Test Q.7 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.7 PASSED: Expected policy name with broad USING expression detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.8: Negative — Expected Policy Name with Broad WITH CHECK Expression
  -- ==========================================================================
  DROP POLICY "Business write users can insert students" ON public.customers;
  CREATE POLICY "Business write users can insert students"
    ON public.customers FOR INSERT TO authenticated WITH CHECK (true);

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business write users can insert students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH' THEN
    RAISE EXCEPTION 'Test Q.8 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business write users can insert students" ON public.customers;
  CREATE POLICY "Business write users can insert students"
    ON public.customers FOR INSERT TO authenticated
    WITH CHECK (public.has_branch_access(business_id, branch_id, true));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.8 PASSED: Expected policy name with broad WITH CHECK expression detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.9: Negative — Unexpected & Tampered business_users UPDATE Policies
  -- ==========================================================================
  CREATE POLICY "Users can update own membership"
    ON public.business_users FOR UPDATE TO authenticated
    USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Users can update own membership';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY' THEN
    RAISE EXCEPTION 'Test Q.9a FAILED: %', v_rec;
  END IF;
  DROP POLICY "Users can update own membership" ON public.business_users;

  DROP POLICY "Admins can update business user branch and role" ON public.business_users;
  CREATE POLICY "Admins can update business user branch and role"
    ON public.business_users FOR UPDATE TO authenticated
    USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Admins can update business user branch and role';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_BUSINESS_USERS_WRITE_POLICY_TAMPERED' THEN
    RAISE EXCEPTION 'Test Q.9b FAILED: %', v_rec;
  END IF;

  DROP POLICY "Admins can update business user branch and role" ON public.business_users;
  CREATE POLICY "Admins can update business user branch and role"
    ON public.business_users FOR UPDATE TO authenticated
    USING (public.is_business_admin(business_id)) WITH CHECK (public.is_business_admin(business_id));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.9 PASSED: Unexpected & tampered business_users UPDATE policies detected.';

  -- ==========================================================================
  -- TEST Q.10: Negative — Unexpected & Mode-Changed RESTRICTIVE Policies
  -- ==========================================================================
  CREATE POLICY "Lockdown student reads to admins only"
    ON public.customers AS RESTRICTIVE FOR SELECT TO authenticated
    USING (public.is_business_admin(business_id));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Lockdown student reads to admins only';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY' THEN
    RAISE EXCEPTION 'Test Q.10a FAILED: %', v_rec;
  END IF;
  DROP POLICY "Lockdown student reads to admins only" ON public.customers;

  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers AS RESTRICTIVE FOR SELECT TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_RESTRICTIVE' THEN
    RAISE EXCEPTION 'Test Q.10b FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers FOR SELECT TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected.';

  -- ==========================================================================
  -- TEST Q.11: Negative — Legacy Pre-Migration 07 Policy Surviving Post-Migration 07
  -- ==========================================================================
  CREATE POLICY "Users can access data in their business"
    ON public.customers FOR ALL TO public
    USING (business_id IN (SELECT public.user_businesses()));

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07' THEN
    RAISE EXCEPTION 'Test Q.11 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Users can access data in their business" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.12: Uncertain Policy — MANUAL_REVIEW_REQUIRED (Non-Invoices Storage Policy)
  -- ==========================================================================
  CREATE POLICY "Users can view avatars bucket"
    ON storage.objects FOR SELECT TO authenticated USING (bucket_id = 'avatars');

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Users can view avatars bucket';

  IF v_rec.audit_verdict <> 'MANUAL_REVIEW_REQUIRED'
     OR v_rec.audit_classification <> 'MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)' THEN
    RAISE EXCEPTION 'Test Q.12 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Users can view avatars bucket" ON storage.objects;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.13: Negative — Missing Required Baseline Policy Detection (Section 3B)
  -- ==========================================================================
  DROP POLICY "Restrict business_users updates to admins" ON public.business_users;

  SELECT COUNT(*) INTO v_missing
  FROM v_phase_1q_missing_policies
  WHERE schemaname = 'public'
    AND tablename = 'business_users'
    AND policyname = 'Restrict business_users updates to admins'
    AND presence_status = 'MISSING_REQUIRED_BASELINE_POLICY';

  IF v_missing <> 1 THEN
    RAISE EXCEPTION 'Test Q.13 FAILED: Missing restrictive policy on business_users was not detected';
  END IF;

  CREATE POLICY "Restrict business_users updates to admins"
    ON public.business_users AS RESTRICTIVE FOR UPDATE TO authenticated
    USING (public.is_business_admin(business_id))
    WITH CHECK (public.is_business_admin(business_id));
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.13 PASSED: Missing required baseline policy detected by Section 3B.';

  -- ==========================================================================
  -- TEST Q.14: Reused Expected Policy Name on Wrong Table Detected
  -- ==========================================================================
  CREATE POLICY "Business members can view branches"
    ON public.customers FOR SELECT TO authenticated USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view branches';

  IF v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; REUSED_EXPECTED_NAME_ON_WRONG_TABLE' THEN
    RAISE EXCEPTION 'Test Q.14 FAILED: %', v_rec;
  END IF;

  DROP POLICY "Business members can view branches" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.14 PASSED: Expected policy name reused on wrong table detected.';

  -- ==========================================================================
  -- TEST Q.15: Negative — Inconsistent Partial Migration State Detection (Phase 1P Concern 1 Fix)
  --            Simulates a partial migration where `public.branches` is missing/renamed
  --            while `branch_id` columns, functions, and triggers still exist.
  -- ==========================================================================
  ALTER TABLE public.branches RENAME TO branches_partial_sim;

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.migration_stage_status <> 'INCONSISTENT_PARTIAL_MIGRATION_STATE'
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_INCONSISTENT_MIGRATION_STATE'
     OR v_rec.audit_classification <> 'UNSAFE_PARTIAL_OR_INCONSISTENT_MIGRATION_07_STATE' THEN
    RAISE EXCEPTION 'Test Q.15 FAILED: Partial migration state was not flagged: %', v_rec;
  END IF;

  ALTER TABLE public.branches_partial_sim RENAME TO branches;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.15 PASSED: Partial/inconsistent migration state detected across 4 structural markers (%).', v_rec.audit_verdict;

  -- ==========================================================================
  -- TEST Q.16: Section 0 Target Workspace & Protected Workspace Classification
  -- ==========================================================================
  SELECT * INTO v_rec
  FROM v_phase_1q_target_scope
  WHERE business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'::uuid;

  IF v_rec.workspace_classification <> 'PRODUCTION_TARGET'
     OR v_rec.creator_user_id <> 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid
     OR v_rec.creator_full_name <> 'NORHANA ABDUL RANI'
     OR v_rec.creator_profile_email <> 'akademikmega.admin@gmail.com'
     OR v_rec.matches_confirmed_target_identity IS NOT TRUE THEN
    RAISE EXCEPTION 'Test Q.16a FAILED: Target workspace row mismatch: %', v_rec;
  END IF;

  SELECT * INTO v_rec
  FROM v_phase_1q_target_scope
  WHERE business_id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid;

  IF v_rec.workspace_classification <> 'PROTECTED_WORKSPACE_DO_NOT_MODIFY'
     OR v_rec.matches_confirmed_target_identity IS NOT FALSE THEN
    RAISE EXCEPTION 'Test Q.16b FAILED: Protected workspace row mismatch: %', v_rec;
  END IF;

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.16 PASSED: Section 0 accurately classifies target 978d2b0c-6a2b-4c28-9000-71dc23f96781 (NORHANA ABDUL RANI) and protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad.';

  -- ==========================================================================
  -- TEST Q.17: Section 5 SECURITY DEFINER Function-Body & Privilege Audit (Phase 1P Concern 4 Fix)
  -- ==========================================================================
  SELECT COUNT(*) FILTER (WHERE function_security_verdict = 'PASS_FUNCTION_AUDIT'),
         COUNT(*) FILTER (WHERE function_security_verdict <> 'PASS_FUNCTION_AUDIT')
  INTO v_safe, v_unsafe
  FROM v_phase_1q_function_audit;

  IF v_safe <> 5 OR v_unsafe <> 0 THEN
    RAISE EXCEPTION 'Test Q.17a FAILED: Expected 5/5 PASS_FUNCTION_AUDIT, got safe=%, unsafe=%', v_safe, v_unsafe;
  END IF;

  -- Simulate security-downgrade regression in has_branch_access (re-introducing `is_active = true` in NOT EXISTS)
  CREATE OR REPLACE FUNCTION public.has_branch_access(
    p_business_id UUID,
    p_record_branch_id UUID,
    p_require_write BOOLEAN DEFAULT false
  )
  RETURNS BOOLEAN
  LANGUAGE sql
  SECURITY DEFINER
  SET search_path = public, pg_temp
  STABLE
  AS $fn$
    SELECT EXISTS (
      SELECT 1 FROM public.business_users bu
      WHERE bu.business_id = p_business_id AND bu.user_id = auth.uid()
        AND NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id AND b.is_active = true)
    );
  $fn$;
  ALTER FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) FROM PUBLIC;
  GRANT EXECUTE ON FUNCTION public.has_branch_access(UUID, UUID, BOOLEAN) TO authenticated;

  SELECT * INTO v_rec
  FROM v_phase_1q_function_audit
  WHERE function_name = 'has_branch_access';

  IF v_rec.function_security_verdict <> 'FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY' THEN
    RAISE EXCEPTION 'Test Q.17b FAILED: Multi-branch downgrade regression in has_branch_access was not caught: %', v_rec;
  END IF;

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.17 PASSED: Section 5 function-body auditor detects multi-branch downgrade regression (%).', v_rec.function_security_verdict;

  -- ==========================================================================
  -- TEST Q.18: Clean Pre-Migration 07 (Migration 06) Baseline & Tampered Pre-Mig07 Detection
  --            Simulate genuine Pre-Migration 07 state by dropping the 5 Mig07 triggers,
  --            dropping the 4 branch_id columns, dropping public.branches, and dropping
  --            the 5 Mig07 functions inside the transaction.
  -- ==========================================================================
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

  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

  IF v_rec.migration_stage_status <> 'PRE_MIG07'
     OR v_rec.definition_matches_baseline IS NOT TRUE
     OR v_rec.audit_verdict <> 'PASS_PRE_MIG07_LEGACY_TO_DROP'
     OR v_rec.audit_classification <> 'LEGACY_PRE_MIG07_FOR_ALL_PUBLIC_POLICY (DROPPED_BY_MIG07)' THEN
    RAISE EXCEPTION 'Test Q.18a FAILED: Clean Pre-Migration 07 legacy policy not recognized: %', v_rec;
  END IF;

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.18 PASSED: Clean Pre-Migration 07 state (0/4 structural markers) recognized accurately (%).', v_rec.audit_classification;

  -- ==========================================================================
  -- TEST Q.19: Strict Stage Separation — POST_MIG07 Policy Present Before Migration 07
  --             Rejected as Unsafe (Addresses Phase 1P Concern 2)
  -- ==========================================================================
  -- In this clean PRE_MIG07 state, inject the POST_MIG07 storage.objects DELETE policy
  -- (which joins public.payments). In Phase 1P this was accepted via `IN (..., 'POST_MIG07')`.
  -- In Phase 1Q it MUST be rejected as FAIL_UNSAFE_POLICY_DETECTED (`UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07`).
  SELECT * INTO v_rec
  FROM v_phase_1q_detector
  WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Business write users can delete business invoices';

  IF v_rec.migration_stage_status <> 'PRE_MIG07'
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07'
     OR v_rec.violation_flags <> 'POST_MIG07_POLICY_ACTIVE_BEFORE_MIG07' THEN
    RAISE EXCEPTION 'Test Q.19 FAILED: POST_MIG07 policy present in PRE_MIG07 state was not rejected: %', v_rec;
  END IF;

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test Q.19 PASSED: POST_MIG07 policy present before Migration 07 rejected as unsafe (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  RAISE NOTICE '============================================================';
  RAISE NOTICE 'PHASE 1Q DETECTOR TEST HARNESS COMPLETE: % / 19 TEST CASES PASSED', v_passed;
  RAISE NOTICE '============================================================';
END $$;

ROLLBACK;
