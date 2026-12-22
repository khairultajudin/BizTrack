-- ============================================================
-- BIZTRACK MIGRATION 12: MULTI-CLASS STUDENT ENROLLMENTS
-- ============================================================
-- Target Business: PUSAT TUISYEN AKADEMIK MEGA (UUID: 978d2b0c-6a2b-4c28-9000-71dc23f96781)
-- Protected Workspace (DO NOT TOUCH): Akademik Mega (UUID: ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad)
--
-- Scope:
--   1. Normalized many-to-many table public.customer_group_enrollments
--      with composite FKs enforcing business ownership consistency and
--      UNIQUE (customer_id, group_id) preventing duplicate enrollments.
--   2. Safe transition from public.customers.assigned_group_id:
--      - Preserves public.customers.assigned_group_id for backward compatibility.
--      - Backfills existing valid non-null customers.assigned_group_id rows
--        into customer_group_enrollments (excluding protected workspace).
--   3. Strict branch & tenant integrity:
--      - BEFORE INSERT/UPDATE trigger trg_enforce_customer_group_enrollment
--        enforces same business_id, active (non-deleted) group, and exact
--        customer.branch_id = group.branch_id alignment in multi-branch businesses.
--      - AFTER UPDATE OF branch_id trigger on public.customers cleans up any
--        enrollments from the old branch when a student transfers branches.
--      - RLS policies on customer_group_enrollments enforce branch-scoped access
--        via public.has_branch_access() for both Admin and Branch Staff (ReadOnly
--        cannot write).
--   4. Atomic RPC public.set_customer_group_enrollments(p_business_id,
--      p_customer_id, p_group_ids) validates permissions & branch alignment,
--      replaces the student's enrollments cleanly, and keeps legacy
--      customers.assigned_group_id synced to the first enrolled class (or NULL).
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
    RAISE EXCEPTION 'Migration 12 aborted: Target business % does not exist.', v_target_biz_id;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'has_branch_access'
  ) THEN
    RAISE EXCEPTION 'Migration 12 aborted: Migration 07 prerequisite public.has_branch_access() is missing.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.branches WHERE business_id = v_protected_biz_id
  ) THEN
    RAISE EXCEPTION 'Migration 12 aborted: Protected workspace % has unexpected branches.', v_protected_biz_id;
  END IF;
END $$;

-- ------------------------------------------------------------
-- 2. COMPOSITE KEYS ON public.customers & public.groups FOR CROSS-BUSINESS FK SAFETY
-- ------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.customers'::regclass
      AND contype IN ('p', 'u')
      AND conkey = ARRAY[
        (SELECT attnum FROM pg_attribute WHERE attrelid = 'public.customers'::regclass AND attname = 'id' AND NOT attisdropped),
        (SELECT attnum FROM pg_attribute WHERE attrelid = 'public.customers'::regclass AND attname = 'business_id' AND NOT attisdropped)
      ]
  ) THEN
    ALTER TABLE public.customers
      ADD CONSTRAINT customers_id_business_id_key UNIQUE (id, business_id);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.groups'::regclass
      AND contype IN ('p', 'u')
      AND conkey = ARRAY[
        (SELECT attnum FROM pg_attribute WHERE attrelid = 'public.groups'::regclass AND attname = 'id' AND NOT attisdropped),
        (SELECT attnum FROM pg_attribute WHERE attrelid = 'public.groups'::regclass AND attname = 'business_id' AND NOT attisdropped)
      ]
  ) THEN
    ALTER TABLE public.groups
      ADD CONSTRAINT groups_id_business_id_key UNIQUE (id, business_id);
  END IF;
END $$;

-- ------------------------------------------------------------
-- 3. NORMALIZED MANY-TO-MANY TABLE: public.customer_group_enrollments
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.customer_group_enrollments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id UUID NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
  customer_id UUID NOT NULL,
  group_id UUID NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  CONSTRAINT customer_group_enrollments_customer_group_key UNIQUE (customer_id, group_id),
  CONSTRAINT customer_group_enrollments_customer_biz_fkey
    FOREIGN KEY (customer_id, business_id)
    REFERENCES public.customers(id, business_id)
    ON DELETE CASCADE,
  CONSTRAINT customer_group_enrollments_group_biz_fkey
    FOREIGN KEY (group_id, business_id)
    REFERENCES public.groups(id, business_id)
    ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_cge_business_customer
  ON public.customer_group_enrollments (business_id, customer_id);

