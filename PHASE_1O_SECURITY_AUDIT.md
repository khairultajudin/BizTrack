# BizTrack — Phase 1O: Final Security Audit & Isolated Execution Report

**Date:** 2026-11-06  
**Project:** BizTrack — Task 2 Multi-Branch Management (RM350 Package)  
**Repository:** `https://github.com/khairultajudin/BizTrack`  
**Target Business:** `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)  
**Protected Tenants (Untouched):**
- `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)
- `MK Venture` (`f126001a-7ce1-4ed4-819b-a82ebf3f826d`)

---

## 1. Executive Summary & Verification Matrix

### Explicit Verification Distinction

In strict compliance with Phase 1O reporting rules, every verification category is separated below:

| Verification Category | Scope / Artifact | Status | Evidence Summary |
| :--- | :--- | :--- | :--- |
| **1. Static Code Review** | [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql), [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql), [07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) | **COMPLETED** | Full line-by-line review of all RLS policies (`PERMISSIVE` + `RESTRICTIVE`), `SECURITY DEFINER` helpers, triggers, composite FKs, and rollback dependencies. |
| **2. Production Inventory (Read-Only SQL)** | [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql) | **PREPARED — NOT EXECUTED ON PRODUCTION** | Syntax and catalog queries validated against local PostgreSQL 16; **not executed against Supabase Production (`vzbazjzxonbkfpjljjdq`)** per strict execution boundary. |
| **3. Isolated Database Execution (Migration, 63-Test RLS Harness, Rollback & Post-Rollback)** | Local disposable PostgreSQL 16.15 (`biztrack_test` in WSL 2 `Ubuntu-24.04`) with Supabase `auth`/`storage`/`authenticated` (`NOBYPASSRLS NOSUPERUSER`) emulation | **EXECUTED & PASSED (73 / 73 TOTAL EXECUTED CHECKS)** | **63 / 63** RLS test cases in [07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) + **10 / 10** backfill, rollback safety guard (`9.1`, `9.2`, `9.2b`, `9.3`, `9.4`), clean unforced rollback, and post-rollback checks (`9.5`–`9.9`) executed and passed. |
| **4. Supabase HTTP Storage API Integration** | HTTP-layer signed URL generation (`createSignedUrl`), 5 MB upload stream limit, HTTP MIME header parsing | **NOT EXECUTED (REQUIRES LIVE SUPABASE STORAGE API)** | SQL-level `storage.objects` RLS (`SELECT`, `INSERT`, `UPDATE`, `DELETE`) and bucket metadata (`public = false`, `file_size_limit = 5242880`, `allowed_mime_types = ['application/pdf']`) are **EXECUTION VERIFIED** in PostgreSQL (`Tests 1.19, 1.20, 1.22, 9.9`). HTTP API layer requires staging/post-deployment API verification. |

---

## 2. Confirmed Defects Found & Fixed During Phase 1N / 1O Audit & Live Execution

Live execution in the isolated PostgreSQL 16.15 environment uncovered and resolved the following concrete SQL defects:

### Defect 1 — Multi-Branch Detection Security Downgrade When All Branches Are Deactivated (Fixed in `07_multi_branch.sql`)
- **Vulnerability:** Earlier versions of `public.has_branch_access()`, `public.enforce_operational_branch_id()`, and `public.check_student_class_branch()` checked `WHERE business_id = ... AND is_active = true` to decide whether a business is multi-branch. If an Admin temporarily set `is_active = false` on all branches of `Akademik Mega`, the business silently reverted to single-tenant mode—granting `Staff` business-wide access across all branches and permitting `branch_id IS NULL` writes.
- **Fix Applied:** Multi-branch detection in all three functions now checks `EXISTS (SELECT 1 FROM public.branches WHERE business_id = ...)` **regardless of `is_active`**. Once any branch configuration exists for a business, multi-branch isolation remains permanently enforced. Meanwhile, operational writes (`INSERT`, `UPDATE`, `DELETE`) explicitly require the target branch to have `is_active = true` (`Tests 8.1`–`8.5`).

