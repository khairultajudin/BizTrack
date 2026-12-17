# BIZTRACK TASK 3 — PHASE 2.5 REPORT
**Payroll Double-Counting Prevention, Teacher Salary Privacy & Financial Reporting Consistency (LOCAL ONLY)**

**Target Business:** PUSAT TUISYEN AKADEMIK MEGA (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)  
**Authorized Individual Salary Administrator:** Puan Hana (`d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)  
**Branches:** Pauh Jaya (`9420a109-4a28-47f3-93ff-f4be08012719`), Kelisa Emas (`e4f61aac-9629-4be7-ae7e-8d9b462233a4`)  
**Protected Workspace:** `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (untouched)  

---

## 1. Executive Summary

Phase 2.5 remediates payroll double-counting, restores safe branch-scoped Teacher Directory access for Staff/non-Hana roles, and centralizes Dashboard and Reports financial aggregation on shared PostgreSQL `SECURITY DEFINER` RPCs—without modifying Supabase Production (`vzbazjzxonbkfpjljjdq`), deleting historical records, or weakening tenant/branch/salary isolation.

- **Double-Counting Prevention:** `public.staff_payments` is the single authoritative source of Teacher Payroll. Salary-category rows in `public.expenses` (matched by `public.is_salary_expense_category`) are excluded from Non-Salary Expenses in `get_expenses_summary`, `get_monthly_expenses_summary`, `get_financial_summary`, and `get_monthly_financial_summary`.
- **Safe Teacher Directory:** `public.get_staff_directory(p_business_id)` exposes only `(id, business_id, branch_id, name, role, created_at)` scoped to the caller's authorized branch (or all branches for Puan Hana / generic Creator / Admin), while `salary_type`, `salary_amount`, `phone`, `notes`, and `staff_payments` remain blocked for non-Hana users.
- **Centralized Reporting & Fail-Closed UI:** Both `Dashboard.tsx` and `Reports.tsx` consume `get_financial_summary` / `get_monthly_financial_summary` with strict response parsing (`unwrapFinancialSummaryRpc`, `unwrapMonthlyFinancialSummaryRpc`), sequence-guarded async fetches (`executeDashboardFetch`, `executeReportsFetch`), context-key gating, and error banners with Retry.

---

## 2. Scope & Safety Confirmation

- **LOCAL ONLY:** Zero SQL or writes were executed against Supabase Production (`vzbazjzxonbkfpjljjdq`).
- **Git / Deploy:** Zero commits, pushes, merges, or deployments were performed.
- **Protected Workspace:** `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` remains outside Migration 08 scope and untouched (verified in PostgreSQL rollback/isolation checks).
- **Historical Data Preservation:** Zero historical `expenses` or `staff_payments` rows were deleted or rewritten.

---

## 3. Double-Counting Prevention Architecture

1. **Authoritative Formula:**
   - `Total Expenses = Non-Salary Expenses + Authoritative Teacher Payroll`
   - `Net Profit = Collections - Total Expenses`
2. **Optional Provenance Link:**
   - Added nullable `staff_payment_id UUID` on `public.expenses` with FK `expenses_staff_payment_id_fkey` (`ON DELETE SET NULL`) and partial index `idx_expenses_staff_payment_id`, tracked in `_migration_08_added_columns` for provenance-based rollback.
3. **Exclusion of Salary-Category `expenses`:**
   - `public.get_expenses_summary` and `public.get_monthly_expenses_summary` exclude `public.is_salary_expense_category(e.category)` (`Salary`, `Salaries`, `Payroll`, `Wage`, `Wages`).
   - `public.get_financial_summary` and `public.get_monthly_financial_summary` sum non-salary `expenses` + `public.staff_payments` (`deleted_at IS NULL`).

---

## 4. Teacher Directory & Salary Privacy Access Control

| Role | `/teachers` Nav & Route | Individual Salary / `staff_payments` | Directory Columns (`id, business_id, branch_id, name, role, created_at`) | Aggregate Branch Teacher Payroll |
| :--- | :--- | :--- | :--- | :--- |
| **Puan Hana** (`d2b660bf-...`) | Allowed (Full Management UI) | Full access across target business | All branches | Consolidated + per-branch |
| **Pauh Jaya Staff** (`1d602572-...`) | Allowed (Read-Only Directory) | Denied (RLS + column ACL + RPC) | Pauh Jaya branch only | Pauh Jaya branch only |
| **Kelisa Emas Staff** (`2877f207-...`) | Allowed (Read-Only Directory) | Denied (RLS + column ACL + RPC) | Kelisa Emas branch only | Kelisa Emas branch only |
| **Generic Creator / Admin** | Allowed (Read-Only Directory) | Denied (`get_teachers_with_salary` fail-closed) | All branches | Consolidated + per-branch |

- `Sidebar.tsx` renders `/teachers` whenever `modules.teachers` is enabled.
- `App.tsx` removes `<SalaryAuthorizedRoute>` from `/teachers` so `Teachers.tsx` handles the role-split UI directly.
- `Teachers.tsx` calls `get_staff_directory` for `!isSalaryAuthorized` and hides `Add Teacher`, `Phone`, `Salary Type`, `Monthly Amount`, `Actions`, `Payroll Reconciliation`, and edit/delete/pay modals.

---

## 5. Centralized Financial Reporting RPCs

- **`public.get_financial_summary(p_business_id, p_start_date, p_end_date, p_month, p_year, p_branch_id)`** (`SECURITY DEFINER`, `OWNER TO postgres`, `SET search_path = public, pg_temp`, `GRANT EXECUTE TO authenticated`):
  - Resolves branch access via `resolve_authorized_expense_branch` (fail-closed on unauthorized cross-branch requests).
  - Computes `collections` (Paid student `payments`), `non_salary_expenses` (non-salary `expenses`), `teacher_payroll` (`staff_payments`), `total_expenses`, `net_profit`, and `effective_branch_id`.
- **`public.get_monthly_financial_summary(p_business_id, p_year, p_branch_id)`** (`SECURITY DEFINER`, `OWNER TO postgres`, `SET search_path = public, pg_temp`, `GRANT EXECUTE TO authenticated`):
  - Returns 12 monthly rows `(month_num, month_name, collections, non_salary_expenses, teacher_payroll, total_expenses, net_profit, effective_branch_id)` using the exact same formula for Reports.

---

## 6. Dashboard & Reports Consistency & Hardening

- **`src/lib/dashboardFetch.ts`**:
  - Exported `formatSafeDashboardError`.
  - Added strict parsers `unwrapFinancialSummaryRpc` and `unwrapMonthlyFinancialSummaryRpc` validating finite numbers and valid PostgreSQL numeric strings while rejecting `null`, `undefined`, empty/whitespace strings, booleans, `NaN`, `Infinity`, `-Infinity`, and malformed strings.
- **`src/pages/Dashboard.tsx`**:
  - Uses `get_financial_summary` via `unwrapFinancialSummaryRpc` for KPIs and 6-month trend.
- **`src/lib/reportsFetch.ts`**:
  - Added sequence-guarded `executeReportsFetch` with `EMPTY_REPORTS_SUMMARY`, `loadedContextKey` gating, and fail-closed reset on missing `businessId` or RPC failure.
- **`src/pages/Reports.tsx`**:
  - Uses `executeReportsFetch`, `get_monthly_financial_summary` via `unwrapMonthlyFinancialSummaryRpc`, `get_staff_directory` for the teacher filter dropdown, `unwrapSupabaseQuery`, `loadedContextKey` gating, and an error banner with a Retry button (never silently converting RPC failures to RM 0).

---

## 7. Files Modified or Created

| File | Change Summary |
| :--- | :--- |
| `supabase/08_salary_privacy.sql` | Added `staff_payment_id` + FK/index, `get_staff_directory`, non-salary filtering in `get_expenses_summary` / `get_monthly_expenses_summary`, and centralized `get_financial_summary` / `get_monthly_financial_summary`. |
| `supabase/08_salary_privacy_rollback.sql` | Added drops for `get_staff_directory`, `get_financial_summary`, `get_monthly_financial_summary`; added `staff_payment_id` provenance rollback; documented restoration of broad pre-Migration-08 access on rollback. |
| `supabase/08_salary_privacy_test.sql` | Added Part B9 runtime PostgreSQL tests for `get_staff_directory`, `get_financial_summary`, `get_monthly_financial_summary`, and double-counting prevention. |
| `src/components/layout/Sidebar.tsx` | Re-enabled `/teachers` navigation link when `modules.teachers` is enabled. |
| `src/App.tsx` | Removed `<SalaryAuthorizedRoute>` wrapper from `/teachers`. |
| `src/pages/Teachers.tsx` | Implemented role-split safe Teacher Directory for `!isSalaryAuthorized` vs full salary management for Puan Hana. |
| `src/lib/dashboardFetch.ts` | Exported `formatSafeDashboardError`; added `FinancialSummaryPayload`, `MonthlyFinancialRow`, `unwrapFinancialSummaryRpc`, `unwrapMonthlyFinancialSummaryRpc`. |
| `src/lib/reportsFetch.ts` | Created sequence-guarded `executeReportsFetch` with fail-closed resets and `EMPTY_REPORTS_SUMMARY`. |
| `src/pages/Dashboard.tsx` | Switched KPIs and 6-month trend to `get_financial_summary` via `unwrapFinancialSummaryRpc`. |
| `src/pages/Reports.tsx` | Switched Reports aggregation to `get_monthly_financial_summary`, `get_staff_directory`, `executeReportsFetch`, `loadedContextKey` gating, and error/Retry UI. |
| `tests/salary_privacy.test.tsx` | Updated directory/source assertions and added Section 16 tests for Phase 2.5 RPC parsers and `executeReportsFetch` race/error/retry/null-`businessId` handling. |

---

## 8. Verification Results (Post-Final-Edit)

All 6 local verification suites ran after the final edit and exited with code `0`:

| Check | Command | Classification | Latest Result |
| :--- | :--- | :--- | :--- |
| **Production-Baseline SQL Suite** | `wsl -d Ubuntu-24.04 -u postgres -- bash .../run_prod_baseline_suite.sh` | Executed against local PostgreSQL 16.15 (`biztrack_prod_baseline_test`) | **Exit 0**: `PART A PASSED`, `PART B PASSED`, `PART C PASSED`, `PRODUCTION-BASELINE ROLLBACK & ISOLATION VERIFIED` (`0` policy diffs, `0` leftover functions/triggers, protected workspace `staff=0`). |
| **Migration 08 Isolated SQL Suite** | `wsl -d Ubuntu-24.04 -u postgres -- bash .../run_migration_08_suite.sh` | Executed against local PostgreSQL 16.15 (`biztrack_test`) | **Exit 0**: `PART A PASSED`, `PART B PASSED`, `PART C PASSED`, `ALL MIGRATION 08 ISOLATED POSTGRESQL 16.15 TESTS, SNAPSHOT ROLLBACK & RECONCILIATION CHECKS PASSED`. |
| **Phase 2.4 FK Idempotency Suite** | `wsl -d Ubuntu-24.04 -u postgres -- bash .../test_phase_2_4_sql.sh` | Executed against local PostgreSQL 16.15 (`biztrack_p24_test`) | **Exit 0**: `ALL PHASE 2.4 FK IDEMPOTENCY & ROLLBACK TESTS PASSED`. |
| **Frontend & Security Unit Suite** | `npx tsx tests/salary_privacy.test.tsx` | Executed TypeScript tests (in-memory mocks/renders + static source assertions) | **Exit 0**: `TEST SUMMARY: 91 PASSED, 0 FAILED`. |
| **ESLint** | `npm run lint` | Static analysis (`oxlint`) | **Exit 0**: `0 errors`, `14 warnings` (68 files). |
| **Production Build** | `npm run build` | TypeScript (`tsc -b`) + Vite (`vite build`) | **Exit 0**: `✓ built in 1.29s`. |

---

## 9. Evidence Classification

- **Executed Database Tests:** `run_prod_baseline_suite.sh`, `run_migration_08_suite.sh`, and `test_phase_2_4_sql.sh` executed real PostgreSQL DDL, triggers, RLS policies, `SET LOCAL ROLE authenticated` JWT claims, RPCs, and rollback scripts in disposable local PostgreSQL 16.15 databases.
- **Executed In-Memory / Mocked Frontend Tests:** `tests/salary_privacy.test.tsx` sections covering `executeDashboardFetch`, `executeReportsFetch`, `unwrapFinancialSummaryRpc`, `unwrapMonthlyFinancialSummaryRpc`, `unwrapStaffPayrollRpc`, and `mapPayrollReconciliationRow` executed in Node/tsx with simulated async responses.
- **Static Assertions / Build Checks:** `tests/salary_privacy.test.tsx` source-inspection assertions, `npm run lint`, and `npm run build` (`tsc -b && vite build`).
- **Live Production Execution:** **None** (strictly prohibited in this local-only phase).

---

## 10. Rollback Readiness

- `supabase/08_salary_privacy_rollback.sql` cleanly drops `get_staff_directory`, `get_financial_summary`, `get_monthly_financial_summary`, and all other Migration 08 functions/triggers/policies, restoring pre-Migration-08 catalog state (`0` policy diffs, `0` leftover functions/triggers verified in `run_prod_baseline_suite.sh`).
- Structural column drops (including `staff_payment_id`) remain opt-in via `biztrack.drop_migration_08_columns = 'true'` and `_migration_08_added_columns` provenance tracking.
- Rolling back Migration 08 restores broad pre-Migration-08 salary table access as documented in the rollback script header.

---

## 11. Known Limitations & Pre-Production Notes

1. `npm run build` reports Vite's pre-existing chunk-size informational notice (`index-*.js` > 500 kB); no build errors.
2. `npm run lint` reports 14 pre-existing warnings (`no-unused-vars`, `only-export-components`, `exhaustive-deps`, `no-empty-pattern`) with 0 errors.
3. Live Supabase Production (`vzbazjzxonbkfpjljjdq`) has **not** been modified; Production deployment requires separate explicit approval.

---

## 12. Protected Workspace Verification

- `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` was verified untouched before and after Migration 08 and after rollback in local PostgreSQL test suites (`staff=0`, no backfill or branch mutation).

---

## 13. Branch Isolation Summary

- Pauh Jaya Staff (`1d602572-...`) and Kelisa Emas Staff (`2877f207-...`) can only view their own branch's `get_staff_directory` rows and aggregate `teacher_payroll` / `non_salary_expenses` / `collections` in `get_financial_summary` and `get_monthly_financial_summary`; cross-branch `p_branch_id` requests fail closed.

---

## 14. Double-Counting Test Scenario Verified (Part B9)

- Seeded November 2099 fixtures in `08_salary_privacy_test.sql`:
  - `staff_payments`: Pauh Jaya RM 2,000, Kelisa Emas RM 1,500 + RM 500 (= RM 2,000), unmapped historical RM 500.
  - `expenses`: Pauh Jaya matching `Salary` RM 2,000 (`staff_payment_id` linked), plus Part B8 non-salary RM 1,400 (PJ) and RM 450 (KE), plus standalone `Salary` RM 600 (KE).
  - `payments`: Pauh Jaya RM 10,000, Kelisa Emas RM 8,000.
- Verified:
  - Pauh Jaya Staff: `collections=10000`, `non_salary_expenses=1400`, `teacher_payroll=2000` (NOT 4000), `total_expenses=3400`, `net_profit=6600`.
  - Kelisa Emas Staff: `collections=8000`, `non_salary_expenses=450`, `teacher_payroll=2000`, `total_expenses=2450`, `net_profit=5550`.
  - Puan Hana consolidated: `collections=18000`, `non_salary_expenses=1850`, `teacher_payroll=4500`, `total_expenses=6350`, `net_profit=11650`.
  - Historical `Salary`-category `expenses` rows remain preserved untouched.

---

## 15. Readiness Recommendation

Phase 2.5 local implementation and verification are complete with all 6 local suites passing (`exit code 0`). Ready for independent review and Production migration approval when authorized.
