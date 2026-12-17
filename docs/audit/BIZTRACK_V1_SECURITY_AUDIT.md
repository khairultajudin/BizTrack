# BIZTRACK V1.0 — SECURITY & DATABASE INTEGRITY AUDIT

**Production Supabase Project:** `vzbazjzxonbkfpjljjdq` (PostgreSQL `17.6`)  
**Commit Inspected:** `56c2cf4758aa4af09d20ba98b0098da345af2d7a`  
**Audit Date:** 15 November 2026  
**Audit Mode:** Strictly Read-Only (`pg_class`, `pg_policies`, `pg_proc`, `pg_constraint`, `has_*_privilege`)

---

## 1. Database Integrity & Target Workspace Baseline

Verified directly on Production `vzbazjzxonbkfpjljjdq` for target business `978d2b0c-6a2b-4c28-9000-71dc23f96781`:
- **Active Counts:** `2` branches (`Pauh Jaya`, `Kelisa Emas`), `3` `business_users`, `3` students (`customers`), `4` active classes (`groups`), `21` active teachers (`staff`), `3` `staff_branch_assignments`, `0` `payments`, `0` active `expenses`, `0` active `staff_payments`.
- **Null Branch Check:** `0` students, `0` active classes, `0` payments, `0` active expenses, and `0` active staff payments have `branch_id IS NULL`.
- **Teacher Profile Duplicates (Pre-Existing):** `21` active teacher rows correspond to `19` distinct trimmed lowercase names (`duplicate_teacher_names = 2`), which pre-date Migration 09. Migration 09 preserved all 21 profiles without creating new duplicates (`0` duplicate `(staff_id, branch_id)` rows in `staff_branch_assignments`).
- **Protected Workspace (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`):** `3` staff, `0` branches, `0` `staff_branch_assignments` — completely untouched.

---

## 2. RLS & Table Privilege Audit

All 18 application tables in `public` have Row Level Security enabled (`relrowsecurity = true`), except the internal provenance table `_migration_08_added_columns` (`relrowsecurity = false`), for which `has_table_privilege('authenticated', ...)` and `has_table_privilege('anon', ...)` both return `false` (no client read/write access).

### Critical / High / Medium RLS Findings
1. **STRONG — Operational & Financial Tables (`customers`, `groups`, `payments`, `expenses`, `branches`):**
   - Protected by `has_branch_access(business_id, branch_id, <require_write>)` and `is_business_admin(business_id)`.
   - `Staff` are strictly isolated to their assigned `branch_id`; `ReadOnly` are blocked from `INSERT`/`UPDATE`/`DELETE` at the DB level even where UI buttons are visible (`Students.tsx`, `Classes.tsx`).
2. **STRONG — Salary Privacy (Migration 08) & Multi-Branch Teacher Assignments (Migration 09):**
   - `has_column_privilege('authenticated', 'public.staff', 'salary_amount', 'SELECT')` = `false`.
   - `has_column_privilege('authenticated', 'public.staff', 'salary_type', 'SELECT')` = `false`.
   - `has_column_privilege('authenticated', 'public.staff', 'name', 'SELECT')` = `true`.
   - `public.staff_payments` and salary-category `public.expenses` are restricted strictly to `public.is_salary_authorized(business_id)` (exact UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` on `978d2b0c-6a2b-4c28-9000-71dc23f96781`).
   - `public.staff_branch_assignments` enforces composite FKs (`staff_branch_assignments_staff_biz_fkey`, `staff_branch_assignments_branch_biz_fkey`), `UNIQUE (staff_id, branch_id)`, trigger `trg_enforce_staff_branch_assignment`, and `INSERT`/`UPDATE`/`DELETE` RLS gated strictly to `is_salary_authorized(business_id)`.
   - `public.staff` `SELECT` RLS and `get_staff_directory(UUID)` ensure Branch Staff see **only** teachers assigned to their branch in `staff_branch_assignments` (never unassigned teachers or other-branch-only teachers).
3. **MEDIUM — Broad RLS on Settings & Import Tables (`business_settings`, `creator_settings`, `import_history`):**
   - Production `pg_policies` confirms `business_settings`, `creator_settings`, and `import_history` use `ALL` for `roles: {public}` with `qual: (business_id IN (SELECT user_businesses()))`.
   - Any authenticated member of a business (including `Staff` or `ReadOnly`) could call the Supabase REST API directly to modify `business_settings`, `creator_settings`, or `import_history`, bypassing the `Creator`/`Admin` UI checks in `CreatorSettings.tsx`.

---

## 3. `SECURITY DEFINER` Functions, `search_path`, and `EXECUTE` Grants

Inspected all 36 `public` functions in `pg_proc`:
- **Migration 08 & 09 Functions (PASS):** All Migration 08 and Migration 09 RPCs and helpers (`is_salary_authorized`, `get_staff_directory`, `get_teachers_with_salary`, `set_teacher_branch_assignments`, `save_teacher_with_salary`, `delete_teacher`, `get_financial_summary`, `get_monthly_financial_summary`, `reconcile_salary_expense`, `get_payroll_reconciliation_summary`, `is_multi_branch_business`, `is_unscoped_business_viewer`, `enforce_staff_branch_assignment`, etc.) are owned by `postgres`, have `SECURITY DEFINER = true`, `search_path=public, pg_temp`, `anon_exec = false`, and `auth_exec = true` (except `resolve_authorized_expense_branch` which is internal `auth_exec = false`).
- **MEDIUM — Legacy Functions Missing `SET search_path` and/or Having `anon` EXECUTE:**
  - `create_business(text)`: `SECURITY DEFINER`, `config: null` (no `search_path`), `anon_exec: true`.
  - `handle_new_user()`: `SECURITY DEFINER`, `config: null`, `anon_exec: true`.
  - `user_businesses()`: `SECURITY DEFINER`, `config: null`, `anon_exec: true`.
  - `has_branch_access`, `is_business_admin`, `check_student_class_branch`, `enforce_operational_branch_id`, `protect_business_users_immutability`: `search_path=public, pg_temp` is set, but `anon_exec: true` (should be revoked from `PUBLIC`/`anon`).
  - `handle_linked_staff_payment_soft_delete()`, `protect_linked_staff_payment_delete()`: `config: ["search_path=public"]` (missing `pg_temp`).
- **LOW — Hardcoded UIDs & Client-Side Route Guards:**
  - `AuthContext.tsx:170-171` hardcodes `TARGET_SALARY_ADMIN_UID` and `TARGET_SALARY_BIZ_ID` (intentional for Puan Hana isolation, but not multi-tenant configurable).
  - `App.tsx` does not wrap `/settings`, `/branches`, `/analytics`, or `/data-imports` in route-level role guards (relies on component checks or Sidebar hiding).

---

## 4. Storage Security (`invoices` Bucket)

- Private bucket `invoices`, max `5 MB`, MIME `application/pdf` only.
- DB constraint `payments_invoice_path_format_check` enforces `{business_id}/{payment_id}/*.pdf`.
- `StorageService.ts` validates path ownership (`isPathOwnedByBusiness`), blocks `..` traversal, and issues 300-second signed URLs.