### Defect 2 — Alphabetical BEFORE UPDATE Trigger Ordering on `public.customers` (Fixed in `07_multi_branch.sql`)
- **Finding:** PostgreSQL fires `BEFORE UPDATE` triggers on the same table in alphabetical order: `trg_check_student_class_branch` fires before `trg_enforce_customer_branch`. When testing `business_id` immutability on a customer whose `branch_id` belonged to the original business, `trg_check_student_class_branch` raised a branch mismatch error before `trg_enforce_customer_branch` could raise the `business_id` immutability error.
- **Fix Applied:** Added the explicit `IF TG_OP = 'UPDATE' AND NEW.business_id IS DISTINCT FROM OLD.business_id` guard at the top of `public.check_student_class_branch()` so `business_id` immutability is always checked first (`Test 6.10`).

### Defect 3 — Missing Table-Level Privileges on `public.branches` for `authenticated` Role (Fixed in `07_multi_branch.sql`)
- **Finding:** `public.branches` is created in Migration 07 after baseline `GRANT` statements in earlier migrations. Without an explicit `GRANT SELECT, INSERT, UPDATE, DELETE ON public.branches TO authenticated;`, non-superuser execution under `SET LOCAL ROLE authenticated` fails with table-level `permission denied for table branches` before RLS policies are evaluated.
- **Fix Applied:** Added `GRANT SELECT, INSERT, UPDATE, DELETE ON public.branches TO authenticated;` immediately after `CREATE TABLE IF NOT EXISTS public.branches`.

### Defect 4 — Rollback Dependency Drop-Order Failure on `public.is_business_admin(UUID)` (Caught by Live Execution & Fixed in `07_multi_branch_rollback.sql`)
- **Finding:** During live execution of [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql), PostgreSQL raised:
  ```text
  ERROR: cannot drop function is_business_admin(uuid) because other objects depend on it
  DETAIL: policy Business admins can manage branches on table branches depends on function is_business_admin(uuid)
  ```
  Section 7 attempted to drop `public.is_business_admin(UUID)` at line 248 while `POLICY "Business admins can manage branches" ON public.branches` was not dropped until Section 12 (line 314).
- **Fix Applied:** Moved `DROP POLICY IF EXISTS "Business admins can manage branches" ON public.branches;` and `DROP POLICY IF EXISTS "Business members can view branches" ON public.branches;` into Section 7 immediately before `DROP FUNCTION IF EXISTS public.has_branch_access(UUID, UUID, BOOLEAN);` and `DROP FUNCTION IF EXISTS public.is_business_admin(UUID);`. Verified via clean unforced execution of [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql).

### Defect 5 — Test Harness Baseline Schema Alignment & State Restoration (`07_multi_branch_test.sql`)
- **Findings:**
  1. `public.payments` baseline schema (`03_master_schema_fix.sql`) requires `month TEXT NOT NULL`, `year INT NOT NULL`, `amount NUMERIC(10,2) NOT NULL`, `payment_date DATE NOT NULL`, `payment_method TEXT NOT NULL`, and `status IN ('Paid', 'Pending', 'Cancelled')`.
  2. In PostgreSQL RLS, `UPDATE` and `DELETE` against rows filtered out by `USING (...)` affect `0 rows` rather than raising `SQLSTATE 42501` (`42501` is raised on `INSERT` or when `OLD` passes `USING` and `NEW` fails `WITH CHECK`).
  3. `Test 6.8` updated `v_payment_alpha` to `v_branch_beta` and needed to restore it back to `v_branch_alpha` before `Section 8` count assertions ran.
- **Fix Applied:** Updated [07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) so all 63 test cases align with the exact baseline schema and PostgreSQL 16 RLS semantics.

---

## 3. Production RLS Inventory Script (Prepared — Read-Only)

- **File:** [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql)
- **Execution Status:** **NOT EXECUTED ON PRODUCTION** (validated for SQL syntax and catalog compatibility against local PostgreSQL 16).
- **What It Inspects:**
  1. Table-level `relrowsecurity` and `relforcerowsecurity` for `public.branches`, `public.business_users`, `public.customers`, `public.groups`, `public.payments`, and `storage.objects`.
  2. Complete `pg_policies` dump (`policyname`, `permissive`, `roles`, `cmd`, `qual`, `with_check`).
  3. Automated conflict detector flagging any unknown `PERMISSIVE` policies (especially legacy `cmd = 'ALL'` policies) not explicitly dropped by Migration 07.
  4. Non-internal triggers (`pg_trigger`), helper functions (`pg_proc` + `prosecdef` + `proconfig`), and role privilege grants (`information_schema.role_table_grants`).

