-- ============================================================
-- BIZTRACK MIGRATION 11: BRANCH STAFF EDIT TEACHER (NAME & ROLE ONLY)
-- ============================================================
-- Target Business: PUSAT TUISYEN AKADEMIK MEGA (UUID: 978d2b0c-6a2b-4c28-9000-71dc23f96781)
-- Protected Workspace (DO NOT TOUCH): Akademik Mega (UUID: ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad)
--
-- Scope:
--   1. Adds SECURITY DEFINER RPC public.update_branch_teacher(
--        p_business_id, p_teacher_id, p_name, p_role
--      ) so branch-assigned Staff can correct typos in Teacher Name and Role
--      for teachers belonging exclusively to their own active branch.
--   2. Strict security & isolation guarantees:
--      - Derives staff's branch_id strictly from public.business_users for
--        (p_business_id, auth.uid()). Never accepts a client-supplied branch_id.
--      - Rejects if caller is not role = 'Staff', has no assigned branch, or
--        assigned branch is inactive/invalid.
--      - Rejects if target teacher is not active in p_business_id or is not
--        assigned to the staff's branch in public.staff_branch_assignments.
--      - Rejects if target teacher is shared across multiple branches
--        (assigned to any branch_id <> staff's branch), instructing Staff to
--        ask Admin to edit shared multi-branch teachers.
--      - Updates ONLY public.staff.name and public.staff.role; salary_type,
--        salary_amount, phone, notes, branch_id, and assignments remain untouched.
--      - Records a non-sensitive before/after audit entry in public.activity_logs.
--   3. Preserves all Migration 08, 09 & 10 security boundaries:
--      - Direct INSERT/UPDATE/DELETE on public.staff remain REVOKED from authenticated.
--      - Delete remains strictly Admin (Puan Hana) only via public.delete_teacher.
--      - Generic Admin/Creator, ReadOnly, Unassigned Staff, and cross-business
--        callers are rejected fail-closed.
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
    RAISE EXCEPTION 'Migration 11 aborted: Target business % does not exist.', v_target_biz_id;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'is_salary_authorized'
  ) THEN
    RAISE EXCEPTION 'Migration 11 aborted: Migration 08 prerequisite public.is_salary_authorized() is missing.';
  END IF;

  IF to_regclass('public.staff_branch_assignments') IS NULL THEN
    RAISE EXCEPTION 'Migration 11 aborted: Migration 09 prerequisite public.staff_branch_assignments is missing.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'create_branch_teacher'
  ) THEN
    RAISE EXCEPTION 'Migration 11 aborted: Migration 10 prerequisite public.create_branch_teacher() is missing.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.branches WHERE business_id = v_protected_biz_id
  ) THEN
    RAISE EXCEPTION 'Migration 11 aborted: Protected workspace % has unexpected branches.', v_protected_biz_id;
  END IF;
END $$;

-- ------------------------------------------------------------
-- 2. SECURE RPC: public.update_branch_teacher
--    Allows branch-assigned Staff to edit ONLY name & role of
--    teachers assigned exclusively to their own active branch.
-- ------------------------------------------------------------
DROP FUNCTION IF EXISTS public.update_branch_teacher(UUID, UUID, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.update_branch_teacher(
  p_business_id UUID,
  p_teacher_id UUID,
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
  v_old_name TEXT;
  v_old_role TEXT;
  v_updated_id UUID;
  v_actor_profile_id UUID;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_business_id IS NULL THEN
    RAISE EXCEPTION 'Business ID is required.';
  END IF;

  IF p_teacher_id IS NULL THEN
    RAISE EXCEPTION 'Teacher ID is required.';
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
    RAISE EXCEPTION 'Access denied: Only branch-assigned staff can edit branch teachers via this action.';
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

  -- Confirm active teacher exists in this business AND is assigned to staff's branch
  SELECT s.name, s.role
  INTO v_old_name, v_old_role
  FROM public.staff s
  WHERE s.id = p_teacher_id
    AND s.business_id = p_business_id
    AND s.deleted_at IS NULL
    AND EXISTS (
      SELECT 1
      FROM public.staff_branch_assignments sba
      WHERE sba.business_id = p_business_id
        AND sba.staff_id = s.id
        AND sba.branch_id = v_user_branch_id
    );

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Access denied: You can only edit active teachers assigned to your branch.';
  END IF;

  -- Protect shared multi-branch teachers so one branch cannot overwrite another branch's shared teacher
  IF EXISTS (
    SELECT 1
    FROM public.staff_branch_assignments sba
    WHERE sba.business_id = p_business_id
      AND sba.staff_id = p_teacher_id
      AND sba.branch_id <> v_user_branch_id
  ) THEN
    RAISE EXCEPTION 'This teacher is assigned to multiple branches. Please ask Admin to edit their details.';
  END IF;

  UPDATE public.staff
  SET
    name = v_name_trimmed,
    role = v_role_clean
  WHERE id = p_teacher_id
    AND business_id = p_business_id
    AND deleted_at IS NULL
  RETURNING id INTO v_updated_id;

  IF v_updated_id IS NULL THEN
    RAISE EXCEPTION 'Active teacher with ID % not found in business %.', p_teacher_id, p_business_id;
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user_id) THEN
    v_actor_profile_id := v_user_id;
  ELSE
    v_actor_profile_id := NULL;
  END IF;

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
      'branch_staff_update_teacher',
      jsonb_build_object(
        'staff_id', v_updated_id,
        'branch_id', v_user_branch_id,
        'name', v_old_name,
        'role', v_old_role
      ),
      jsonb_build_object(
        'staff_id', v_updated_id,
        'branch_id', v_user_branch_id,
        'name', v_name_trimmed,
        'role', v_role_clean
      )
    );
  END IF;

  RETURN v_updated_id;
END;
$$;

ALTER FUNCTION public.update_branch_teacher(UUID, UUID, TEXT, TEXT) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.update_branch_teacher(UUID, UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_branch_teacher(UUID, UUID, TEXT, TEXT) TO authenticated;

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
