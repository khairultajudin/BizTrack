# BIZTRACK TASK 3 — PHASE 2.6 REPORT
**Unlinked Salary Expense Reconciliation & Financial Accuracy Remediation (LOCAL ONLY)**

**Target Business:** PUSAT TUISYEN AKADEMIK MEGA (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)  
**Authorized Salary Administrator:** Puan Hana (`d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)  
**Branches:** Pauh Jaya (`9420a109-4a28-47f3-93ff-f4be08012719`), Kelisa Emas (`e4f61aac-9629-4be7-ae7e-8d9b462233a4`)  
**Protected Workspace:** `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (untouched)  

---

## 1. Executive Summary

Phase 2.6 resolves the financial accuracy gap identified in Phase 2.5 where unlinked Salary-category `expenses` rows (such as standalone Salary expenses without a corresponding `staff_payments` row) were unconditionally excluded from `Total Expenses`.

- **Explicit Classification:** Added `salary_reconciliation_status` (`linked_duplicate` | `standalone` | `unresolved`) on `public.expenses`, alongside `staff_payment_id` with a 1-to-1 unique partial index (`uidx_expenses_staff_payment_id`) and an enforcing trigger (`trg_enforce_expense_salary_reconciliation`).
- **Updated Financial Formula:** `Total Expenses = Non-Salary Expenses + Authoritative Teacher Payroll + Confirmed Standalone Salary Expenses`, while `unresolved` Salary expenses are tracked separately in `unresolved_salary_expense_count` / `unresolved_salary_expense_amount` and set `is_reconciled = false`.
- **Reconciliation Workflow:** Added restricted `SECURITY DEFINER` RPCs (`get_unresolved_salary_expenses`, `get_reconcilable_staff_payments`, `reconcile_salary_expense`) and an `isSalaryAuthorized`-only reconciliation modal in `Expenses.tsx` with confirmation and `activity_logs` audit logging.

---

## 2. Pre-Change Inspection Findings (Phase 2.5 Baseline)

Before Phase 2.6 edits:
- `get_expenses_summary` and `get_monthly_expenses_summary` excluded every row matching `public.is_salary_expense_category(e.category)` (`Salary`, `Salaries`, `Payroll`, `Wage`, `Wages`).
- `get_financial_summary` and `get_monthly_financial_summary` summed only non-salary `expenses` + `staff_payments`, excluding all Salary-category `expenses` regardless of `staff_payment_id`.
- As a result, a genuine standalone Salary expense (e.g., RM 600) with `staff_payment_id IS NULL` was omitted from `total_expenses`, understating expenses and overstating `net_profit`, with no pending-reconciliation indicator.

---

## 3. Data Classification & Integrity Design (`supabase/08_salary_privacy.sql`)

| Classification (`salary_reconciliation_status`) | `staff_payment_id` | Financial Treatment |
| :--- | :--- | :--- |
| `linked_duplicate` | Non-null (`staff_payments.id`) | Excluded from `expenses` sum (`staff_payments` is authoritative; no double-counting) |
| `standalone` | `NULL` | Included in `standalone_salary_expenses` and `total_expenses` |
| `unresolved` | `NULL` | Excluded from `total_expenses` (prevents double-counting); reported in `unresolved_salary_expense_count` & `unresolved_salary_expense_amount` with `is_reconciled = false` |

- **Schema & Provenance:** `salary_reconciliation_status TEXT DEFAULT NULL` with `expenses_salary_reconciliation_status_check` is tracked in `_migration_08_added_columns` for opt-in structural rollback.
- **1-to-1 Payment Linking:** `uidx_expenses_staff_payment_id` (`UNIQUE` partial index `WHERE staff_payment_id IS NOT NULL AND deleted_at IS NULL`) prevents linking one `staff_payments` row to multiple active `expenses` rows.
- **Safe Historical Backfill:** Existing Salary-category rows with `staff_payment_id IS NOT NULL` are marked `'linked_duplicate'`; existing unlinked rows (`staff_payment_id IS NULL`) are marked `'unresolved'` (never guessed via fuzzy matching).
- **Trigger Enforcement (`enforce_expense_salary_reconciliation`):**
  - Rejects `staff_payment_id` on non-Salary expenses and clears `salary_reconciliation_status`.
  - Restricts Salary-category expense inserts/updates to `public.is_salary_authorized(NEW.business_id)` (raising `SQLSTATE '42501'` if unauthorized).
  - Enforces same-business and exact same-branch consistency between `expenses.branch_id` and `staff_payments.branch_id`.

---

## 4. Centralized Financial Summary RPCs

Both `public.get_financial_summary` and `public.get_monthly_financial_summary` now return:
- `non_salary_expenses`
- `teacher_payroll` (`public.staff_payments`)
- `standalone_salary_expenses` (`salary_reconciliation_status = 'standalone'`)
- `unresolved_salary_expense_count`
- `unresolved_salary_expense_amount`
- `total_expenses = non_salary_expenses + teacher_payroll + standalone_salary_expenses`
- `is_reconciled = (unresolved_salary_expense_count = 0)`
- Plus `collections`, `net_profit`, and `effective_branch_id` on `get_financial_summary`.

Branch Staff continue to receive only aggregate totals/counts scoped to their own branch via `resolve_authorized_expense_branch`; individual Salary records remain hidden.

---

## 5. Reconciliation Workflow & Audit Trail

- **Restricted RPCs (Puan Hana Only — `is_salary_authorized`):**
  - `public.get_unresolved_salary_expenses(p_business_id, p_branch_id)`
  - `public.get_reconcilable_staff_payments(p_business_id, p_branch_id)`
  - `public.reconcile_salary_expense(p_business_id, p_expense_id, p_new_status, p_staff_payment_id)` — validates business/branch consistency, prevents duplicate linking, updates classification, and inserts an audit entry into `public.activity_logs`.
- **Frontend UI (`src/pages/Expenses.tsx`):**
  - Renders an `isSalaryAuthorized`-only amber banner when unresolved Salary expenses exist, opening a modal displaying `id`, `date`, `amount`, `branch_name`, and `description`.
  - Requires explicit confirmation (`Review & Confirm` -> `Confirm & Save Classification`) before calling `reconcile_salary_expense`.
- **Dashboard & Reports (`src/pages/Dashboard.tsx`, `src/pages/Reports.tsx`):**
  - Both display a **Pending Salary Expense Reconciliation** banner when `!isReconciled && unresolvedSalaryExpenseCount > 0`.
  - `Reports.tsx` labels KPIs `Confirmed Expenses (Pending Reconciliation)` and `Confirmed Net Profit (Pending Reconciliation)` whenever `isReconciled === false`.

---

## 6. Files Modified

- [08_salary_privacy.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy.sql)
- [08_salary_privacy_rollback.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_rollback.sql)
- [08_salary_privacy_test.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_test.sql)
- [dashboardFetch.ts](file:///c:/Users/user/BizTrack/src/lib/dashboardFetch.ts)
- [reportsFetch.ts](file:///c:/Users/user/BizTrack/src/lib/reportsFetch.ts)
- [Dashboard.tsx](file:///c:/Users/user/BizTrack/src/pages/Dashboard.tsx)
- [Reports.tsx](file:///c:/Users/user/BizTrack/src/pages/Reports.tsx)
- [Expenses.tsx](file:///c:/Users/user/BizTrack/src/pages/Expenses.tsx)
- [salary_privacy.test.tsx](file:///c:/Users/user/BizTrack/tests/salary_privacy.test.tsx)

---

## 7. Verification Results (Post-Final-Edit)

All 6 local verification suites ran after the final edit and exited with code `0`:

| Check | Result |
| :--- | :--- |
| `run_prod_baseline_suite.sh` | **Exit 0** — `PART A PASSED`, `PART B PASSED`, `PART C PASSED`, `PRODUCTION-BASELINE ROLLBACK & ISOLATION VERIFIED` (`0` policy diffs, `0` leftover functions/triggers, protected workspace `staff=0`). |
| `run_migration_08_suite.sh` | **Exit 0** — `PART A PASSED`, `PART B PASSED` (including Part B10 Scenarios A/B/C, auth fail-closed, duplicate/cross-branch link rejection, and `activity_logs` audit), `PART C PASSED`. |
| `test_phase_2_4_sql.sh` | **Exit 0** — `ALL PHASE 2.4 FK IDEMPOTENCY & ROLLBACK TESTS PASSED`. |
| `npx tsx tests/salary_privacy.test.tsx` | **Exit 0** — `TEST SUMMARY: 91 PASSED, 0 FAILED`. |
| `npm run lint` | **Exit 0** — `0 errors`, `14 warnings` (pre-existing) across 68 files. |
| `npm run build` | **Exit 0** — `tsc -b && vite build`, `✓ built in 1.41s`. |

> **Local Only:** Zero SQL executed against Supabase Production (`vzbazjzxonbkfpjljjdq`), zero changes to protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, and zero git commits, pushes, or deployments.
