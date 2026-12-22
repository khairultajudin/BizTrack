-- ============================================================
-- BIZTRACK MIGRATION 10: BRANCH STAFF ADD TEACHER (DIRECTORY ONLY)
-- ============================================================
-- Target Business: PUSAT TUISYEN AKADEMIK MEGA (UUID: 978d2b0c-6a2b-4c28-9000-71dc23f96781)
-- Protected Workspace (DO NOT TOUCH): Akademik Mega (UUID: ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad)
--
-- Scope:
--   1. Adds SECURITY DEFINER RPC public.create_branch_teacher(p_business_id, p_name, p_role)
--      so branch-assigned Staff (e.g. Pauh Jaya / Kelisa Emas staff) can add new teachers
--      directly to their own active branch without waiting for Admin.
--   2. Server-derived branch binding:
--      - Derives branch_id strictly from public.business_users for (p_business_id, auth.uid()).
--      - Never accepts a client-supplied branch_id, salary_type, salary_amount, phone, or notes.
--      - Inserts into public.staff (branch_id = staff's branch, salary_type = 'Monthly',
--        salary_amount = 0, phone = NULL, notes = NULL) and public.staff_branch_assignments.
--      - Records a non-sensitive audit entry in public.activity_logs.
--   3. Preserves all Migration 08 & Migration 09 security boundaries:
--      - Direct INSERT/UPDATE/DELETE on public.staff remain REVOKED from authenticated.
--      - Direct INSERT/UPDATE/DELETE on public.staff_branch_assignments remain restricted
--        to public.is_salary_authorized(business_id).
--      - Branch Staff still cannot view/modify salaries, phones, notes, other branches'
--        teachers, or edit/delete existing teacher records.
--      - Unassigned Staff, inactive-branch Staff, ReadOnly, Generic Admin/Creator, and
--        cross-business callers are rejected fail-closed.
-- ============================================================

BEGIN;

-- ------------------------------------------------------------
-- 1. PRE-MIGRATION SAFETY CHECKS
-- ------------------------------------------------------------
DO $$
DECLARE
  v_target_biz_id CONSTANT UUID := '978d2b0c-6a2b-4c28-9000-71dc23f96781';
  v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad';
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.businesses WHERE id = v_target_biz_id) THEN
    RAISE EXCEPTION 'Migration 10 aborted: Target business % does not exist.', v_target_biz_id;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'is_salary_authorized'
  ) THEN
    RAISE EXCEPTION 'Migration 10 aborted: Migration 08 prerequisite public.is_salary_authorized() is missing.';
  END IF;

  IF to_regclass('public.staff_branch_assignments') IS NULL THEN
    RAISE EXCEPTION 'Migration 10 aborted: Migration 09 prerequisite public.staff_branch_assignments is missing.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.branches WHERE business_id = v_protected_biz_id
  ) THEN
    RAISE EXCEPTION 'Migration 10 aborted: Protected workspace % has unexpected branches.', v_protected_biz_id;
  END IF;
END $$;

-- ------------------------------------------------------------
-- 2. SECURE RPC: public.create_branch_teacher
--    Allows branch-assigned Staff in a multi-branch business to
--    add a teacher to their own active branch only.
-- ------------------------------------------------------------
DROP FUNCTION IF EXISTS public.create_branch_teacher(UUID, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.create_branch_teacher(
  p_business_id UUID,
  p_name TEXT,
  p_role TEXT DEFAULT 'Teacher'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user_id UUID;
  v_user_role TEXT;
  v_user_branch_id UUID;
  v_branch_active BOOLEAN;
  v_name_trimmed TEXT;
  v_role_clean TEXT;
  v_teacher_id UUID;
  v_actor_profile_id UUID;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_business_id IS NULL THEN
    RAISE EXCEPTION 'Business ID is required.';
  END IF;

  v_name_trimmed := TRIM(p_name);
  IF v_name_trimmed IS NULL OR v_name_trimmed = '' THEN
    RAISE EXCEPTION 'Teacher name is required.';
  END IF;

  v_role_clean := COALESCE(NULLIF(TRIM(p_role), ''), 'Teacher');

  SELECT bu.role, bu.branch_id
  INTO v_user_role, v_user_branch_id
  FROM public.business_users bu
  WHERE bu.business_id = p_business_id
    AND bu.user_id = v_user_id
  LIMIT 1;

  IF v_user_role IS NULL OR v_user_role <> 'Staff' THEN
    RAISE EXCEPTION 'Access denied: Only branch-assigned staff can create teachers via this action.';
  END IF;

  IF v_user_branch_id IS NULL THEN
    RAISE EXCEPTION 'Access denied: Staff user is not assigned to a branch.';
  END IF;

  SELECT b.is_active
  INTO v_branch_active
  FROM public.branches b
  WHERE b.id = v_user_branch_id
    AND b.business_id = p_business_id;

  IF NOT FOUND OR NOT COALESCE(v_branch_active, FALSE) THEN
    RAISE EXCEPTION 'Access denied: Assigned branch is invalid or inactive.';
  END IF;

  INSERT INTO public.staff (
    business_id,
    branch_id,
    name,
    role,
    phone,
    salary_type,
    salary_amount,
    notes
  ) VALUES (
    p_business_id,
    v_user_branch_id,
    v_name_trimmed,
    v_role_clean,
    NULL,
    'Monthly',
    0,
    NULL
  )
  RETURNING id INTO v_teacher_id;

  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user_id) THEN
    v_actor_profile_id := v_user_id;
  ELSE
    v_actor_profile_id := NULL;
  END IF;

  INSERT INTO public.staff_branch_assignments (
    business_id,
    staff_id,
    branch_id,
    created_by
  ) VALUES (
    p_business_id,
    v_teacher_id,
    v_user_branch_id,
    v_actor_profile_id
  )
  ON CONFLICT (staff_id, branch_id) DO NOTHING;

  IF v_actor_profile_id IS NOT NULL THEN
    INSERT INTO public.activity_logs (
      business_id,
      user_id,
      module,
      action,
      old_value,
      new_value
    ) VALUES (
      p_business_id,
      v_actor_profile_id,
      'teachers',
      'branch_staff_create_teacher',
      NULL,
      jsonb_build_object(
        'staff_id', v_teacher_id,
        'branch_id', v_user_branch_id,
        'name', v_name_trimmed,
        'role', v_role_clean
      )
    );
  END IF;

  RETURN v_teacher_id;
END;
$$;

ALTER FUNCTION public.create_branch_teacher(UUID, TEXT, TEXT) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.create_branch_teacher(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_branch_teacher(UUID, TEXT, TEXT) TO authenticated;

-- ------------------------------------------------------------
-- 3. POST-MIGRATION INVARIANT CHECK (PROTECTED WORKSPACE UNTOUCHED)
-- ------------------------------------------------------------
DO $$
DECLARE
  v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad';
  v_protected_rows INT;
BEGIN
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff_branch_assignments WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff WHERE business_id = v_protected_biz_id AND branch_id IS NOT NULL)
  INTO v_protected_rows;

  IF v_protected_rows > 0 THEN
    RAISE EXCEPTION 'Safety invariant violated: Protected workspace % was modified.', v_protected_biz_id;
  END IF;
END $$;

COMMIT;