---

## 4. Isolated Test Environment Architecture

- **Database Engine:** `PostgreSQL 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)` running locally inside WSL 2 (`Ubuntu-24.04`), database `biztrack_test`.
- **Supabase Emulation Bootstrap (`bootstrap_local_supabase.sql`):**
  - Roles: `anon`, `authenticated` (`NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOLOGIN NOBYPASSRLS`), `service_role`.
  - Auth Functions: `auth.uid()` reading `request.jwt.claim.sub` and `auth.jwt()` reading `request.jwt.claims`.
  - Storage Schema: `storage.buckets` and `storage.objects` with `ROW LEVEL SECURITY` enabled, plus `storage.foldername(text)`, `storage.filename(text)`, and `storage.extension(text)`.
- **Baseline Migrations Applied:**
  1. `supabase/03_master_schema_fix.sql`
  2. `supabase/04_create_business_fix.sql`
  3. `supabase/05_profile_rls_and_backfill.sql`
  4. `supabase/06_invoice_pdf_upload.sql`
- **Seeded Tenants (`seed_target_businesses.sql`):**
  - `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`) — 1 pre-existing class, 1 student, 1 payment with `invoice_path`, 1 storage object in `invoices` bucket.
  - `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`) — Legacy duplicate business (must remain untouched).
  - `MK Venture` (`f126001a-7ce1-4ed4-819b-a82ebf3f826d`) — Active single-tenant business (must remain untouched and operate with `branch_id IS NULL`).
- **Role-Based Execution Enforcement:**
  - Every RLS test switches context via `SET LOCAL ROLE authenticated` and `set_config('request.jwt.claim.sub', ...)`, then calls `pg_temp.assert_rls_actor(v_user_id)` which verifies:
    - `current_user = 'authenticated'`
    - `pg_roles.rolsuper = false`
    - `pg_roles.rolbypassrls = false`
    - `auth.uid() = p_expected_uid`

---

## 5. Complete Isolated Test Execution Results (73 / 73 Checks Executed & Passed)

### 5.1 Role-Based RLS Test Harness ([supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) — 63 / 63 Passed)

