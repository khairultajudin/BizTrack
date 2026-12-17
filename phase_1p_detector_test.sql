-- ============================================================================
-- BIZTRACK PHASE 1P: PRODUCTION RLS INVENTORY DETECTOR TEST HARNESS
-- ============================================================================
-- PURPOSE:
--   Execution-verify the hardened Section 3A & Section 3B RLS Policy Detector
--   in `phase_1p_production_rls_inventory.sql` against 14 positive and negative
--   test cases on a disposable local PostgreSQL 16 database.
--
-- SAFETY GUARANTEE:
--   Entire test suite runs inside `BEGIN ... ROLLBACK;` so the local test
--   database is left completely unchanged after verification.
-- ============================================================================

BEGIN;

-- Create temporary views encapsulating the exact Section 3A & 3B queries from
-- `phase_1p_production_rls_inventory.sql` so assertions inspect the identical logic.
CREATE OR REPLACE TEMP VIEW v_phase_1p_detector AS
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
    WHEN definition_matches_baseline AND baseline_stage = 'PRE_MIG07_DROP'
      THEN 'PASS_PRE_MIG07_LEGACY_TO_DROP'
    WHEN definition_matches_baseline AND baseline_stage IN ('POST_MIG07', 'BOTH', 'PRE_MIG07_REPLACE')
      THEN 'PASS_EXPECTED_BASELINE'
    WHEN raw_tuple_matches_any_stage AND mig07_applied AND baseline_stage IN ('PRE_MIG07_DROP', 'PRE_MIG07_REPLACE')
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
  ) AS violation_flags
FROM evaluated_policies;

CREATE OR REPLACE TEMP VIEW v_phase_1p_missing_policies AS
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
    ('public', 'groups', 'Business members can view classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can insert classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can update classes', 'POST_MIG07'),
    ('public', 'groups', 'Business write users can delete classes', 'POST_MIG07'),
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
  'MISSING_REQUIRED_BASELINE_POLICY'::text AS presence_status
FROM required_stage_policies rsp
CROSS JOIN migration_state ms
LEFT JOIN pg_policies p
  ON p.schemaname = rsp.schemaname
 AND p.tablename = rsp.tablename
 AND p.policyname = rsp.policyname
