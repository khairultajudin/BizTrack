# BizTrack Task 3 — Phase 2.7 Targeted Remediation Report

**Status:** `READY FOR INDEPENDENT REVIEW`  
**Scope:** Local-only remediation (no Production SQL executed against `vzbazjzxonbkfpjljjdq`, protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` untouched, no git commit/push/deploy).

---

## 1. Summary of Changes

### 1.1 Eliminated Part B10 SQL Test False Positives (`supabase/08_salary_privacy_test.sql`)
- Replaced `EXCEPTION WHEN ... raise_exception` blocks that could swallow deliberate `RAISE EXCEPTION 'SECURITY FAILURE ...'` / `'INTEGRITY FAILURE ...'` assertions in `B10a-1..4`, `B10b-2`, and `B10b-3`.
- Each negative test now uses an explicit `v_rejected BOOLEAN := false;` flag with `GET STACKED DIAGNOSTICS` validating the expected SQLSTATE/error message (`42501` / `'Access denied'` for unauthorized calls, `'23505'` / `'already linked'` for duplicate `staff_payment_id`, `'Branch mismatch'` for cross-branch links), and performs `IF NOT v_rejected THEN RAISE EXCEPTION ...` **outside** the `BEGIN ... EXCEPTION` block.
- Added positive-control regression test `B10b-4` confirming an allowed `reconcile_salary_expense(..., 'standalone', NULL)` call completes without setting `v_rejected := true`.

### 1.2 Linked Payroll Hard-Delete & Soft-Delete Integrity (`supabase/08_salary_privacy.sql`, `supabase/08_salary_privacy_rollback.sql`)
- **`expenses_staff_payment_id_fkey` (`ON DELETE RESTRICT`)**: Updated DDL in `supabase/08_salary_privacy.sql` to drop/recreate the FK with `ON DELETE RESTRICT` when an existing constraint has `confdeltype <> 'r'`.
- **`expenses_linked_duplicate_requires_payment_check`**: Added table `CHECK` constraint enforcing `(salary_reconciliation_status IS DISTINCT FROM 'linked_duplicate') OR (staff_payment_id IS NOT NULL)`.
- **`protect_linked_staff_payment_delete()` + `trg_protect_linked_staff_payment_delete` (`BEFORE DELETE ON public.staff_payments`)**: Rejects hard-deletion of any `staff_payments` row referenced by an active (`deleted_at IS NULL`) `public.expenses` row (`SQLSTATE '23503'`).
- **`handle_linked_staff_payment_soft_delete()` + `trg_handle_linked_staff_payment_soft_delete` (`AFTER UPDATE OF deleted_at ON public.staff_payments`)**: When `OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL`, automatically unlinks active linked `public.expenses` rows (`staff_payment_id = NULL`, `salary_reconciliation_status = 'unresolved'`), never silently converting them to `'standalone'`, and logs `action = 'staff_payment_soft_deleted_unlink'` to `public.activity_logs`.
- **`supabase/08_salary_privacy_rollback.sql`**: Added drops for both new triggers/functions and `expenses_linked_duplicate_requires_payment_check`.
- **Runtime SQL Tests (`B10d-1`, `B10d-2`, `B10e` in `supabase/08_salary_privacy_test.sql`)**: Verified hard-delete rejection (`23503`), soft-delete unlinking to `'unresolved'`, `activity_logs` audit entry, updated `get_financial_summary` & `get_monthly_financial_summary` (`unresolved_salary_expense_count = 1`, `is_reconciled = false`), and rejection of direct `linked_duplicate` with `NULL` `staff_payment_id`.

### 1.3 `Expenses.tsx` Async Race, Context Reset & Error Handling (`src/lib/expensesFetch.ts`, `src/pages/Expenses.tsx`)
- Extracted `executeExpensesFetch` and `executeReconcilePaymentOptionsFetch` into `src/lib/expensesFetch.ts` with `buildExpensesContextKey`.
- Added monotonic sequence guards (`fetchSeqRef`, `reconcileOptionsSeqRef`), `useEffect` cleanup invalidation, immediate state clear on context change or missing `businessId`, `loadedContextKey` display gating, visible error banner + Retry button on fetch failure, and race-safe payment-option loading in the Reconciliation Modal.
- Added Section `[17]` executable race/error/retry tests in `tests/salary_privacy.test.tsx`.

---

## 2. Verification Matrix

| Suite | Type | Command | Result |
| :--- | :--- | :--- | :--- |
| Production Baseline Compatibility & Rollback | Actual PostgreSQL 16.15 runtime | `wsl -u postgres bash .../run_prod_baseline_suite.sh` | **Exit 0** (PART A, PART B, PART C, rollback parity & protected workspace isolation passed) |
| Migration 08 Full Security & Reconciliation | Actual PostgreSQL 16.15 runtime | `wsl -u postgres bash .../run_migration_08_suite.sh` | **Exit 0** (PART A, PART B, PART C, snapshot rollback & reconciliation passed) |
| Phase 2.4 FK Idempotency & Rollback | Actual PostgreSQL 16.15 runtime | `wsl -u postgres bash .../test_phase_2_4_sql.sh` | **Exit 0** (All FK idempotency & fail-closed cases passed) |
| Frontend & Policy Test Suite | Static source assertions + mocked async/SSR tests | `npx tsx tests/salary_privacy.test.tsx` | **Exit 0** (`96 PASSED, 0 FAILED`) |
| Linter | Static analysis (`oxlint`) | `npm run lint` | **Exit 0** (`0 errors`, 14 pre-existing warnings) |
| Production TypeScript + Vite Build | Compiler & bundler | `npm run build` | **Exit 0** (`tsc -b && vite build` succeeded) |

---

## 3. Final Status

**READY FOR INDEPENDENT REVIEW**