| Test ID | Actor (`authenticated` Role) | Operation & Target | Expected Result | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1.1** | `Staff Alpha` | `SELECT` on `public.branches` | Sees Branch Alpha (`1`), Branch Beta (`0`) | `pos=1, neg=0` | **PASS** |
| **1.2** | `Staff Alpha` | `INSERT` / `UPDATE` on `public.branches` | `INSERT` raises `42501`; `UPDATE` affects `0` rows | `SQLSTATE=42501`, `UPDATE=0 rows` | **PASS** |
| **1.3** | `Staff Alpha` | `SELECT` on `public.groups` | Sees Class Alpha (`1`), Class Beta (`0`) | `pos=1, neg=0` | **PASS** |
| **1.4** | `Staff Alpha` | `INSERT` own-branch class on `public.groups` | `1` row inserted, `branch_id = v_branch_alpha` | `1 row`, `branch_id` verified | **PASS** |
| **1.5** | `Staff Alpha` | `INSERT` cross-branch class (`v_branch_beta`) | Rejected with `SQLSTATE = '42501'` | `SQLSTATE=42501` (`new row violates row-level security policy for table "groups"`) | **PASS** |
| **1.6** | `Staff Alpha` | `UPDATE` own-branch vs cross-branch class | Own-branch updates `1` row; cross-branch updates `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **1.7** | `Staff Alpha` | `DELETE` own-branch vs cross-branch class | Own-branch deletes `1` row; cross-branch deletes `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **1.8** | `Staff Alpha` | `SELECT` on `public.customers` | Sees Student Alpha (`1`), Student Beta (`0`) | `pos=1, neg=0` | **PASS** |
| **1.9** | `Staff Alpha` | `INSERT` own-branch student on `public.customers` | `1` row inserted, `branch_id = v_branch_alpha` | `1 row`, `branch_id` verified | **PASS** |
| **1.10** | `Staff Alpha` | `INSERT` cross-branch student (`v_branch_beta`) | Rejected with `SQLSTATE = '42501'` | `SQLSTATE=42501` (`new row violates row-level security policy for table "customers"`) | **PASS** |
| **1.11** | `Staff Alpha` | `UPDATE` own-branch vs cross-branch student | Own-branch updates `1` row; cross-branch updates `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **1.12** | `Staff Alpha` | `DELETE` own-branch vs cross-branch student | Own-branch deletes `1` row; cross-branch deletes `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **1.13** | `Staff Alpha` | `SELECT` on `public.payments` | Sees Payment Alpha (`1`), Payment Beta (`0`) | `pos=1, neg=0` | **PASS** |
| **1.14** | `Staff Alpha` | `INSERT` own-branch payment on `public.payments` | `1` row inserted, `amount = 180.00`, `branch_id = v_branch_alpha` | `1 row`, values verified | **PASS** |
| **1.15** | `Staff Alpha` | `INSERT` cross-branch payment (`v_branch_beta`) | Rejected with `SQLSTATE = '42501'` | `SQLSTATE=42501` (`new row violates row-level security policy for table "payments"`) | **PASS** |
| **1.16** | `Staff Alpha` | `UPDATE` own-branch payment (non-branch fields) | `1` row updated (`amount = 195.00`, `branch_id` unchanged) | `1 row`, values verified | **PASS** |
| **1.17** | `Staff Alpha` | `UPDATE` payment `branch_id` (re-attribution attempt) | Blocked by trigger with `SQLSTATE = 'P0001'` | `SQLSTATE=P0001` (`Branch Violation: Only business Admins or Creators can change the branch attribution of an existing payment`) | **PASS** |
| **1.18** | `Staff Alpha` | `DELETE` own-branch vs cross-branch payment | Own-branch deletes `1` row; cross-branch deletes `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **1.19** | `Staff Alpha` | `DELETE` on `storage.objects` (Branch Beta invoice) | Denied (`0` rows deleted; object remains in `storage.objects`) | `0 rows deleted` | **PASS** |
| **1.20** | `Staff Alpha` | `DELETE` on `storage.objects` (Branch Alpha invoice) | Permitted (`1` row deleted) | `1 row deleted` | **PASS** |
| **1.21** | `Staff Alpha` | `UPDATE` on `public.business_users` (role/branch escalation) | Denied by `AS RESTRICTIVE` + `PERMISSIVE` policies (`0` rows) | `0 rows affected` | **PASS** |
| **1.22** | `Staff Alpha` | Task 1 Invoice PDF regression (`storage.objects` + `payments.invoice_path`) | Own-branch PDF upload/view/replace (`1` row), `.exe` rejected (`42501`), cross-business upload rejected (`42501`), cross-branch `invoice_path` update `0` rows | All 6 sub-assertions verified | **PASS** |
| **2.1** | `Staff Beta` | `SELECT` on `public.branches` | Sees Branch Beta (`1`), Branch Alpha (`0`) | `pos=1, neg=0` | **PASS** |
| **2.2** | `Staff Beta` | `SELECT` on `public.groups` | Sees Class Beta (`1`), Class Alpha (`0`) | `pos=1, neg=0` | **PASS** |
| **2.3** | `Staff Beta` | `UPDATE` own-branch vs cross-branch class | Own-branch updates `1` row; cross-branch updates `0` rows | `own=1 row`, `cross=0 rows` | **PASS** |
| **2.4** | `Staff Beta` | `SELECT` on `public.customers` | Sees Student Beta (`1`), Student Alpha (`0`) | `pos=1, neg=0` | **PASS** |
| **2.5** | `Staff Beta` | `INSERT` / `UPDATE` / `DELETE` own-branch student | `1` row inserted, updated, and deleted in Branch Beta | `1 row` each | **PASS** |
| **2.6** | `Staff Beta` | `SELECT` / `INSERT` / `DELETE` own-branch payment | Sees Beta (`1`), Alpha (`0`); inserts & deletes `1` row | `pos=1, neg=0, ins=1, del=1` | **PASS** |
| **3.1** | `Staff Unassigned` | `SELECT` on `public.branches` | Fail-closed (`0` branches visible) | `0 rows` | **PASS** |
| **3.2** | `Staff Unassigned` | `SELECT` on `groups`, `customers`, `payments` | Fail-closed (`0` rows across all 3 tables) | `0 rows` | **PASS** |
| **3.3** | `Staff Unassigned` | `INSERT` on `public.customers` | Rejected with `SQLSTATE = '42501'` | `SQLSTATE=42501` | **PASS** |
| **3.4** | `Staff Unassigned` | `UPDATE` on `public.business_users` (self-assign branch/Admin) | Blocked (`0` rows affected; role remains `'Staff'`, `branch_id IS NULL`) | `0 rows affected` | **PASS** |
| **4.1** | `ReadOnly Alpha` | `SELECT` on `public.branches` | Sees Branch Alpha (`1`), Branch Beta (`0`) | `pos=1, neg=0` | **PASS** |
| **4.2** | `ReadOnly Alpha` | `SELECT` on `groups`, `customers`, `payments` | Sees `3` Alpha rows, `0` Beta rows | `pos=3, neg=0` | **PASS** |
| **4.3** | `ReadOnly Alpha` | `INSERT` on `public.customers` | Rejected with `SQLSTATE = '42501'` | `SQLSTATE=42501` | **PASS** |
| **4.4** | `ReadOnly Alpha` | `UPDATE` / `DELETE` on `public.customers` | Denied (`0` rows affected; data unchanged) | `0 rows affected` | **PASS** |
| **5.1** | `ReadOnly Unassigned` | `SELECT` on `public.branches` | Sees all `2` branches in business (audit mode) | `2 rows` | **PASS** |
| **5.2** | `ReadOnly Unassigned` | `SELECT` on `groups`, `customers`, `payments` | Sees all `6` operational rows across both branches | `6 rows` | **PASS** |
| **5.3** | `ReadOnly Unassigned` | `INSERT` / `UPDATE` on `public.payments` | `INSERT` rejected (`42501`); `UPDATE` affects `0` rows | `SQLSTATE=42501`, `UPDATE=0 rows` | **PASS** |
| **6.1** | `Admin` | `SELECT` on `public.branches` | Sees all `2` branches | `2 rows` | **PASS** |
| **6.2** | `Admin` | `SELECT` / `INSERT` / `UPDATE` / `DELETE` on `public.groups` | Sees `2` classes; inserts, updates, deletes `1` row across branches | `1 row` each | **PASS** |
| **6.3** | `Admin` | Transfer Student Alpha to Branch Beta + Class Beta | `1` row updated (`branch_id = v_branch_beta`, `assigned_group_id = v_group_beta`) | `1 row`, values verified | **PASS** |
| **6.4** | `Admin` | Transfer Student back to Branch Alpha with `assigned_group_id = NULL` | `1` row updated (`branch_id = v_branch_alpha`, `assigned_group_id IS NULL`) | `1 row`, values verified | **PASS** |
| **6.5** | `Admin` | Cross-branch student-class assignment (`v_branch_alpha` + `v_group_beta`) | Rejected by `trg_check_student_class_branch` (`SQLSTATE = 'P0001'`) | `SQLSTATE=P0001` (`Branch Mismatch: Student branch (...) does not match the assigned class branch (...)`) | **PASS** |
| **6.6** | `Admin` | `INSERT` with `branch_id = NULL` on `customers`, `groups`, `payments` | Rejected by `enforce_operational_branch_id` (`SQLSTATE = 'P0001'`) on all 3 tables | `SQLSTATE=P0001` on all 3 tables | **PASS** |
| **6.7** | `Admin` | Verify historical payment branch attribution after student transfer | `v_payment_alpha.branch_id` remains `v_branch_alpha` | Verified (`v_branch_alpha`) | **PASS** |
| **6.8** | `Admin` | Admin-authorized payment `branch_id` correction & restore | `1` row updated to `v_branch_beta` and restored to `v_branch_alpha` | `1 row` each | **PASS** |
| **6.9** | `Admin` | `UPDATE` `user_id` or `business_id` on `public.business_users` | Rejected by `trg_protect_business_users_immutability` (`SQLSTATE = 'P0001'`) | `SQLSTATE=P0001` (`Security violation: user_id and business_id are immutable on business_users`) | **PASS** |
| **6.10** | `Admin` | `UPDATE` `business_id` on `public.customers` | Rejected with `SQLSTATE = 'P0001'` | `SQLSTATE=P0001` (`Security violation: business_id is immutable for customers`) | **PASS** |
| **6.11** | `Admin` | `UPDATE` `business_id` on `public.groups` | Rejected with `SQLSTATE = 'P0001'` | `SQLSTATE=P0001` (`Security violation: business_id is immutable for groups`) | **PASS** |
| **6.12** | `Admin` | `UPDATE` `business_id` on `public.payments` | Rejected with `SQLSTATE = 'P0001'` | `SQLSTATE=P0001` (`Security violation: business_id is immutable for payments`) | **PASS** |
| **6.13** | `Admin` | `UPDATE` `branch_id` and `role` on `public.business_users` | Permitted (`1` row updated and restored) | `1 row` | **PASS** |
| **7.1** | `Creator` | `SELECT` / `INSERT` / `UPDATE` / `DELETE` on `public.branches` | Full branch lifecycle verified (`1` row created, updated, deleted) | `1 row` each | **PASS** |
| **7.2** | `Creator` | `SELECT` / `INSERT` / `UPDATE` / `DELETE` on `public.groups` | Full class lifecycle verified | `1 row` each | **PASS** |
| **7.3** | `Creator` | `INSERT` / `UPDATE` / `DELETE` on `customers` & `payments` | Full student & payment lifecycle verified | `1 row` each | **PASS** |
| **7.4** | `Creator` | Single-tenant business (`v_single_biz_id`) `INSERT` with `branch_id = NULL` | Permitted (`1` row inserted & deleted with `branch_id IS NULL`) | `1 row` | **PASS** |
| **7.5** | `Admin` / `Staff Alpha` | Cross-business class assignment (`7.5a`) & direct trigger role check (`7.5b`) | Both rejected with `SQLSTATE = 'P0001'` and exact error messages | `SQLSTATE=P0001` for both | **PASS** |
| **8.1** | `Admin` / `Staff Alpha` | **Scenario 1:** All branches active (`is_active = true`) | Normal branch isolation (`Alpha=3, Beta=0`) | Verified | **PASS** |
| **8.2** | `Admin` / `Staff Beta` | **Scenario 2:** One branch inactive (`Branch Beta is_active = false`) | Historical read preserved (`1` row), cross-branch hidden (`0`), writes to inactive Branch Beta blocked (`P0001` / `42501` / `0 rows`) | Verified | **PASS** |
| **8.3** | `Admin` | **Scenario 3:** All branches deactivated (`Alpha=false, Beta=false`) | Both branches updated to `is_active = false`; Admin retains audit read of `6` rows | Verified | **PASS** |
| **8.4** | `Staff Alpha` / `Staff Unassigned` | **Scenario 4:** Zero security downgrade when all branches are inactive | `Staff Alpha` sees `3` Alpha rows and `0` Beta rows; `Staff Unassigned` sees `0` rows | `Alpha=3, Beta=0, Unassigned=0` | **PASS** |
| **8.5** | `Admin` / `Staff Alpha` | **Scenario 5:** Mandatory `branch_id` & fail-safe write block when all branches inactive | `NULL branch_id` rejected (`P0001` on `customers`, `groups`, `payments`); writes to inactive branch rejected (`P0001` / `42501`) | Verified across all 3 tables | **PASS** |
| **8.6** | `Creator` | **Scenario 6:** Single-tenant business (`0` branches configured) full CRUD | `INSERT`, `SELECT`, `UPDATE`, `DELETE` with `branch_id = NULL` succeed across `groups`, `customers`, `payments` | Verified across all 3 tables | **PASS** |

---

### 5.2 Target Tenant Backfill, Rollback Safety Guards, Clean Rollback & Post-Rollback Suite (`9.1` – `9.9` — 10 / 10 Passed)

| Test ID | Verification Target | Expected Result | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- |
| **9.1** | Target Business (`Akademik Mega`) Backfill & Protected Tenant Isolation | `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`) has `Pauh Jaya` & `Kelisa Emas` created and existing records backfilled to `Pauh Jaya`; `MK Venture` (`f126001a-7ce1-4ed4-819b-a82ebf3f826d`) and `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`) have `0` branches and `0` non-null `branch_id` rows | `Backfill complete for Akademik Mega: 1 classes, 1 students, 1 payments assigned to Pauh Jaya`; protected tenants 100% untouched | **PASS** |
| **9.2** | Execute actual `supabase/07_multi_branch_rollback.sql` while secondary branch `'Kelisa Emas'` exists (0 records) | Script **ABORTS** with `SQLSTATE = 'P0001'` (`1 secondary branches, 0 students, 0 classes, 0 payments, 0 users`) | Aborted with exact `ERROR: Rollback Aborted: Multi-branch configuration or secondary branch data exists for business ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad (1 secondary branches, 0 students, 0 classes, 0 payments, 0 users)...` | **PASS** |
| **9.2b** | Secondary branch `'Kelisa Emas'` contains active data (`1` student, `1` class, `1` payment, `1` user) | Guard **ABORTS** with `SQLSTATE = 'P0001'` (`1 secondary branches, 1 students, 1 classes, 1 payments, 1 users`) | Aborted with exact `P0001` message reporting `(1 secondary branches, 1 students, 1 classes, 1 payments, 1 users)` | **PASS** |
| **9.3 / 9.4** | Execute actual `supabase/07_multi_branch_rollback.sql` after decommissioning `'Kelisa Emas'` while unassigned `Staff` (`branch_id IS NULL`) exists | Script **ABORTS** with `SQLSTATE = 'P0001'` (`0 students, 0 classes, 0 payments, 1 staff users with NULL branch_id`) | Aborted with exact `ERROR: Rollback Aborted: Target business ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad contains unassigned records (0 students, 0 classes, 0 payments, 1 staff users with NULL branch_id)...` | **PASS** |
| **Clean Rollback** | Execute `supabase/07_multi_branch_rollback.sql` **without** `biztrack.allow_forced_rollback` after legitimate decommissioning of `'Kelisa Emas'` and assigning `Staff` to `'Pauh Jaya'` | `Rollback safety checks passed successfully.` and `COMMIT` | Executed cleanly (`NOTICE: Rollback safety checks passed successfully.` -> `COMMIT`) | **PASS** |
| **9.5** | Post-Rollback Schema Verification | `public.branches` table dropped; `branch_id` columns dropped from `business_users`, `customers`, `groups`, `payments` | `0` tables, `0` `branch_id` columns remaining | **PASS** |
| **9.6** | Post-Rollback Functions, Triggers & Composite FKs | All 5 Migration 07 functions, 5 triggers, and 4 composite FKs removed | `funcs=0, trgs=0, fks=0` | **PASS** |
| **9.7** | Post-Rollback RLS Policy Restoration | Migration 06 `payments` policies (4), `customers`/`groups` broad policies (2), `business_users` view policy (1), and Migration 06 `storage.objects` DELETE policy restored; `0` leftover Migration 07 policies | All original policies restored; `0` leftover policies | **PASS** |
| **9.8** | Post-Rollback Data Integrity | Pre-existing records in `Akademik Mega`, `MK Venture`, and `PUSAT TUISYEN AKADEMIK MEGA` preserved (`3` groups, `3` customers, `3` payments, `invoice_path` intact) | All rows and `invoice_path` values 100% intact | **PASS** |
| **9.9** | Post-Rollback Task 1 Invoice PDF & Payments RLS Verification | Under `SET LOCAL ROLE authenticated`, `Staff` in `Akademik Mega` can `SELECT`/`INSERT`/`DELETE` payments and `SELECT`/`INSERT`/`DELETE` PDFs in `storage.objects`, while cross-business `MK Venture` data remains isolated (`0` rows) | Verified under `authenticated` role | **PASS** |

---

### 5.3 Verbatim Execution Output Excerpt (PostgreSQL 16.15 Isolated Run)

```text
=== [4/8] Executing Migration 07 (supabase/07_multi_branch.sql) ===
BEGIN
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch.sql:70: NOTICE:  Target business verified: Akademik Mega (ID: ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad)
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch.sql:395: NOTICE:  Backfill complete for Akademik Mega: 1 classes, 1 students, 1 payments assigned to Pauh Jaya.
COMMIT

