# BIZTRACK TASK 3 — PHASE 2.2 FINAL AUDIT & CORRECTION REPORT

**Date:** November 13, 2026  
**Project:** BizTrack (`https://biz-track-eight.vercel.app/`)  
**Target Business:** `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)  
**Authorized Individual Salary Viewer:** Puan Hana (`akademikmega.admin@gmail.com` | Auth UID: `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)  
**Target Branches:**
- Pauh Jaya (`9420a109-4a28-47f3-93ff-f4be08012719`) — Staff: `akademikmega.pauhjaya@gmail.com` (`1d602572-2048-4526-bac0-05839ac06471`)
- Kelisa Emas (`e4f61aac-9629-4be7-ae7e-8d9b462233a4`) — Staff: `akademikmega.kelisaemas@gmail.com` (`2877f207-c3ff-4339-ad4e-823a3bd24e5f`)  
**Protected Workspace (UNTOUCHED):** `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)  
**Production Supabase Project:** `vzbazjzxonbkfpjljjdq` (**NO PRODUCTION CHANGES MADE IN THIS PASS**)

---

## 1. Original Defects Found During Final Audit

A rigorous line-by-line audit of the Phase 2.2 SQL, frontend, and test artifacts uncovered **five concrete security, attribution, and test-reliability defects**:

1. **Cross-Branch Directory & Personal Contact Exposure on `public.staff` (Item 3G):**
   - `08_salary_privacy.sql` previously granted `SELECT` on `phone` and `notes` to `authenticated` on `public.staff` and used `business_id IN (SELECT public.user_businesses())` for `SELECT`, allowing `Pauh Jaya Staff` to read `Kelisa Emas`-assigned teachers' directory rows as well as all teachers' personal `phone` and `notes`.
2. **Silent Historical Attribution Alteration on Ordinary `staff_payments` Updates (Item 3C):**
   - `enforce_staff_payment_branch()` previously allowed any `UPDATE` by `is_salary_authorized(OLD.business_id)` to change an existing `OLD.branch_id`, without distinguishing an authorized historical reconciliation operation (`assign_staff_payment_branch`) from an ordinary `UPDATE`.
3. **False-Positive Risk in SQL Denial Tests via `EXCEPTION WHEN OTHERS` (Item 3F):**
   - `supabase/08_salary_privacy_test.sql` contained **15** negative security tests using `EXCEPTION WHEN OTHERS THEN v_err_caught := TRUE;`, which could mask unrelated SQL errors (missing functions, invalid arguments, type errors) as passing authorization denials.
4. **Classification Ordering Bug in `get_historical_payroll_audit` for Multi-Branch Teachers:**
   - During local PostgreSQL 16.15 verification, `get_historical_payroll_audit` evaluated `AMBIGUOUS_PRE_MIGRATION_TRANSFER` before `AMBIGUOUS_MULTI_BRANCH` and populated `single_active_branch_id` from `(ARRAY_AGG(...))[1]` even when `active_branches > 1`, causing a dual-branch teacher (`active_branches = 2`) to be misclassified as `AMBIGUOUS_PRE_MIGRATION_TRANSFER` instead of `AMBIGUOUS_MULTI_BRANCH`.
5. **Transient Stale State During Branch Switching in `Dashboard.tsx` (Item 5.7):**
   - `Dashboard.tsx` did not call `setLoading(true)` at the start of `fetchDashboardStats()` or clear `payrollReconciliation` when `!isSalaryAuthorized`, leaving prior-branch KPIs/payroll visible briefly during branch switching.

---

## 2. Corrections Implemented

1. **Hardened `public.staff` Column Grants & Branch-Scoped Directory RLS (`supabase/08_salary_privacy.sql`):**
   - Revoked `phone` and `notes` from `GRANT SELECT (...) ON public.staff TO authenticated;`. Only `(id, business_id, branch_id, name, role, created_at, deleted_at, deleted_by)` are readable via `public.staff`, which is the exact minimum required by `Classes.tsx`, `Dashboard.tsx`, `Reports.tsx`, and `SystemHealth.tsx`.
   - Updated policy `"Business members can view staff directory"` to `USING (deleted_at IS NULL AND (public.has_branch_access(business_id, branch_id, false) OR (branch_id IS NULL AND business_id IN (SELECT public.user_businesses()))))`. `Pauh Jaya Staff` can now see only Pauh Jaya teachers (and unassigned `branch_id IS NULL` shared pool teachers for class assignment dropdowns), and **0** Kelisa Emas-assigned teachers.
2. **Separated Ordinary `UPDATE` from Historical Branch Reconciliation (`supabase/08_salary_privacy.sql`):**
   - `enforce_staff_payment_branch()` now blocks changing a non-NULL `OLD.branch_id` unless `current_setting('biztrack.reconcile_payment_branch', true) = 'true'` (which is set exclusively inside `public.assign_staff_payment_branch(...)` after `is_salary_authorized` and active-branch validation).
3. **Eliminated All `EXCEPTION WHEN OTHERS` Blocks (`supabase/08_salary_privacy_test.sql`):**
   - Replaced all 15 `EXCEPTION WHEN OTHERS` blocks with explicit `WHEN raise_exception` (`SQLSTATE = 'P0001'` + `GET STACKED DIAGNOSTICS` asserting `'Access denied%'` / `'Historical attribution protected%'`), `WHEN insufficient_privilege` (`SQLSTATE = '42501'`), or `WHEN foreign_key_violation`.
   - Added runtime tests for:
     - `3,700 + 1,800 + 500 = 6,000` unmapped payroll reconciliation (`ReconMonth 2099`).
     - Blocking `SELECT phone` and `SELECT notes` on `public.staff`.
     - Hiding `Kelisa Emas` teachers from `Pauh Jaya Staff` in `public.staff`.
     - Blocking ordinary `UPDATE public.staff_payments SET branch_id = ...`.
     - Rejecting cross-tenant `branch_id` on `INSERT INTO public.staff_payments`.
4. **Fixed `get_historical_payroll_audit` Multi-Branch Classification (`supabase/08_salary_privacy.sql`):**
   - Restricted `single_active_branch_id` to `active_branches = 1` and evaluated `WHEN COALESCE(tbs.active_branches, 0) > 1 THEN 'AMBIGUOUS_MULTI_BRANCH'` before transfer heuristics.
5. **Prevented Stale Branch Data During Switching (`src/pages/Dashboard.tsx`):**
   - Added `setLoading(true)` at the start of `fetchDashboardStats()` and cleared `setPayrollReconciliation(null)` when `!isSalaryAuthorized`.

---

## 3. Database Security Design

| Object | Security Control | Evidence |
|---|---|---|
| **`public.is_salary_authorized(UUID)`** | `SECURITY DEFINER`, owned by `postgres`, `SET search_path = public, pg_temp`, pins exact UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` and business `978d2b0c-6a2b-4c28-9000-71dc23f96781`. Generic `Creator`/`Admin` roles return `false`. | `08_salary_privacy.sql` lines 97–116 |
| **`public.staff`** | `REVOKE ALL FROM PUBLIC, anon, authenticated`. `GRANT SELECT (id, business_id, branch_id, name, role, created_at, deleted_at, deleted_by) TO authenticated`. Zero direct `INSERT/UPDATE/DELETE` grants. Branch-scoped `SELECT` policy; `INSERT/UPDATE/DELETE` policies require `is_salary_authorized(business_id)`. | `08_salary_privacy.sql` lines 621–685 |
| **`public.staff_payments`** | `REVOKE ALL FROM PUBLIC, anon, authenticated`; `GRANT SELECT, INSERT, UPDATE, DELETE TO authenticated`. Single `FOR ALL` RLS policy `"Authorized salary manager can access staff payments"` requiring `public.is_salary_authorized(business_id)`. Composite FK `(branch_id, business_id) -> public.branches(id, business_id)`. | `08_salary_privacy.sql` lines 150–155, 605–618 |
| **`public.expenses`** | Branch-isolated `SELECT/INSERT/UPDATE/DELETE` RLS policies via `public.has_branch_access(business_id, branch_id, ...)`. Trigger `trg_enforce_expense_branch` auto-assigns Staff branch on `INSERT` and prevents Staff from altering `branch_id` on `UPDATE`. | `08_salary_privacy.sql` lines 522–598, 673–708 |
| **Authorized RPCs** | `get_teachers_with_salary`, `save_teacher_with_salary`, `delete_teacher`, `get_payroll_reconciliation_summary`, `get_historical_payroll_audit`, `assign_staff_payment_branch` all enforce `is_salary_authorized(p_business_id)`. `get_staff_expenses_summary` pins `Staff` to `bu.branch_id` and rejects cross-branch requests. | `08_salary_privacy.sql` lines 715–1346 |

