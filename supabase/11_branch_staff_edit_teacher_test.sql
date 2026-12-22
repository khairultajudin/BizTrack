-- ============================================================
-- BIZTRACK MIGRATION 11 VERIFICATION & SECURITY TEST SUITE
-- ============================================================
-- Verifies branch-assigned staff teacher edit (name & role only)
-- and strict isolation/multi-branch/salary privacy invariants
-- inside an isolated ROLLBACK transaction.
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

  v_generic_admin_uid CONSTANT UUID := 'aaaaaaaa-1111-4111-8111-111111111112';
  v_readonly_uid CONSTANT UUID := 'aaaaaaaa-1111-4111-8111-222222222223';
  v_unassigned_staff_uid CONSTANT UUID := 'aaaaaaaa-1111-4111-8111-333333333334';
  v_inactive_branch_staff_uid CONSTANT UUID := 'aaaaaaaa-1111-4111-8111-444444444445';
  v_inactive_branch_id CONSTANT UUID := 'bbbbbbbb-1111-4111-8111-555555555556';

  v_t_pauh_only UUID;
  v_t_kelisa_only UUID;
  v_t_shared UUID;
  v_t_unassigned UUID;
  v_name TEXT;
  v_role TEXT;
  v_phone TEXT;
  v_salary_type TEXT;
  v_salary_amount NUMERIC;
  v_branch_ids UUID[];
  v_count INT;
  v_rejected BOOLEAN;
  v_err_msg TEXT;
  v_protected_before INT;
  v_protected_after INT;
