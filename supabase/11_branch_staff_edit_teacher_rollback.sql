-- ============================================================
-- BIZTRACK MIGRATION 11 ROLLBACK: BRANCH STAFF EDIT TEACHER
-- ============================================================
-- Cleanly removes public.update_branch_teacher without affecting
-- Migration 08 salary privacy, Migration 09 branch assignments,
-- Migration 10 create_branch_teacher, or existing teacher data.
-- ============================================================

BEGIN;

DROP FUNCTION IF EXISTS public.update_branch_teacher(UUID, UUID, TEXT, TEXT);

COMMIT;
