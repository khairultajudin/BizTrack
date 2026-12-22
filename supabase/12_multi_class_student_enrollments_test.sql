-- ============================================================
-- BIZTRACK MIGRATION 12 VERIFICATION & SECURITY TEST SUITE
-- ============================================================
-- Verifies multi-class student enrollment, branch isolation,
-- transfer cleanup, ReadOnly denial, and protected workspace
-- safety inside an isolated ROLLBACK transaction.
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
  v_readonly_uid CONSTANT UUID := 'aaaaaaaa-1212-4212-8212-111111111111';

  v_g_pauh_1 UUID;
  v_g_pauh_2 UUID;
  v_g_kelisa_1 UUID;
  v_g_kelisa_2 UUID;
  v_s_kelisa UUID;
  v_s_pauh UUID;
  v_enrolled UUID[];
  v_primary_gid UUID;
  v_count INT;
  v_rejected BOOLEAN;
  v_err_msg TEXT;
  v_protected_before INT;
  v_protected_after INT;
BEGIN
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.customer_group_enrollments WHERE business_id = v_protected_biz_id)
  INTO v_protected_before;

  INSERT INTO auth.users (id, email, aud, role)
  VALUES (v_readonly_uid, 'm12.readonly@biztrack.local', 'authenticated', 'authenticated')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.profiles (id, email, full_name)
  VALUES (v_readonly_uid, 'm12.readonly@biztrack.local', 'M12 ReadOnly')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.business_users (business_id, user_id, role, branch_id)
  VALUES (v_target_biz_id, v_readonly_uid, 'ReadOnly', v_kelisa_branch_id)
  ON CONFLICT DO NOTHING;

  -- Create synthetic classes in Pauh Jaya & Kelisa Emas as Puan Hana
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_hana_uid::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  INSERT INTO public.groups (business_id, branch_id, name, monthly_fee, max_students, status)
  VALUES (v_target_biz_id, v_pauh_branch_id, 'M12 Pauh Math', 80, 20, 'Active') RETURNING id INTO v_g_pauh_1;

  INSERT INTO public.groups (business_id, branch_id, name, monthly_fee, max_students, status)
  VALUES (v_target_biz_id, v_pauh_branch_id, 'M12 Pauh Science', 80, 20, 'Active') RETURNING id INTO v_g_pauh_2;

  INSERT INTO public.groups (business_id, branch_id, name, monthly_fee, max_students, status)
  VALUES (v_target_biz_id, v_kelisa_branch_id, 'M12 Kelisa BM', 75, 20, 'Active') RETURNING id INTO v_g_kelisa_1;

  INSERT INTO public.groups (business_id, branch_id, name, monthly_fee, max_students, status)
  VALUES (v_target_biz_id, v_kelisa_branch_id, 'M12 Kelisa English', 75, 20, 'Active') RETURNING id INTO v_g_kelisa_2;

  INSERT INTO public.customers (business_id, branch_id, name, monthly_fee, status)
  VALUES (v_target_biz_id, v_pauh_branch_id, 'M12 Student Pauh', 150, 'Active') RETURNING id INTO v_s_pauh;

  -- ----------------------------------------------------------
  -- Switch to Kelisa Emas Staff: create student & enroll in 2 classes
  -- ----------------------------------------------------------
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_kelisa_staff_uid::text, 'role', 'authenticated')::text, true);

  INSERT INTO public.customers (business_id, branch_id, name, monthly_fee, status)
  VALUES (v_target_biz_id, v_kelisa_branch_id, 'M12 Student Kelisa', 140, 'Active') RETURNING id INTO v_s_kelisa;

  -- Test 1: Kelisa Staff enrolls Kelisa student in 2 Kelisa classes (deduplicating duplicates)
  v_enrolled := public.set_customer_group_enrollments(
    v_target_biz_id, v_s_kelisa, ARRAY[v_g_kelisa_1, v_g_kelisa_2, v_g_kelisa_1]
  );
  IF cardinality(v_enrolled) <> 2 OR NOT (v_g_kelisa_1 = ANY(v_enrolled) AND v_g_kelisa_2 = ANY(v_enrolled)) THEN
    RAISE EXCEPTION 'TEST 1 FAILED: Expected 2 Kelisa classes, got %', v_enrolled;
  END IF;

  SELECT assigned_group_id INTO v_primary_gid FROM public.customers WHERE id = v_s_kelisa;
  IF v_primary_gid <> v_g_kelisa_1 THEN
    RAISE EXCEPTION 'TEST 1b FAILED: Legacy assigned_group_id not synced (got %)', v_primary_gid;
  END IF;

  -- Test 2: Kelisa Staff CANNOT enroll Kelisa student in a Pauh Jaya class
  v_rejected := FALSE;
  BEGIN
    PERFORM public.set_customer_group_enrollments(v_target_biz_id, v_s_kelisa, ARRAY[v_g_kelisa_1, v_g_pauh_1]);
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Cross-branch enrollment denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 2 FAILED: Cross-branch enrollment was not rejected'; END IF;

  -- Test 3: Kelisa Staff CANNOT modify Pauh Jaya student's enrollments
  v_rejected := FALSE;
  BEGIN
    PERFORM public.set_customer_group_enrollments(v_target_biz_id, v_s_pauh, ARRAY[v_g_pauh_1]);
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 3 FAILED: Kelisa Staff modified Pauh student enrollments'; END IF;

  -- Test 4: Kelisa Staff can remove one class and clear all classes
  v_enrolled := public.set_customer_group_enrollments(v_target_biz_id, v_s_kelisa, ARRAY[v_g_kelisa_2]);
  IF v_enrolled <> ARRAY[v_g_kelisa_2] THEN RAISE EXCEPTION 'TEST 4a FAILED: Expected 1 class, got %', v_enrolled; END IF;

  v_enrolled := public.set_customer_group_enrollments(v_target_biz_id, v_s_kelisa, ARRAY[]::UUID[]);
  IF cardinality(v_enrolled) <> 0 THEN RAISE EXCEPTION 'TEST 4b FAILED: Expected 0 classes, got %', v_enrolled; END IF;

  SELECT assigned_group_id INTO v_primary_gid FROM public.customers WHERE id = v_s_kelisa;
  IF v_primary_gid IS NOT NULL THEN RAISE EXCEPTION 'TEST 4c FAILED: Legacy assigned_group_id should be NULL'; END IF;

  -- Re-enroll Kelisa student in both classes for visibility & transfer checks
  PERFORM public.set_customer_group_enrollments(v_target_biz_id, v_s_kelisa, ARRAY[v_g_kelisa_1, v_g_kelisa_2]);

  -- Test 5: Pauh Jaya Staff CANNOT see Kelisa Emas enrollments via RLS
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pauh_staff_uid::text, 'role', 'authenticated')::text, true);
  SELECT COUNT(*) INTO v_count FROM public.customer_group_enrollments WHERE customer_id = v_s_kelisa;
  IF v_count <> 0 THEN RAISE EXCEPTION 'TEST 5 FAILED: Pauh Staff saw % Kelisa enrollments!', v_count; END IF;

  -- Test 6: ReadOnly user can view own branch enrollments but CANNOT modify
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_readonly_uid::text, 'role', 'authenticated')::text, true);
  SELECT COUNT(*) INTO v_count FROM public.customer_group_enrollments WHERE customer_id = v_s_kelisa;
  IF v_count <> 2 THEN RAISE EXCEPTION 'TEST 6a FAILED: ReadOnly should view 2 Kelisa enrollments, saw %', v_count; END IF;

  v_rejected := FALSE;
  BEGIN
    PERFORM public.set_customer_group_enrollments(v_target_biz_id, v_s_kelisa, ARRAY[v_g_kelisa_1]);
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_err_msg = MESSAGE_TEXT;
    IF v_err_msg ILIKE '%Access denied%' THEN v_rejected := TRUE; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'TEST 6b FAILED: ReadOnly modified enrollments'; END IF;

  -- Test 7: Admin transfers Kelisa student to Pauh Jaya -> old Kelisa enrollments are auto-cleaned
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_hana_uid::text, 'role', 'authenticated')::text, true);
  UPDATE public.customers
  SET branch_id = v_pauh_branch_id, assigned_group_id = v_g_pauh_1
  WHERE id = v_s_kelisa AND business_id = v_target_biz_id;

  SELECT COUNT(*) INTO v_count
  FROM public.customer_group_enrollments
  WHERE customer_id = v_s_kelisa AND group_id IN (v_g_kelisa_1, v_g_kelisa_2);
  IF v_count <> 0 THEN RAISE EXCEPTION 'TEST 7a FAILED: Old Kelisa enrollments not cleaned up on branch transfer (% left)', v_count; END IF;

  SELECT COUNT(*) INTO v_count
  FROM public.customer_group_enrollments
  WHERE customer_id = v_s_kelisa AND group_id = v_g_pauh_1;
  IF v_count <> 1 THEN RAISE EXCEPTION 'TEST 7b FAILED: New Pauh class enrollment not synced on branch transfer'; END IF;

  -- Test 8: Protected workspace untouched
  RESET ROLE;
  SELECT
    (SELECT COUNT(*) FROM public.branches WHERE business_id = v_protected_biz_id) +
    (SELECT COUNT(*) FROM public.customer_group_enrollments WHERE business_id = v_protected_biz_id)
  INTO v_protected_after;
  IF v_protected_after <> v_protected_before THEN
    RAISE EXCEPTION 'TEST 8 FAILED: Protected workspace count changed (% -> %)', v_protected_before, v_protected_after;
  END IF;

  RAISE NOTICE 'ALL MIGRATION 12 MULTI-CLASS STUDENT ENROLLMENT TESTS PASSED!';
END $$;

ROLLBACK;