BEGIN
  -- 0. Snapshot protected workspace + create synthetic test actors & teachers
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff_branch_assignments WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff WHERE business_id = v_protected_biz_id)
  INTO v_protected_before;

  INSERT INTO public.branches (id, business_id, name, is_active)
  VALUES (v_inactive_branch_id, v_target_biz_id, 'Synthetic Inactive Branch M11', false);

  INSERT INTO auth.users (id, email, aud, role) VALUES
    (v_generic_admin_uid, 'm11.admin@biztrack.local', 'authenticated', 'authenticated'),
    (v_readonly_uid, 'm11.readonly@biztrack.local', 'authenticated', 'authenticated'),
    (v_unassigned_staff_uid, 'm11.unassigned@biztrack.local', 'authenticated', 'authenticated'),
    (v_inactive_branch_staff_uid, 'm11.inactive@biztrack.local', 'authenticated', 'authenticated')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.profiles (id, email, full_name) VALUES
    (v_generic_admin_uid, 'm11.admin@biztrack.local', 'M11 Generic Admin'),
    (v_readonly_uid, 'm11.readonly@biztrack.local', 'M11 ReadOnly'),
    (v_unassigned_staff_uid, 'm11.unassigned@biztrack.local', 'M11 Unassigned Staff'),
    (v_inactive_branch_staff_uid, 'm11.inactive@biztrack.local', 'M11 Inactive Branch Staff')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.business_users (business_id, user_id, role, branch_id) VALUES
    (v_target_biz_id, v_generic_admin_uid, 'Admin', NULL),
    (v_target_biz_id, v_readonly_uid, 'ReadOnly', v_pauh_branch_id),
    (v_target_biz_id, v_unassigned_staff_uid, 'Staff', NULL),
    (v_target_biz_id, v_inactive_branch_staff_uid, 'Staff', v_inactive_branch_id)
  ON CONFLICT DO NOTHING;

  -- Create test teachers as Puan Hana with real salary/phone to prove they remain untouched
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_hana_uid::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  v_t_pauh_only := public.save_teacher_with_salary(
    v_target_biz_id, 'Cikgu Typo Pauh', 'Sains', '0191112222', 'Hourly', 45, 'Keep note',
    NULL, NULL, ARRAY[v_pauh_branch_id]
  );
  v_t_kelisa_only := public.save_teacher_with_salary(
    v_target_biz_id, 'Cikgu Kelisa Only', 'BI', '0193334444', 'Monthly', 2200, NULL,
    NULL, NULL, ARRAY[v_kelisa_branch_id]
  );
  v_t_shared := public.save_teacher_with_salary(
    v_target_biz_id, 'Cikgu Shared Both', 'Maths', '0195556666', 'Monthly', 3000, NULL,
    NULL, NULL, ARRAY[v_pauh_branch_id, v_kelisa_branch_id]
  );
  v_t_unassigned := public.save_teacher_with_salary(
    v_target_biz_id, 'Cikgu Unassigned', 'BM', NULL, 'Monthly', 1000, NULL,
    NULL, NULL, ARRAY[]::UUID[]
  );

  -- ----------------------------------------------------------
  -- Switch to Pauh Jaya Staff
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pauh_staff_uid::text, 'role', 'authenticated')::text, true);

  -- Test 1: Pauh Jaya Staff edits Pauh-only teacher name & role cleanly
  PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, '  Cikgu Betul Pauh  ', 'Science Lead');

  SELECT name, role INTO v_name, v_role
  FROM public.get_staff_directory(v_target_biz_id)
  WHERE id = v_t_pauh_only;
  IF v_name <> 'Cikgu Betul Pauh' OR v_role <> 'Science Lead' THEN
    RAISE EXCEPTION 'TEST 1 FAILED: Expected updated name/role, got name=%, role=%', v_name, v_role;
  END IF;

  -- Test 2: Blank role defaults to 'Teacher'; blank name is rejected
  PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, 'Cikgu Betul Pauh', '   ');
  SELECT role INTO v_role FROM public.get_staff_directory(v_target_biz_id) WHERE id = v_t_pauh_only;
  IF v_role <> 'Teacher' THEN
    RAISE EXCEPTION 'TEST 2a FAILED: Blank role did not default to Teacher (got %)', v_role;
  END IF;

  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, '   ', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Teacher name is required%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 2b FAILED: Blank teacher name was not rejected'; END IF;

  -- Test 3: Pauh Jaya Staff CANNOT edit Kelisa-only teacher
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_kelisa_only, 'Hacked Name', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 3 FAILED: Pauh Jaya Staff edited Kelisa-only teacher'; END IF;

  -- Test 4: Pauh Jaya Staff CANNOT edit unassigned teacher
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_unassigned, 'Hacked Unassigned', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 4 FAILED: Pauh Jaya Staff edited unassigned teacher'; END IF;

  -- Test 5: Pauh Jaya Staff CANNOT edit shared multi-branch teacher
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_shared, 'Should Fail Shared', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%multiple branches%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 5 FAILED: Pauh Jaya Staff edited multi-branch shared teacher'; END IF;

  -- Test 6: Direct UPDATE on public.staff still rejected
  v_rejected := FALSE;
  BEGIN
    UPDATE public.staff SET name = 'Direct Update' WHERE id = v_t_pauh_only;
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := TRUE;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 6 FAILED: Direct UPDATE on public.staff succeeded for Staff'; END IF;

  -- ----------------------------------------------------------
  -- Test 7: Kelisa Emas Staff can edit Kelisa-only teacher, blocked from Pauh-only & shared
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_kelisa_staff_uid::text, 'role', 'authenticated')::text, true);

  PERFORM public.update_branch_teacher(v_target_biz_id, v_t_kelisa_only, 'Cikgu Kelisa Updated', 'English');
  SELECT name, role INTO v_name, v_role FROM public.get_staff_directory(v_target_biz_id) WHERE id = v_t_kelisa_only;
  IF v_name <> 'Cikgu Kelisa Updated' OR v_role <> 'English' THEN
    RAISE EXCEPTION 'TEST 7a FAILED: Kelisa Staff edit did not persist';
  END IF;

  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_shared, 'Shared Fail Kelisa', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%multiple branches%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 7b FAILED: Kelisa Staff edited multi-branch shared teacher'; END IF;

  -- ----------------------------------------------------------
  -- Test 8: Unassigned Staff, Inactive-Branch Staff, ReadOnly, Generic Admin all rejected
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_unassigned_staff_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, 'No', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%not assigned to a branch%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 8a FAILED: Unassigned Staff called update_branch_teacher'; END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_inactive_branch_staff_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, 'No', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%invalid or inactive%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 8b FAILED: Inactive-branch Staff called update_branch_teacher'; END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_readonly_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, 'No', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 8c FAILED: ReadOnly called update_branch_teacher'; END IF;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_generic_admin_uid::text, 'role', 'authenticated')::text, true);
  v_rejected := FALSE;
  BEGIN
    PERFORM public.update_branch_teacher(v_target_biz_id, v_t_pauh_only, 'No', 'Teacher');
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 8d FAILED: Generic Admin called update_branch_teacher'; END IF;

  -- ----------------------------------------------------------
  -- Test 9: Verify Puan Hana sees salary, phone, notes, and branch_ids 100% UNCHANGED
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_hana_uid::text, 'role', 'authenticated')::text, true);

  SELECT name, role, phone, salary_type, salary_amount, branch_ids
  INTO v_name, v_role, v_phone, v_salary_type, v_salary_amount, v_branch_ids
  FROM public.get_teachers_with_salary(v_target_biz_id)
  WHERE id = v_t_pauh_only;

  IF v_name <> 'Cikgu Betul Pauh'
     OR v_phone <> '0191112222'
     OR v_salary_type <> 'Hourly'
     OR v_salary_amount <> 45
     OR v_branch_ids <> ARRAY[v_pauh_branch_id] THEN
    RAISE EXCEPTION 'TEST 9 FAILED: Staff edit altered protected fields (phone=%, type=%, amount=%, branches=%)',
      v_phone, v_salary_type, v_salary_amount, v_branch_ids;
  END IF;

  -- ----------------------------------------------------------
  -- Test 10: Safe activity_logs audit entry recorded + Protected workspace untouched
  -- ----------------------------------------------------------
  RESET ROLE;

  SELECT COUNT(*) INTO v_count
  FROM public.activity_logs
  WHERE business_id = v_target_biz_id
    AND module = 'teachers'
    AND action = 'branch_staff_update_teacher'
    AND (new_value->>'staff_id')::uuid IN (v_t_pauh_only, v_t_kelisa_only)
    AND NOT (old_value ? 'salary_amount')
    AND NOT (new_value ? 'salary_amount')
    AND NOT (new_value ? 'phone');
  IF v_count < 2 THEN
    RAISE EXCEPTION 'TEST 10a FAILED: Expected >= 2 safe update audit log entries, got %', v_count;
  END IF;

  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff_branch_assignments WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.staff WHERE business_id = v_protected_biz_id)
  INTO v_protected_after;
  IF v_protected_after <> v_protected_before THEN
    RAISE EXCEPTION 'TEST 10b FAILED: Protected workspace count changed (% -> %)', v_protected_before, v_protected_after;
  END IF;

  RAISE NOTICE 'ALL MIGRATION 11 BRANCH STAFF EDIT TEACHER TESTS PASSED!';
END $$;

ROLLBACK;