WHERE (rsp.required_stage = 'BOTH' OR (ms.mig07_applied AND rsp.required_stage = 'POST_MIG07'))
  AND p.policyname IS NULL;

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
  RAISE NOTICE 'STARTING PHASE 1P RLS INVENTORY DETECTOR TEST SUITE';
  RAISE NOTICE '============================================================';

  -- ==========================================================================
  -- TEST P.1: Positive — Clean Post-Migration 07 Baseline (All 21 Expected Policies)
  -- ==========================================================================
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE definition_matches_baseline = true AND audit_verdict = 'PASS_EXPECTED_BASELINE'),
         COUNT(*) FILTER (WHERE audit_verdict <> 'PASS_EXPECTED_BASELINE')
  INTO v_total, v_safe, v_unsafe
  FROM v_phase_1p_detector;

  SELECT COUNT(*) INTO v_missing FROM v_phase_1p_missing_policies;

  IF v_total <> 21 OR v_safe <> 21 OR v_unsafe <> 0 OR v_missing <> 0 THEN
    RAISE EXCEPTION 'Test P.1 FAILED: Expected 21/21 safe baseline policies and 0 missing, got total=%, safe=%, unsafe=%, missing=%',
      v_total, v_safe, v_unsafe, v_missing;
  END IF;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).';

  -- ==========================================================================
  -- TEST P.2: Negative — Unknown Permissive SELECT Policy
  -- ==========================================================================
  CREATE POLICY "Temp debug view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Temp debug view students';

  IF v_rec.is_permissive IS NOT TRUE
     OR v_rec.is_for_all IS NOT FALSE
     OR v_rec.grants_to_public IS NOT FALSE
     OR v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME' THEN
    RAISE EXCEPTION 'Test P.2 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Temp debug view students" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.2 PASSED: Unknown permissive SELECT policy detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.3: Negative — Unknown Permissive FOR ALL Policy
  -- ==========================================================================
  CREATE POLICY "Emergency admin all access"
    ON public.payments
    FOR ALL
    TO authenticated
    USING (true)
    WITH CHECK (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'payments' AND policyname = 'Emergency admin all access';

  IF v_rec.is_permissive IS NOT TRUE
     OR v_rec.is_for_all IS NOT TRUE
     OR v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND' THEN
    RAISE EXCEPTION 'Test P.3 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Emergency admin all access" ON public.payments;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.3 PASSED: Unknown permissive FOR ALL policy detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.4: Negative — Policy Granted to PUBLIC
  -- ==========================================================================
  CREATE POLICY "Public read branches"
    ON public.branches
    FOR SELECT
    TO public
    USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'branches' AND policyname = 'Public read branches';

  IF v_rec.grants_to_public IS NOT TRUE
     OR v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_POLICY_GRANTED_TO_PUBLIC'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE' THEN
    RAISE EXCEPTION 'Test P.4 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Public read branches" ON public.branches;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.4 PASSED: Policy granted to PUBLIC detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.5: Negative — Expected Policy Name Changed to FOR ALL
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR ALL
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false))
    WITH CHECK (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.is_for_all IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL'
     OR v_rec.violation_flags <> 'CMD_MISMATCH(expected=SELECT,actual=ALL); WITH_CHECK_EXPRESSION_MISMATCH; BROAD_FOR_ALL_COMMAND' THEN
    RAISE EXCEPTION 'Test P.5 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.5 PASSED: Expected policy name changed to FOR ALL detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.6: Negative — Expected Policy Name Changed to PUBLIC
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO public
    USING (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.grants_to_public IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC'
     OR v_rec.violation_flags <> 'ROLES_MISMATCH(expected={authenticated},actual={public}); GRANTED_TO_PUBLIC_ROLE' THEN
    RAISE EXCEPTION 'Test P.6 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.6 PASSED: Expected policy name changed to PUBLIC detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.7: Negative — Expected Policy Name with Unexpectedly Broad USING Expression
  -- ==========================================================================
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (business_id IN (SELECT public.user_businesses()));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.is_permissive IS NOT TRUE
     OR v_rec.is_for_all IS NOT FALSE
     OR v_rec.grants_to_public IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH'
     OR v_rec.violation_flags <> 'USING_EXPRESSION_MISMATCH' THEN
    RAISE EXCEPTION 'Test P.7 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.7 PASSED: Expected policy name with unexpectedly broad USING expression detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.8: Negative — Expected Policy Name with Unexpectedly Broad WITH CHECK Expression
  -- ==========================================================================
  DROP POLICY "Business write users can insert students" ON public.customers;
  CREATE POLICY "Business write users can insert students"
    ON public.customers
    FOR INSERT
    TO authenticated
    WITH CHECK (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business write users can insert students';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH'
     OR v_rec.violation_flags <> 'WITH_CHECK_EXPRESSION_MISMATCH' THEN
    RAISE EXCEPTION 'Test P.8 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Business write users can insert students" ON public.customers;
  CREATE POLICY "Business write users can insert students"
    ON public.customers
    FOR INSERT
    TO authenticated
    WITH CHECK (public.has_branch_access(business_id, branch_id, true));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.8 PASSED: Expected policy name with unexpectedly broad WITH CHECK expression detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.9: Negative — Unexpected business_users UPDATE Policy (Unknown & Tampered Expected)
  -- ==========================================================================
  -- P.9a: Unknown UPDATE policy on business_users
  CREATE POLICY "Users can update own membership"
    ON public.business_users
    FOR UPDATE
    TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Users can update own membership';

  IF v_rec.is_business_users_write IS NOT TRUE
     OR v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; UNAUTHORIZED_BUSINESS_USERS_WRITE' THEN
    RAISE EXCEPTION 'Test P.9a FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Users can update own membership" ON public.business_users;

  -- P.9b: Expected business_users UPDATE policy name tampered to allow non-admins
  DROP POLICY "Admins can update business user branch and role" ON public.business_users;
  CREATE POLICY "Admins can update business user branch and role"
    ON public.business_users
    FOR UPDATE
    TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'business_users' AND policyname = 'Admins can update business user branch and role';

  IF v_rec.is_business_users_write IS NOT TRUE
     OR v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_BUSINESS_USERS_WRITE_POLICY_TAMPERED'
     OR v_rec.violation_flags <> 'USING_EXPRESSION_MISMATCH; WITH_CHECK_EXPRESSION_MISMATCH; UNAUTHORIZED_BUSINESS_USERS_WRITE' THEN
    RAISE EXCEPTION 'Test P.9b FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Admins can update business user branch and role" ON public.business_users;
  CREATE POLICY "Admins can update business user branch and role"
    ON public.business_users
    FOR UPDATE
    TO authenticated
    USING (public.is_business_admin(business_id))
    WITH CHECK (public.is_business_admin(business_id));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.9 PASSED: Unexpected & tampered business_users UPDATE policies detected (P.9a & P.9b).';

  -- ==========================================================================
  -- TEST P.10: Negative — Unexpected RESTRICTIVE Policy Blocking Legitimate Access
  -- ==========================================================================
  -- P.10a: Unknown RESTRICTIVE policy on customers
  CREATE POLICY "Lockdown student reads to admins only"
    ON public.customers
    AS RESTRICTIVE
    FOR SELECT
    TO authenticated
    USING (public.is_business_admin(business_id));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Lockdown student reads to admins only';

  IF v_rec.is_permissive IS NOT FALSE
     OR v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; UNEXPECTED_RESTRICTIVE_POLICY' THEN
    RAISE EXCEPTION 'Test P.10a FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Lockdown student reads to admins only" ON public.customers;

  -- P.10b: Expected PERMISSIVE policy changed to AS RESTRICTIVE
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    AS RESTRICTIVE
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view students';

  IF v_rec.is_permissive IS NOT FALSE
     OR v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_CHANGED_TO_RESTRICTIVE'
     OR v_rec.violation_flags <> 'PERMISSIVE_MISMATCH(expected=PERMISSIVE,actual=RESTRICTIVE); UNEXPECTED_RESTRICTIVE_POLICY' THEN
    RAISE EXCEPTION 'Test P.10b FAILED: Unexpected detector row: %', v_rec;
  END IF;

  -- Restore exact baseline policy
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected (P.10a & P.10b).';

  -- ==========================================================================
  -- TEST P.11: Negative — Legacy Pre-Migration 07 Policy Surviving Post-Migration 07
  -- ==========================================================================
  CREATE POLICY "Users can access data in their business"
    ON public.customers
    FOR ALL
    TO public
    USING (business_id IN (SELECT public.user_businesses()));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07' THEN
    RAISE EXCEPTION 'Test P.11 FAILED: Unexpected detector row: %', v_rec;
  END IF;

  DROP POLICY "Users can access data in their business" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected (%).',
    v_rec.audit_classification;

  -- ==========================================================================
  -- TEST P.12: Uncertain Policy — MANUAL_REVIEW_REQUIRED (Non-Invoices Storage Policy)
  -- ==========================================================================
  CREATE POLICY "Users can view avatars bucket"
    ON storage.objects
    FOR SELECT
    TO authenticated
    USING (bucket_id = 'avatars');

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Users can view avatars bucket';

  IF v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'MANUAL_REVIEW_REQUIRED'
     OR v_rec.audit_classification <> 'MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)' THEN
    RAISE EXCEPTION 'Test P.12 FAILED: Uncertain policy was not flagged MANUAL_REVIEW_REQUIRED: %', v_rec;
  END IF;

  DROP POLICY "Users can view avatars bucket" ON storage.objects;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED (%).',
    v_rec.audit_classification;

  -- ==========================================================================
  -- TEST P.13: Negative — Missing Required Baseline Policy Detection (Section 3B)
  -- ==========================================================================
  DROP POLICY "Restrict business_users updates to admins" ON public.business_users;

  SELECT COUNT(*) INTO v_missing
  FROM v_phase_1p_missing_policies
  WHERE schemaname = 'public'
    AND tablename = 'business_users'
    AND policyname = 'Restrict business_users updates to admins'
    AND presence_status = 'MISSING_REQUIRED_BASELINE_POLICY';

  IF v_missing <> 1 THEN
    RAISE EXCEPTION 'Test P.13 FAILED: Missing restrictive policy on business_users was not detected by Section 3B';
  END IF;

  -- Restore exact baseline policy
  CREATE POLICY "Restrict business_users updates to admins"
    ON public.business_users
    AS RESTRICTIVE
    FOR UPDATE
    TO authenticated
    USING (public.is_business_admin(business_id))
    WITH CHECK (public.is_business_admin(business_id));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.13 PASSED: Missing required baseline policy detected by Section 3B.';

  -- ==========================================================================
  -- TEST P.14: Reused Expected Policy Name on Wrong Table Detected
  -- ==========================================================================
  CREATE POLICY "Business members can view branches"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Business members can view branches';

  IF v_rec.is_known_policy_name IS NOT FALSE
     OR v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY'
     OR v_rec.violation_flags <> 'UNKNOWN_POLICY_NAME; REUSED_EXPECTED_NAME_ON_WRONG_TABLE' THEN
    RAISE EXCEPTION 'Test P.14 FAILED: Expected policy name reused on wrong table not properly flagged: %', v_rec;
  END IF;

  DROP POLICY "Business members can view branches" ON public.customers;
  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.14 PASSED: Expected policy name reused on wrong table detected (%, flags=%).',
    v_rec.audit_classification, v_rec.violation_flags;

  -- ==========================================================================
  -- TEST P.15: Pre-Migration 07 (Migration 06) Baseline & Tampered Pre-Mig07 Detection
  -- ==========================================================================
  -- Simulate Pre-Migration 07 state by renaming public.branches temporarily
  ALTER TABLE public.branches RENAME TO branches_premig_sim;

  -- Replace Migration 07 customers policies with Pre-Migration 07 legacy policy
  DROP POLICY "Business members can view students" ON public.customers;
  CREATE POLICY "Users can access data in their business"
    ON public.customers
    FOR ALL
    TO public
    USING (business_id IN (SELECT public.user_businesses()));

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

  IF v_rec.is_known_policy_name IS NOT TRUE
     OR v_rec.definition_matches_baseline IS NOT TRUE
     OR v_rec.audit_verdict <> 'PASS_PRE_MIG07_LEGACY_TO_DROP'
     OR v_rec.audit_classification <> 'LEGACY_PRE_MIG07_FOR_ALL_PUBLIC_POLICY (DROPPED_BY_MIG07)' THEN
    RAISE EXCEPTION 'Test P.15a FAILED: Pre-Migration 07 legacy policy not recognized: %', v_rec;
  END IF;

  -- Tamper with Pre-Migration 07 legacy policy USING expression -> MUST FAIL
  DROP POLICY "Users can access data in their business" ON public.customers;
  CREATE POLICY "Users can access data in their business"
    ON public.customers
    FOR ALL
    TO public
    USING (true);

  SELECT * INTO v_rec
  FROM v_phase_1p_detector
  WHERE schemaname = 'public' AND tablename = 'customers' AND policyname = 'Users can access data in their business';

  IF v_rec.definition_matches_baseline IS NOT FALSE
     OR v_rec.audit_verdict <> 'FAIL_UNSAFE_POLICY_DETECTED'
     OR v_rec.audit_classification <> 'UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH' THEN
    RAISE EXCEPTION 'Test P.15b FAILED: Tampered Pre-Migration 07 legacy policy was not flagged unsafe: %', v_rec;
  END IF;

  -- Restore Post-Migration 07 state
  DROP POLICY "Users can access data in their business" ON public.customers;
  ALTER TABLE public.branches_premig_sim RENAME TO branches;
  CREATE POLICY "Business members can view students"
    ON public.customers
    FOR SELECT
    TO authenticated
    USING (public.has_branch_access(business_id, branch_id, false));

  v_passed := v_passed + 1;
  RAISE NOTICE 'Test P.15 PASSED: Pre-Migration 07 legacy baseline and tampered pre-migration policy detection verified.';

  RAISE NOTICE '============================================================';
  RAISE NOTICE 'PHASE 1P DETECTOR TEST HARNESS COMPLETE: % / 15 TEST CASES PASSED', v_passed;
  RAISE NOTICE '============================================================';
END $$;

-- ============================================================================
-- LIVE TABULAR OUTPUT DEMONSTRATION (ROLLED BACK IMMEDIATELY AFTER SELECT)
-- Injects all required unsafe policy archetypes simultaneously alongside
-- valid baseline policies to demonstrate Section 3A output formatting.
-- ============================================================================
CREATE POLICY "Temp debug view students"
  ON public.customers FOR SELECT TO authenticated USING (true);

CREATE POLICY "Emergency admin all access"
  ON public.payments FOR ALL TO authenticated USING (true) WITH CHECK (true);

CREATE POLICY "Public read branches"
  ON public.branches FOR SELECT TO public USING (true);

DROP POLICY "Business members can view students" ON public.customers;
CREATE POLICY "Business members can view students"
  ON public.customers FOR ALL TO authenticated
  USING (public.has_branch_access(business_id, branch_id, false))
  WITH CHECK (public.has_branch_access(business_id, branch_id, false));

DROP POLICY "Business members can view classes" ON public.groups;
CREATE POLICY "Business members can view classes"
  ON public.groups FOR SELECT TO public
  USING (public.has_branch_access(business_id, branch_id, false));

DROP POLICY "Business members can view payments" ON public.payments;
CREATE POLICY "Business members can view payments"
  ON public.payments FOR SELECT TO authenticated
  USING (business_id IN (SELECT public.user_businesses()));

CREATE POLICY "Users can update own membership"
  ON public.business_users FOR UPDATE TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

CREATE POLICY "Lockdown student reads to admins only"
  ON public.customers AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.is_business_admin(business_id));

CREATE POLICY "Users can view avatars bucket"
  ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'avatars');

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
  audit_verdict,
  audit_classification,
  violation_flags
FROM v_phase_1p_detector
ORDER BY
  CASE WHEN definition_matches_baseline THEN 2 ELSE 0 END,
  schemaname,
  tablename,
  policyname;

ROLLBACK;