=== [5/8] Executing Role-Based RLS Test Harness (supabase/07_multi_branch_test.sql - 63 Test Cases) ===
BEGIN
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_test.sql:1678: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_test.sql:1678: NOTICE:  TEST HARNESS COMPLETE: 63 / 63 TEST CASES VERIFIED UNDER authenticated ROLE
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_test.sql:1678: NOTICE:  ============================================================
DO
ROLLBACK

=== [6/8] Verifying Rollback Safety Guards against ACTUAL 07_multi_branch_rollback.sql ===
Verified: 07_multi_branch_rollback.sql aborted when secondary branch 'Kelisa Emas' existed:
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:123: ERROR:  Rollback Aborted: Multi-branch configuration or secondary branch data exists for business ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad (1 secondary branches, 0 students, 0 classes, 0 payments, 0 users). Rolling back will drop the branches table and all branch_id columns, permanently destroying multi-branch configuration and data segregation. To permanently destroy all branch configuration and force rollback, execute "SET biztrack.allow_forced_rollback = 'true';" within the database session before running this script.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/test_rollback_guards.sql:144: NOTICE:  Test 9.1 PASSED: Akademik Mega backfill verified; MK Venture & Legacy tenant 100% untouched.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/test_rollback_guards.sql:144: NOTICE:  Test 9.2 PASSED: Rollback safety guard rejected secondary branch configuration (Kelisa Emas).
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/test_rollback_guards.sql:144: NOTICE:  Test 9.2b PASSED: Rollback safety guard rejected active secondary branch data (1 student, 1 class, 1 payment, 1 user in Kelisa Emas).
Verified: 07_multi_branch_rollback.sql aborted when unassigned Staff existed:
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:123: ERROR:  Rollback Aborted: Target business ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad contains unassigned records (0 students, 0 classes, 0 payments, 1 staff users with NULL branch_id). Ensure all operational records are accounted for before rolling back, or execute "SET biztrack.allow_forced_rollback = 'true';" to proceed.