---

## 4. Historical Payroll Attribution, Unmapped Payroll & Reconciliation Results

- **Historical Attribution Design:** Pre-Migration 08 `staff_payments` rows have no `branch_id` or `group_id` column and `groups.teacher_id` has no history table. Therefore, `08_salary_privacy.sql` **never** backfills `staff_payments.branch_id` from `staff.branch_id` or `groups.teacher_id`. Uncertain records remain `branch_id IS NULL` (`Unmapped Payroll`) until explicitly assigned by Puan Hana via `assign_staff_payment_branch`.
- **Reconciliation Formula:**
  $$\text{Consolidated Payroll} = \text{Pauh Jaya Payroll} + \text{Kelisa Emas Payroll} + \text{Unmapped Payroll}$$
- **Verified `3,700 + 1,800 + 500 = 6,000` Scenario (`ReconMonth 2099` in `08_salary_privacy_test.sql` & `tests/salary_privacy.test.tsx`):**
  - Puan Hana `get_payroll_reconciliation_summary`: `consolidated_payroll = 6000`, `pauh_jaya_payroll = 3700`, `kelisa_emas_payroll = 1800`, `unmapped_payroll = 500`, `is_reconciled = FALSE`, difference `6000 - (3700 + 1800 + 500) = 0`.
  - Pauh Jaya Staff `get_staff_expenses_summary`: `3700` (excludes RM 500 unmapped and RM 1,800 Kelisa Emas).
  - Kelisa Emas Staff `get_staff_expenses_summary`: `1800` (excludes RM 500 unmapped and RM 3,700 Pauh Jaya).
  - After Puan Hana reconciles the RM 500 unmapped payment to Pauh Jaya via `assign_staff_payment_branch`: `6000 = 4200 + 1800 + 0`, `is_reconciled = TRUE`.

