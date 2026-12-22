-- ============================================================
-- BIZTRACK MIGRATION 10 ROLLBACK: BRANCH STAFF ADD TEACHER
-- ============================================================
-- Cleanly removes public.create_branch_teacher without affecting
-- Migration 08 salary privacy, Migration 09 branch assignments,
-- or existing teacher/class records.
-- ============================================================

BEGIN;

DROP FUNCTION IF EXISTS public.create_branch_teacher(UUID, TEXT, TEXT);

COMMIT;
