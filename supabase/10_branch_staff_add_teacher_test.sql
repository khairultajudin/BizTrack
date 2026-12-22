-- ============================================================
-- BIZTRACK MIGRATION 10 VERIFICATION & SECURITY TEST SUITE
-- ============================================================
-- Verifies branch-assigned staff teacher creation and strict
-- isolation/privacy invariants inside an isolated ROLLBACK transaction.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

DO $$
DECLARE
  v_target_biz_id CONSTANT UUID := '978d2b0c-6a2b-4c28-9000-71dc23f96781';
  v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad';
  v_hana_uid CONSTANT UUID := 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6';
  v_pauh_staff_uid CONSTANT UUID := '1d602572-2048-4526-bac0-05839ac06471';
  v_kelisa_staff_uid CONSTANT UUID := '2877f207-c3ff-4339-ad4e-823a3bd24e5f';
  v_pauh_branch_id CONSTANT UUID := '9420a109-4a28-47f3-93ff-f4be08012719';
  v_kelisa_branch_id CONSTANT UUID := 'e4f61aac-9629-4be7-ae7e-8d9b462233a4';

  v_generic_admin_uid CONSTANT UUID := 'aaaaaaaa-1010-4010-8010-111111111111';
  v_readonly_uid CONSTANT UUID := 'aaaaaaaa-1010-4010-8010-222222222222';
  v_unassigned_staff_uid CONSTANT UUID := 'aaaaaaaa-1010-4010-8010-333333333333';
  v_inactive_branch_staff_uid CONSTANT UUID := 'aaaaaaaa-1010-4010-8010-444444444444';
  v_inactive_branch_id CONSTANT UUID := 'bbbbbbbb-1010-4010-8010-555555555555';
  v_other_biz_id CONSTANT UUID := 'cccccccc-1010-4010-8010-666666666666';

  v_t_pauh_new UUID;
  v_t_kelisa_new UUID;
  v_count INT;
  v_branch_ids UUID[];
  v_salary_type TEXT;
  v_salary_amount NUMERIC;
  v_phone TEXT;
  v_role TEXT;
  v_rejected BOOLEAN;
  v_err_msg TEXT;
  v_protected_before INT;
  v_protected_after INT;
