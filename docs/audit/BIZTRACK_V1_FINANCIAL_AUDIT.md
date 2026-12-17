# BIZTRACK V1.0 — FINANCIAL CALCULATION & ACCURACY AUDIT

**Scope:** Database RPCs (`supabase/08_salary_privacy.sql`), `Dashboard.tsx`, `Payments.tsx`, `Expenses.tsx`, `Reports.tsx`, `Analytics.tsx`, `AnalyticsService.ts`, and `src/lib/currency.ts`.  
**Commit Inspected:** `56c2cf4758aa4af09d20ba98b0098da345af2d7a`  
**Audit Date:** 15 November 2026

---

## 1. Authoritative Financial Formulas (Dashboard & Reports)

The authoritative financial engine lives in PostgreSQL (`08_salary_privacy.sql`) via `get_financial_summary` and `get_monthly_financial_summary`:
- **Total Income (Collections):** `SUM(payments.amount)` where `status = 'Paid'` for the target `business_id`, period (`month`/`year` or date range), and optional `branch_id`.
- **Total Expenses:**
  $$\text{Total Expenses} = \text{Non-Salary Expenses} + \text{Teacher Payroll } (\texttt{staff\_payments}) + \text{Confirmed Standalone Salary Expenses}$$
  - **Excludes** `unresolved` salary expenses and `linked_duplicate` salary expenses to prevent double-counting with `staff_payments`.
  - **Excludes** soft-deleted records (`deleted_at IS NULL`) on `expenses` and `staff_payments`.
  - For non-salary-authorized users (e.g. Branch Staff), `get_financial_summary` and `get_monthly_financial_summary` return branch-scoped aggregates while hiding individual salary details.
- **Net Profit:** `collections - total_expenses`.
- **Outstanding Payments (Dashboard):** `SUM(payments.amount)` where `status = 'Pending'` for the current month/year and selected branch.
- **Currency Formatting:** `src/lib/currency.ts` formats `NUMERIC`/`NUMERIC(10, 2)` values using `Intl.NumberFormat('en-MY', { currency: 'MYR', minimumFractionDigits: 2, maximumFractionDigits: 2 })` and displays `RM`.

---

## 2. Cross-Module Comparison & Discrepancies

| Metric | Dashboard (`Dashboard.tsx`) | Reports (`Reports.tsx`) | Analytics (`Analytics.tsx` + `AnalyticsService.ts`) |
|---|---|---|---|
| **Total Income** | `get_financial_summary.collections` (`status = 'Paid'`) | Client sums `payments.amount` filtered by `year`, `month`, `payment_status` (defaults `'Paid'`, can be switched to `'Pending'`/`'Cancelled'`), `class_id`, `teacher_id`, `branch_id` | Client sums `payments.amount` (`status = 'Paid'`, `year`, optional `month`). **Ignores `branch_id`** |
| **Total Expenses** | `get_financial_summary.total_expenses` (authoritative) | `get_monthly_financial_summary.total_expenses` (authoritative), **EXCEPT set to `RM 0.00` if `class_id` or `teacher_id` filter is active** (`Reports.tsx:102`) | **DIVERGENT:** Sums only raw `public.expenses` (`date` in year). **Omits `staff_payments` (payroll) completely, ignores `salary_reconciliation_status`, ignores `deleted_at IS NULL`, ignores `branch_id`** |
| **Net Profit** | `collections - total_expenses` | `totalInc - totalExp` (equals `totalInc` when class/teacher filter is active) | `Income - Incomplete Expenses` (overstates profit when payroll exists) |
| **Outstanding** | `SUM(payments.amount)` (`status = 'Pending'`, current month/year, branch-scoped) | Not a separate KPI; only visible if user filters `Payment Status = Pending` | `SUM(payments.amount)` (`status = 'Pending'`, per month, **ignores `branch_id`**) |
| **Payment Methods** | Not shown | Not shown | `AnalyticsService.getPaymentMethods` groups `Paid` payments by `payment_method` for full year (**ignores `month` and `branch_id`**) |

---

## 3. Specific Financial Risks Identified

1. **HIGH — `Analytics.tsx` / `AnalyticsService.ts` Divergence from Dashboard & Reports:**
   - Because `AnalyticsService` queries `public.expenses` directly instead of calling `get_monthly_financial_summary`, it **omits all `staff_payments`**, **counts unresolved/duplicate salary expenses**, **ignores `deleted_at IS NULL`**, **ignores `selectedBranchId`**, and **exposes aggregate salary expenses** in charts without checking `isSalaryAuthorized`.
   - `AnalyticsService.ts:48` uses `new Date(e.date).getMonth()` on `YYYY-MM-DD` strings (UTC midnight), which can shift an expense into the previous month in negative UTC offsets.
   - `AnalyticsService.getPaymentMethods` ignores `filters.month` even when selected in `Analytics.tsx`.
2. **MEDIUM — `Reports.tsx` Behaviour with Class/Teacher & Status Filters:**
   - Filtering by a specific Class or Teacher sets `Total Expenses = RM 0.00` (`Reports.tsx:102`), which makes `Net Profit = Total Income` without an inline explanation banner.
   - Changing `Payment Status` filter to `Pending` or `Cancelled` displays those amounts under the `"Total Income"` KPI label (`Reports.tsx:112-166`).
3. **LOW — Hardcoded Branch Names in Unmapped Payroll Banners (`Dashboard.tsx:369`, `Teachers.tsx:503`):**
   - The reconciliation summary formula hardcodes `"Pauh Jaya"` and `"Kelisa Emas"` labels in the UI text (the underlying SQL RPC `get_payroll_reconciliation_summary` already enforces a 2-branch check).
4. **INFORMATIONAL — `BaseRepository.ts:99-112` Hard Delete:**
   - `FinanceService.deletePayment` calls `paymentRepo.softDelete(...)`, which in `BaseRepository` actually runs `.delete()` (hard delete) rather than setting `deleted_at`. Meanwhile `Payments.tsx` queries `payments` without a `deleted_at IS NULL` filter.