CREATE INDEX IF NOT EXISTS idx_cge_business_group
  ON public.customer_group_enrollments (business_id, group_id);

-- ------------------------------------------------------------
-- 4. INTEGRITY TRIGGER ON public.customer_group_enrollments
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_customer_group_enrollment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_customer_branch_id UUID;
  v_group_branch_id UUID;
  v_group_deleted_at TIMESTAMPTZ;
  v_has_branches BOOLEAN;
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.business_id IS DISTINCT FROM OLD.business_id THEN
    RAISE EXCEPTION 'Security violation: business_id is immutable for customer_group_enrollments.';
  END IF;

  SELECT c.branch_id
  INTO v_customer_branch_id
  FROM public.customers c
  WHERE c.id = NEW.customer_id
    AND c.business_id = NEW.business_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cross-business or missing student violation: Student % does not belong to business %.',
      NEW.customer_id, NEW.business_id;
  END IF;

  SELECT g.branch_id, g.deleted_at
  INTO v_group_branch_id, v_group_deleted_at
  FROM public.groups g
  WHERE g.id = NEW.group_id
    AND g.business_id = NEW.business_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cross-business or missing class violation: Class % does not belong to business %.',
      NEW.group_id, NEW.business_id;
  END IF;

  IF v_group_deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'Cannot enroll student % into deleted class %.', NEW.customer_id, NEW.group_id;
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.branches b WHERE b.business_id = NEW.business_id
  ) INTO v_has_branches;

  IF v_has_branches THEN
    IF v_customer_branch_id IS NULL THEN
      RAISE EXCEPTION 'Invalid enrollment: Student % must be assigned to a branch in a multi-branch business.',
        NEW.customer_id;
    END IF;

    IF v_group_branch_id IS NULL THEN
      RAISE EXCEPTION 'Invalid class: Class % has no assigned branch in a multi-branch business.',
        NEW.group_id;
    END IF;

    IF v_customer_branch_id <> v_group_branch_id THEN
      RAISE EXCEPTION 'Cross-branch enrollment denied: Student branch (%) does not match class branch (%).',
        v_customer_branch_id, v_group_branch_id;
    END IF;
  END IF;

  IF NEW.created_by IS NULL AND auth.uid() IS NOT NULL THEN
    IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()) THEN
      NEW.created_by := auth.uid();
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

ALTER FUNCTION public.enforce_customer_group_enrollment() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.enforce_customer_group_enrollment() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.enforce_customer_group_enrollment() TO authenticated;

DROP TRIGGER IF EXISTS trg_enforce_customer_group_enrollment ON public.customer_group_enrollments;
CREATE TRIGGER trg_enforce_customer_group_enrollment
  BEFORE INSERT OR UPDATE
  ON public.customer_group_enrollments
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_customer_group_enrollment();

-- ------------------------------------------------------------
-- 5. BRANCH-TRANSFER CLEANUP TRIGGER ON public.customers
--    Automatically removes stale enrollments from the old branch
--    when a student is transferred to a different branch.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sync_enrollments_on_customer_branch_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF OLD.branch_id IS DISTINCT FROM NEW.branch_id THEN
    DELETE FROM public.customer_group_enrollments cge
    USING public.groups g
    WHERE cge.customer_id = NEW.id
      AND cge.business_id = NEW.business_id
      AND g.id = cge.group_id
      AND g.business_id = cge.business_id
      AND g.branch_id IS DISTINCT FROM NEW.branch_id;

    IF NEW.assigned_group_id IS NOT NULL THEN
      INSERT INTO public.customer_group_enrollments (business_id, customer_id, group_id)
      VALUES (NEW.business_id, NEW.id, NEW.assigned_group_id)
      ON CONFLICT (customer_id, group_id) DO NOTHING;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

ALTER FUNCTION public.sync_enrollments_on_customer_branch_change() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.sync_enrollments_on_customer_branch_change() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_enrollments_on_customer_branch_change() TO authenticated;

DROP TRIGGER IF EXISTS trg_sync_enrollments_on_customer_branch_change ON public.customers;
CREATE TRIGGER trg_sync_enrollments_on_customer_branch_change
  AFTER UPDATE OF branch_id
  ON public.customers
  FOR EACH ROW
  WHEN (OLD.branch_id IS DISTINCT FROM NEW.branch_id)
  EXECUTE FUNCTION public.sync_enrollments_on_customer_branch_change();