---

## 5. Rollback Verification Results

Tested in disposable PostgreSQL 16.15 (`biztrack_test`) against captured pre-Migration 08 catalog snapshot (`audit_snapshot`):
- **Default Data-Preserving Rollback (`08_salary_privacy_rollback.sql`):**
  - `0` `pg_policies` diffs, `0` column ACL (`attacl`) diffs, `0` `pg_proc` diffs, `0` `pg_trigger` diffs, `0` broader table privileges granted.
  - `100%` of historical `staff_payments` rows and reconciled `branch_id` values preserved.
- **Opt-In Schema Drop Rollback (`SET biztrack.drop_migration_08_columns = 'true'`):**
  - Drops `branch_id` columns, composite FKs, and indexes cleanly (`0` remaining `branch_id` columns on `staff`, `staff_payments`, `expenses`).
- **Live Production Alignment Note:** As verified in the read-only Step 1 Production audit ([BIZTRACK_TASK_3_LIVE_PRODUCTION_AUDIT_REPORT.md](file:///c:/Users/user/BizTrack/docs/reports/BIZTRACK_TASK_3_LIVE_PRODUCTION_AUDIT_REPORT.md)), live Production uses policy name `"Users can access data in their business"` with `public.user_businesses()`, which matches `08_salary_privacy_rollback.sql` lines 62–86.

---

## 6. Frontend Access-Control Verification

- **`AuthContext.tsx`**: `isSalaryAuthorized` is strictly `user?.id === 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6' && businessId === '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
- **`Sidebar.tsx` & `Teachers.tsx`**: Teachers navigation link is hidden when `!isSalaryAuthorized`; `Teachers.tsx` renders `null` (and redirects to `/`) when `!authLoading && !isSalaryAuthorized`, uses `get_teachers_with_salary`, `save_teacher_with_salary`, `delete_teacher`, `get_historical_payroll_audit`, `get_payroll_reconciliation_summary`, and `assign_staff_payment_branch` exclusively, with zero `.from('staff')` or `.from('staff_payments')` fallbacks.
- **`Dashboard.tsx` & `Reports.tsx`**: Fetch payroll aggregates exclusively via `get_staff_expenses_summary` (scoped by `selectedBranchId`), reset loading/reconciliation state cleanly on branch switch, and display the explicit unmapped payroll reconciliation banner only when `isSalaryAuthorized && unmapped_payroll > 0`.
- **`Classes.tsx`, `Expenses.tsx`, `SystemHealth.tsx`**: `Classes.tsx` queries only `staff(id, name)`; `Expenses.tsx` filters by `selectedBranchId` and never queries `staff_payments`; `SystemHealth.tsx` queries only `staff` head count for `Creator`.

---

## 7. Test Commands Executed & Actual Results

1. **Local PostgreSQL 16.15 Full Migration, Reconciliation & Rollback Suite:**
   - Command: `wsl -d Ubuntu-24.04 -u postgres -- bash /mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/run_migration_08_suite.sh`
   - Result: **PASSED (Exit Code 0)** across all 9 stages (`PART A PASSED`, `PART B PASSED` including `ReadOnly` aggregate policy & active-only `delete_teacher` class unassignment, `PART C PASSED` fail-closed branch anomaly subtests, `Rollback snapshot comparison PASSED: 0 policy diffs, 0 column ACL diffs, 0 function diffs, 0 trigger diffs, 0 broader grants, 100% historical financial data preserved`, non-target multi-branch coexistence verified).
2. **Frontend & Payroll Allocation Unit/Integration Suite:**
   - Command: `npx tsx tests/salary_privacy.test.tsx`
   - Result: **60 PASSED, 0 FAILED (Exit Code 0)** (includes executable async race-condition tests on `executeDashboardFetch`).
3. **Linter & Production Build:**
   - Command: `npm run lint; npm run build`
   - Result: **`0` lint errors** (14 pre-existing warnings), `tsc -b && vite build` **PASSED (Exit Code 0)**.

---

## 8. Final SQL Audit Corrections Applied (Local-Only Pass)

1. **Correction 1 — Preserve Historical Class Relationships in `delete_teacher()` (`supabase/08_salary_privacy.sql`):**
   - Updated `delete_teacher()` to unassign only genuinely active classes (`WHERE teacher_id = p_teacher_id AND business_id = p_business_id AND deleted_at IS NULL AND status = 'Active'`), preserving `teacher_id` on inactive and soft-deleted historical classes so `get_historical_payroll_audit()` retains historical branch evidence.
2. **Correction 2 — Fail-Closed Branch Verification in `get_payroll_reconciliation_summary()` (`supabase/08_salary_privacy.sql`):**
   - Removed hard-coded `COALESCE` fallback branch UUIDs.
   - Fails closed (`RAISE EXCEPTION`) if Pauh Jaya (`9420a109-4a28-47f3-93ff-f4be08012719`) or Kelisa Emas (`e4f61aac-9629-4be7-ae7e-8d9b462233a4`) is missing, duplicated by name match, or has an unexpected UUID.
   - Added `unexpected_branch_payroll NUMERIC` and `unexpected_branch_count INT` to the return table; `is_reconciled` is `TRUE` only when `unmapped_payment_count = 0`, `unexpected_branch_count = 0`, `unexpected_branch_payroll = 0`, and `consolidated_payroll = pauh_jaya_payroll + kelisa_emas_payroll + unmapped_payroll`.
3. **Correction 3 — Staff Branch Backfill Semantics (`supabase/08_salary_privacy.sql` & `supabase/08_salary_privacy_test.sql`):**
   - `staff.branch_id` is treated strictly as current default operational assignment only; `staff_payments.branch_id` is never auto-populated from `staff.branch_id` or `groups.teacher_id`, and teachers with incomplete or ambiguous class history retain `staff.branch_id IS NULL`.
4. **Correction 4 — `ReadOnly` Aggregate Policy Alignment (`supabase/08_salary_privacy.sql` & `supabase/08_salary_privacy_test.sql`):**
   - Documented and runtime-tested in `get_staff_expenses_summary()` that `ReadOnly` matches `07_multi_branch.sql` Case 4: branch-assigned `ReadOnly` (`bu.branch_id IS NOT NULL`) is restricted to their assigned branch aggregate only; unassigned `ReadOnly` (`bu.branch_id IS NULL`) has business-wide scalar aggregate access only; neither has any individual salary or payment record access.
5. **Final Two Defects Pass (`supabase/08_salary_privacy.sql`, `src/lib/dashboardFetch.ts`, `src/pages/Dashboard.tsx`):**
   - **Enforced Exactly Two Target Branches in `get_payroll_reconciliation_summary()`:** Counts **all** branches for `p_business_id` (inactive branches are intentionally **not** excluded so a disabled/rogue third branch cannot silently bypass the invariant) and fails closed if `v_total_branch_count <> 2`, in addition to enforcing exact Pauh Jaya (`9420a109-4a28-47f3-93ff-f4be08012719`) and Kelisa Emas (`e4f61aac-9629-4be7-ae7e-8d9b462233a4`) UUIDs and duplicate-name checks. Tested in `08_salary_privacy_test.sql` Part C (`C8a-1` third branch with 0 payments, `C8a-2` third branch with payments, `C8a-3` third inactive branch, `C8b` missing branch, `C8c` duplicate name, `C8d` unexpected UUID).
   - **Prevented Dashboard Stale Async Responses (`src/lib/dashboardFetch.ts`, `src/pages/Dashboard.tsx`):** Added monotonic `fetchSeqRef` request-generation gating (`executeDashboardFetch`) and `useEffect` unmount/supersession cleanup so stale async responses or errors never overwrite KPIs, payroll reconciliation, recent payments/expenses, teacher counts, or trend charts, and never clear `loading` while a newer request is in flight. Verified with executable async race-condition regression tests in `tests/salary_privacy.test.tsx` Section 10.

---

## 9. Remaining Limitations & Files Changed

- **Remaining Limitations:**
  1. Unassigned teachers (`staff.branch_id IS NULL`) remain visible in the non-salary `public.staff` directory (`id, name, role`) to same-business staff so `Classes.tsx` can assign shared/new teachers to classes; personal fields (`phone`, `notes`, `salary_type`, `salary_amount`) are completely revoked.
  2. Live Production (`vzbazjzxonbkfpjljjdq`) currently has `0` rows in `public.staff_payments` (per Step 1 read-only audit), so Production begins with `RM 0.00` unmapped payroll, though any future pre-migration-style unmapped rows would require Puan Hana's confirmation via `Teachers.tsx`.
- **Files Changed:**
  - [supabase/08_salary_privacy.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy.sql)
  - [supabase/08_salary_privacy_test.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_test.sql)
  - [src/lib/dashboardFetch.ts](file:///c:/Users/user/BizTrack/src/lib/dashboardFetch.ts)
  - [src/pages/Dashboard.tsx](file:///c:/Users/user/BizTrack/src/pages/Dashboard.tsx)
  - [tests/salary_privacy.test.tsx](file:///c:/Users/user/BizTrack/tests/salary_privacy.test.tsx)
  - [docs/reports/BIZTRACK_TASK_3_SALARY_PRIVACY_FINAL_AUDIT.md](file:///c:/Users/user/BizTrack/docs/reports/BIZTRACK_TASK_3_SALARY_PRIVACY_FINAL_AUDIT.md)

**Explicit Confirmation:** Production (`vzbazjzxonbkfpjljjdq`) and the protected workspace (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`) were **NOT** modified in any way. No Git commit, push, merge, or deployment was executed.

**Status:** `READY FOR INDEPENDENT REVIEW`