=== [7/8] Executing Clean Unforced Rollback (supabase/07_multi_branch_rollback.sql) ===
BEGIN
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:123: NOTICE:  Rollback safety checks passed successfully.
COMMIT

=== [8/8] Executing Post-Rollback Schema, Policy & Task 1 Verification ===
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  Test 9.5 PASSED: public.branches table and all 4 branch_id columns removed.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  Test 9.6 PASSED: All 5 functions, 5 triggers, and 4 composite FKs cleanly removed.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  Test 9.7 PASSED: All original Migration 06 policies restored; zero leftover Migration 07 policies.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  Test 9.8 PASSED: Existing customer, class, payment, and invoice_path data 100% intact.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  Test 9.9 PASSED: Post-rollback Task 1 Invoice PDF & Payments RLS verified.
psql:/mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/verify_post_rollback.sql:207: NOTICE:  ALL POST-ROLLBACK VERIFICATION CHECKS (9.1 - 9.9) PASSED
=== ALL ISOLATED EXECUTION SUITES COMPLETED SUCCESSFULLY ===
```

---

## 6. Final GO / NO-GO Recommendation

### Decision: **CONDITIONAL GO (Ready for Pre-Production / Operator-Authorized Production Cutover Gate)**

1. **Database Migration, RLS Policy & Rollback Readiness:** **GO (100% Execution-Verified in Isolated PostgreSQL 16.15)**
   - All **63** role-based RLS test cases (`1.1`–`8.6`) and all **10** backfill, rollback safety guard (`9.1`–`9.4`), clean unforced rollback, and post-rollback verification checks (`9.5`–`9.9`) have been executed and passed against a real PostgreSQL 16.15 database under `SET LOCAL ROLE authenticated` (`NOBYPASSRLS NOSUPERUSER`).
   - All Phase 1N/1O security requirements—including permanent multi-branch isolation when all branches are deactivated, `business_users` privilege-escalation blocking, historical payment branch attribution protection, and exact target-business backfill (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)—are verified.

2. **Mandatory Pre-Cutover Operator Gate Before Running `07_multi_branch.sql` on Production:**
   - **Step 1 (Read-Only Inventory):** Run [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql) against Supabase Production (`vzbazjzxonbkfpjljjdq`) and confirm Section 3 (`LEGACY / UNKNOWN PERMISSIVE POLICY CONFLICT DETECTOR`) returns zero unexpected permissive policies on `branches`, `business_users`, `customers`, `groups`, `payments`, and `storage.objects`.
   - **Step 2 (Post-Migration HTTP Storage Smoke Check):** After authorized Production migration, verify a live PDF upload, signed URL preview (`createSignedUrl`), and invoice removal via the Supabase Storage HTTP API to complement the SQL-level `storage.objects` RLS verification.