BEGIN
  -- 0. Snapshot protected workspace + create synthetic test actors
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff_branch_assignments WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff WHERE business_id = v_protected_biz_id)
  INTO v_protected_before;

  INSERT INTO public.branches (id, business_id, name, is_active)
  VALUES (v_inactive_branch_id, v_target_biz_id, 'Synthetic Inactive Branch M10', false);

  INSERT INTO public.businesses (id, name)
  VALUES (v_other_biz_id, 'Synthetic Other Biz M10');

  INSERT INTO auth.users (id, email, aud, role) VALUES
    (v_generic_admin_uid, 'm10.admin@biztrack.local', 'authenticated', 'authenticated'),
    (v_readonly_uid, 'm10.readonly@biztrack.local', 'authenticated', 'authenticated'),
    (v_unassigned_staff_uid, 'm10.unassigned@biztrack.local', 'authenticated', 'authenticated'),
    (v_inactive_branch_staff_uid, 'm10.inactive@biztrack.local', 'authenticated', 'authenticated')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.profiles (id, email, full_name) VALUES
    (v_generic_admin_uid, 'm10.admin@biztrack.local', 'M10 Generic Admin'),
    (v_readonly_uid, 'm10.readonly@biztrack.local', 'M10 ReadOnly'),
    (v_unassigned_staff_uid, 'm10.unassigned@biztrack.local', 'M10 Unassigned Staff'),
    (v_inactive_branch_staff_uid, 'm10.inactive@biztrack.local', 'M10 Inactive Branch Staff')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.business_users (business_id, user_id, role, branch_id) VALUES
    (v_target_biz_id, v_generic_admin_uid, 'Admin', NULL),
    (v_target_biz_id, v_readonly_uid, 'ReadOnly', v_pauh_branch_id),
    (v_target_biz_id, v_unassigned_staff_uid, 'Staff', NULL),
    (v_target_biz_id, v_inactive_branch_staff_uid, 'Staff', v_inactive_branch_id)
  ON CONFLICT DO NOTHING;

  -- ----------------------------------------------------------
  -- Switch to authenticated role as Pauh Jaya Staff
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pauh_staff_uid::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  -- Test 1: Pauh Jaya Staff adds a teacher to their own branch
  v_t_pauh_new := public.create_branch_teacher(v_target_biz_id, '  Cikgu Baru Pauh  ', 'Math Instructor');
  IF v_t_pauh_new IS NULL THEN
    RAISE EXCEPTION 'TEST 1 FAILED: create_branch_teacher returned NULL';
  END IF;

  SELECT COUNT(*), MIN(role) INTO v_count, v_role
  FROM public.get_staff_directory(v_target_biz_id)
  WHERE id = v_t_pauh_new AND name = 'Cikgu Baru Pauh';
  IF v_count <> 1 OR v_role <> 'Math Instructor' THEN
    RAISE EXCEPTION 'TEST 1 FAILED: Pauh Jaya Staff cannot see newly created teacher in directory (count=%, role=%)', v_count, v_role;
  END IF;

  -- Test 2: Blank teacher name is rejected
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_target_biz_id, '   ', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Teacher name is required%' THEN
      v_rejected := TRUE;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 2 FAILED: Blank teacher name was not rejected';
  END IF;

  -- Test 3: Pauh Jaya Staff still blocked from salary RPCs and direct table writes
  v_rejected := FALSE;
  BEGIN
    PERFORM * FROM public.get_teachers_with_salary(v_target_biz_id);
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 3a FAILED: Pauh Jaya Staff accessed get_teachers_with_salary';
  END IF;

  v_rejected := FALSE;
  BEGIN
    INSERT INTO public.staff (business_id, branch_id, name, role)
    VALUES (v_target_biz_id, v_pauh_branch_id, 'Direct Insert Attempt', 'Teacher');
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := TRUE;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 3b FAILED: Direct INSERT on public.staff succeeded for Staff';
  END IF;

  v_rejected := FALSE;
  BEGIN
    PERFORM public.delete_teacher(v_target_biz_id, v_t_pauh_new);
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 3c FAILED: Staff deleted a teacher via delete_teacher';
  END IF;

  -- Test 4: Cross-business call rejected for Pauh Jaya Staff
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_other_biz_id, 'Cross Biz Teacher', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 4 FAILED: Cross-business create_branch_teacher succeeded';
  END IF;

  -- ----------------------------------------------------------
  -- Switch to Kelisa Emas Staff
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_kelisa_staff_uid::text, 'role', 'authenticated')::text, true);

  -- Test 5: Kelisa Emas Staff CANNOT see Pauh Jaya Staff's new teacher
  SELECT COUNT(*) INTO v_count FROM public.get_staff_directory(v_target_biz_id) WHERE id = v_t_pauh_new;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'TEST 5a FAILED: Kelisa Emas Staff saw Pauh Jaya new teacher in directory';
  END IF;

  SELECT COUNT(*) INTO v_count FROM public.staff WHERE id = v_t_pauh_new;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'TEST 5b FAILED: Kelisa Emas Staff saw Pauh Jaya new teacher via direct staff SELECT';
  END IF;

  -- Test 6: Kelisa Emas Staff adds a teacher with blank role -> defaults to 'Teacher'
  v_t_kelisa_new := public.create_branch_teacher(v_target_biz_id, 'Cikgu Baru Kelisa', '');
  SELECT COUNT(*), MIN(role) INTO v_count, v_role
  FROM public.get_staff_directory(v_target_biz_id)
  WHERE id = v_t_kelisa_new;
  IF v_count <> 1 OR v_role <> 'Teacher' THEN
    RAISE EXCEPTION 'TEST 6 FAILED: Kelisa Emas teacher not visible or role not defaulted (count=%, role=%)', v_count, v_role;
  END IF;

  -- ----------------------------------------------------------
  -- Switch back to Pauh Jaya Staff -> verify cannot see Kelisa new teacher
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pauh_staff_uid::text, 'role', 'authenticated')::text, true);
  SELECT COUNT(*) INTO v_count FROM public.get_staff_directory(v_target_biz_id) WHERE id = v_t_kelisa_new;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'TEST 7 FAILED: Pauh Jaya Staff saw Kelisa Emas new teacher';
  END IF;

  -- ----------------------------------------------------------
  -- Test 8: Unassigned Staff, Inactive-Branch Staff, ReadOnly, Generic Admin all rejected
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_unassigned_staff_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_target_biz_id, 'Unassigned Attempt', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%not assigned to a branch%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 8a FAILED: Unassigned Staff created a teacher';
  END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_inactive_branch_staff_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_target_biz_id, 'Inactive Branch Attempt', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%invalid or inactive%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 8b FAILED: Inactive-branch Staff created a teacher';
  END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_readonly_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_target_biz_id, 'ReadOnly Attempt', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 8c FAILED: ReadOnly user created a teacher';
  END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_generic_admin_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.create_branch_teacher(v_target_biz_id, 'Generic Admin Attempt', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'TEST 8d FAILED: Generic Admin created a teacher via create_branch_teacher';
  END IF;

  -- ----------------------------------------------------------
  -- Test 9: Puan Hana sees both new teachers with safe defaults and can configure salary later
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_hana_uid::text, 'role', 'authenticated')::text, true);

  SELECT branch_ids, salary_type, salary_amount, phone
  INTO v_branch_ids, v_salary_type, v_salary_amount, v_phone
  FROM public.get_teachers_with_salary(v_target_biz_id)
  WHERE id = v_t_pauh_new;

  IF v_branch_ids <> ARRAY[v_pauh_branch_id] OR v_salary_type <> 'Monthly' OR v_salary_amount <> 0 OR v_phone IS NOT NULL THEN
    RAISE EXCEPTION 'TEST 9a FAILED: Unexpected defaults for Pauh new teacher (branches=%, type=%, amount=%, phone=%)',
      v_branch_ids, v_salary_type, v_salary_amount, v_phone;
  END IF;

  SELECT branch_ids
  INTO v_branch_ids
  FROM public.get_teachers_with_salary(v_target_biz_id)
  WHERE id = v_t_kelisa_new;

  IF v_branch_ids <> ARRAY[v_kelisa_branch_id] THEN
    RAISE EXCEPTION 'TEST 9b FAILED: Unexpected branch_ids for Kelisa new teacher (%)', v_branch_ids;
  END IF;

  -- Puan Hana can update salary and multi-branch assignments for staff-created teacher
  PERFORM public.save_teacher_with_salary(
    v_target_biz_id, 'Cikgu Baru Pauh', 'Math Instructor', '0123456789', 'Monthly', 1800, NULL,
    v_t_pauh_new, NULL, ARRAY[v_pauh_branch_id, v_kelisa_branch_id]
  );

  SELECT branch_ids, salary_amount INTO v_branch_ids, v_salary_amount
  FROM public.get_teachers_with_salary(v_target_biz_id)
  WHERE id = v_t_pauh_new;
  IF cardinality(v_branch_ids) <> 2 OR v_salary_amount <> 1800 THEN
    RAISE EXCEPTION 'TEST 9c FAILED: Puan Hana could not update staff-created teacher (branches=%, amount=%)',
      v_branch_ids, v_salary_amount;
  END IF;

  -- ----------------------------------------------------------
  -- Test 10: Activity log recorded safely + Protected workspace untouched
  -- ----------------------------------------------------------
  RESET ROLE;

  SELECT COUNT(*) INTO v_count
  FROM public.activity_logs
  WHERE business_id = v_target_biz_id
    AND module = 'teachers'
    AND action = 'branch_staff_create_teacher'
    AND (new_value->>'staff_id')::uuid IN (v_t_pauh_new, v_t_kelisa_new)
    AND NOT (new_value ? 'salary_amount')
    AND NOT (new_value ? 'salary_type');
  IF v_count <> 2 THEN
    RAISE EXCEPTION 'TEST 10a FAILED: Expected 2 safe activity_logs entries, got %', v_count;
  END IF;

  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff_branch_assignments WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff WHERE business_id = v_protected_biz_id)
  INTO v_protected_after;
  IF v_protected_after <> v_protected_before THEN
    RAISE EXCEPTION 'TEST 10b FAILED: Protected workspace count changed (% -> %)', v_protected_before, v_protected_after;
  END IF;

  RAISE NOTICE 'ALL MIGRATION 10 BRANCH STAFF ADD TEACHER TESTS PASSED!';
END $$;

ROLLBACK;
