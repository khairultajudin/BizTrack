-- ============================================================
-- BIZTRACK MIGRATION 12 ROLLBACK: MULTI-CLASS STUDENT ENROLLMENTS
-- ============================================================
-- Cleanly removes public.customer_group_enrollments, triggers,
-- helper, and RPC while preserving public.customers.assigned_group_id.
-- ============================================================

BEGIN;

DROP FUNCTION IF EXISTS public.set_customer_group_enrollments(UUID, UUID, UUID[]);
DROP TRIGGER IF EXISTS trg_sync_enrollments_on_customer_branch_change ON public.customers;
DROP FUNCTION IF EXISTS public.sync_enrollments_on_customer_branch_change();
DROP TRIGGER IF EXISTS trg_enforce_customer_group_enrollment ON public.customer_group_enrollments;
DROP FUNCTION IF EXISTS public.enforce_customer_group_enrollment();
DROP TABLE IF EXISTS public.customer_group_enrollments;
DROP FUNCTION IF EXISTS public.can_access_customer_enrollment(UUID, UUID, UUID, BOOLEAN);

COMMIT;