-- ------------------------------------------------------------
-- 6. SAFE BACKFILL FROM existing public.customers.assigned_group_id
--    - Excludes protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad.
--    - Copies valid active class assignments only.
-- ------------------------------------------------------------
INSERT INTO public.customer_group_enrollments (business_id, customer_id, group_id)
SELECT c.business_id, c.id, c.assigned_group_id
FROM public.customers c
JOIN public.groups g
  ON g.id = c.assigned_group_id
 AND g.business_id = c.business_id
 AND g.deleted_at IS NULL
WHERE c.assigned_group_id IS NOT NULL
  AND c.business_id <> 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid
  AND (
    NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = c.business_id)
    OR (c.branch_id IS NOT NULL AND g.branch_id = c.branch_id)
  )
ON CONFLICT (customer_id, group_id) DO NOTHING;

-- ------------------------------------------------------------
-- 7. RLS HELPER & POLICIES ON public.customer_group_enrollments
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.can_access_customer_enrollment(
  p_business_id UUID,
  p_customer_id UUID,
  p_group_id UUID,
  p_require_write BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
STABLE
AS $$
DECLARE
  v_customer_branch_id UUID;
  v_group_branch_id UUID;
BEGIN
  IF p_business_id IS NULL OR p_customer_id IS NULL OR p_group_id IS NULL THEN
    RETURN FALSE;
  END IF;

  SELECT c.branch_id
  INTO v_customer_branch_id
  FROM public.customers c
  WHERE c.id = p_customer_id
    AND c.business_id = p_business_id;

  IF NOT FOUND THEN
    RETURN FALSE;
  END IF;

  SELECT g.branch_id
  INTO v_group_branch_id
  FROM public.groups g
  WHERE g.id = p_group_id
    AND g.business_id = p_business_id
    AND g.deleted_at IS NULL;

  IF NOT FOUND THEN
    RETURN FALSE;
  END IF;

  RETURN public.has_branch_access(p_business_id, v_customer_branch_id, p_require_write)
     AND public.has_branch_access(p_business_id, v_group_branch_id, p_require_write);
END;
$$;

ALTER FUNCTION public.can_access_customer_enrollment(UUID, UUID, UUID, BOOLEAN) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.can_access_customer_enrollment(UUID, UUID, UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_access_customer_enrollment(UUID, UUID, UUID, BOOLEAN) TO authenticated;

ALTER TABLE public.customer_group_enrollments ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.customer_group_enrollments FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.customer_group_enrollments TO authenticated;

DROP POLICY IF EXISTS "Business members can view student class enrollments" ON public.customer_group_enrollments;
DROP POLICY IF EXISTS "Business write users can insert student class enrollments" ON public.customer_group_enrollments;
DROP POLICY IF EXISTS "Business write users can update student class enrollments" ON public.customer_group_enrollments;
DROP POLICY IF EXISTS "Business write users can delete student class enrollments" ON public.customer_group_enrollments;

CREATE POLICY "Business members can view student class enrollments"
  ON public.customer_group_enrollments
  FOR SELECT
  TO authenticated
  USING (
    public.can_access_customer_enrollment(business_id, customer_id, group_id, false)
  );

CREATE POLICY "Business write users can insert student class enrollments"
  ON public.customer_group_enrollments
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.can_access_customer_enrollment(business_id, customer_id, group_id, true)
  );

CREATE POLICY "Business write users can update student class enrollments"
  ON public.customer_group_enrollments
  FOR UPDATE
  TO authenticated
  USING (
    public.can_access_customer_enrollment(business_id, customer_id, group_id, true)
  )
  WITH CHECK (
    public.can_access_customer_enrollment(business_id, customer_id, group_id, true)
  );

CREATE POLICY "Business write users can delete student class enrollments"
  ON public.customer_group_enrollments
  FOR DELETE
  TO authenticated
  USING (
    public.can_access_customer_enrollment(business_id, customer_id, group_id, true)
  );

-- ------------------------------------------------------------
-- 8. ATOMIC SECURE RPC: public.set_customer_group_enrollments
--    Replaces all class enrollments for a student and keeps
--    legacy public.customers.assigned_group_id synced.
-- ------------------------------------------------------------
DROP FUNCTION IF EXISTS public.set_customer_group_enrollments(UUID, UUID, UUID[]);

CREATE OR REPLACE FUNCTION public.set_customer_group_enrollments(
  p_business_id UUID,
  p_customer_id UUID,
  p_group_ids UUID[]
)
RETURNS UUID[]
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user_id UUID;
  v_customer_branch_id UUID;
  v_has_branches BOOLEAN;
  v_clean_group_ids UUID[] := ARRAY[]::UUID[];
  v_gid UUID;
  v_group_branch_id UUID;
  v_group_deleted_at TIMESTAMPTZ;
  v_primary_group_id UUID;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF p_business_id IS NULL THEN
    RAISE EXCEPTION 'Business ID is required.';
  END IF;

  IF p_customer_id IS NULL THEN
    RAISE EXCEPTION 'Student ID is required.';
  END IF;

  SELECT c.branch_id
  INTO v_customer_branch_id
  FROM public.customers c
  WHERE c.id = p_customer_id
    AND c.business_id = p_business_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Student % not found in business %.', p_customer_id, p_business_id;
  END IF;

  IF NOT public.has_branch_access(p_business_id, v_customer_branch_id, true) THEN
    RAISE EXCEPTION 'Access denied: You are not authorized to modify class enrollments for this student.';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id
  ) INTO v_has_branches;

  IF p_group_ids IS NOT NULL THEN
    FOREACH v_gid IN ARRAY p_group_ids LOOP
      IF v_gid IS NULL THEN
        CONTINUE;
      END IF;

      IF v_gid = ANY(v_clean_group_ids) THEN
        CONTINUE;
      END IF;

      SELECT g.branch_id, g.deleted_at
      INTO v_group_branch_id, v_group_deleted_at
      FROM public.groups g
      WHERE g.id = v_gid
        AND g.business_id = p_business_id;

      IF NOT FOUND OR v_group_deleted_at IS NOT NULL THEN
        RAISE EXCEPTION 'Invalid or deleted class % for business %.', v_gid, p_business_id;
      END IF;

      IF v_has_branches THEN
        IF v_customer_branch_id IS NULL OR v_group_branch_id IS NULL OR v_group_branch_id <> v_customer_branch_id THEN
          RAISE EXCEPTION 'Cross-branch enrollment denied: Class % does not belong to the student''s branch.', v_gid;
        END IF;

        IF NOT public.has_branch_access(p_business_id, v_group_branch_id, true) THEN
          RAISE EXCEPTION 'Access denied: You cannot enroll students into class %.', v_gid;
        END IF;
      END IF;

      v_clean_group_ids := array_append(v_clean_group_ids, v_gid);
    END LOOP;
  END IF;

  DELETE FROM public.customer_group_enrollments
  WHERE business_id = p_business_id
    AND customer_id = p_customer_id
    AND NOT (group_id = ANY(v_clean_group_ids));

  IF cardinality(v_clean_group_ids) > 0 THEN
    INSERT INTO public.customer_group_enrollments (business_id, customer_id, group_id)
    SELECT p_business_id, p_customer_id, unnest(v_clean_group_ids)
    ON CONFLICT (customer_id, group_id) DO NOTHING;
  END IF;

  v_primary_group_id := CASE
    WHEN cardinality(v_clean_group_ids) > 0 THEN v_clean_group_ids[1]
    ELSE NULL
  END;

  UPDATE public.customers
  SET assigned_group_id = v_primary_group_id
  WHERE id = p_customer_id
    AND business_id = p_business_id;

  RETURN COALESCE(
    (
      SELECT ARRAY_AGG(cge.group_id ORDER BY g.name, cge.group_id)
      FROM public.customer_group_enrollments cge
      JOIN public.groups g ON g.id = cge.group_id
      WHERE cge.business_id = p_business_id
        AND cge.customer_id = p_customer_id
    ),
    ARRAY[]::UUID[]
  );
END;
$$;

ALTER FUNCTION public.set_customer_group_enrollments(UUID, UUID, UUID[]) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.set_customer_group_enrollments(UUID, UUID, UUID[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_group_enrollments(UUID, UUID, UUID[]) TO authenticated;

-- ------------------------------------------------------------
-- 9. POST-MIGRATION INVARIANT CHECK (PROTECTED WORKSPACE UNTOUCHED)
-- ------------------------------------------------------------
DO $$
DECLARE
  v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad';
  v_protected_rows INT;
BEGIN
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.customer_group_enrollments WHERE business_id = v_protected_biz_id)
  INTO v_protected_rows;

  IF v_protected_rows > 0 THEN
    RAISE EXCEPTION 'Safety invariant violated: Protected workspace % was modified.', v_protected_biz_id;
  END IF;
END $$;

COMMIT;
