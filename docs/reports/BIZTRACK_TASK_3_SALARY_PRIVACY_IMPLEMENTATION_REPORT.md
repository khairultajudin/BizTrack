# BIZTRACK TASK 3 — PHASE 2.2: FINAL HISTORICAL DATA & ROLLBACK AUDIT REPORT

**Date:** November 13, 2026  
**Project:** BizTrack (`https://biz-track-eight.vercel.app/`)  
**Repository:** `https://github.com/khairultajudin/BizTrack.git` (`main` branch)  
**Production Supabase Project:** `vzbazjzxonbkfpjljjdq` (**UNTOUCHED — Zero Production SQL Executed**)  
**Target Business:** `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)  
**Authorized Individual Salary Viewer:** Puan Hana / `NORHANA ABDUL RANI` (`akademikmega.admin@gmail.com` | Auth UID: `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)  
**Restricted Branch Staff Accounts:**
- Pauh Jaya Staff (`akademikmega.pauhjaya@gmail.com` | UID: `1d602572-2048-4526-bac0-05839ac06471` | Branch: `9420a109-4a28-47f3-93ff-f4be08012719`)
- Kelisa Emas Staff (`akademikmega.kelisaemas@gmail.com` | UID: `2877f207-c3ff-4339-ad4e-823a3bd24e5f` | Branch: `e4f61aac-9629-4be7-ae7e-8d9b462233a4`)
**Protected Workspace (DO NOT MODIFY):** `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)

---

## 1. Historical Payroll Backfill Audit (Issue 1)

### 1.1 Pre-Migration 08 Schema & Provenance Findings
An exhaustive inspection of the pre-Migration 08 schema (`supabase/03_master_schema_fix.sql` through `supabase/07_multi_branch.sql`) and application source code established the following data-provenance facts:

1. **`public.staff_payments` has no pre-existing branch or class foreign key:**
   - Pre-Migration 08 columns on `public.staff_payments`: `id, business_id, staff_id, amount, month, year, status, date, notes, deleted_at, created_at`.
   - Neither `branch_id` nor `group_id` existed on `public.staff_payments`.
2. **`public.staff` has no pre-existing branch foreign key:**
   - Pre-Migration 08 columns on `public.staff`: `id, business_id, name, role, email, phone, salary_amount, salary_type, joined_date, status, deleted_at, created_at`.
3. **`public.groups.teacher_id` is mutable current state without an assignment history table:**
   - `public.groups` stores only the current `teacher_id` (`UUID REFERENCES public.staff(id)`) and `branch_id` (`UUID REFERENCES public.branches(id)`).
   - There is no `teacher_branch_history` or `group_teacher_history` table in migrations `03`–`07`, and `public.activity_logs` has no database triggers or frontend writes recording class/teacher reassignments.
4. **Why deriving `staff_payments.branch_id` from `staff.branch_id` or `groups.teacher_id` is historically unsound:**
   - If a teacher taught at Pauh Jaya in October 2026 (with the October class subsequently soft-deleted or reassigned) and transferred to Kelisa Emas in November 2026, their current active class is in Kelisa Emas.
   - Auto-backfilling `staff_payments.branch_id` from `staff.branch_id` (or current `groups.teacher_id`) would silently misallocate their October 2026 Pauh Jaya salary payment to Kelisa Emas.
   - Even when a teacher currently has active classes in only one branch and zero inactive classes elsewhere, `groups.teacher_id` is mutable without an audit trail and **cannot** prove historical branch ownership at the payment date.

### 1.2 Correction Implemented in `supabase/08_salary_privacy.sql`
1. **Zero Unproven Historical Payment Backfill:**
   - Removed the automatic `UPDATE public.staff_payments SET branch_id = ...` backfill from `supabase/08_salary_privacy.sql`.
   - All pre-Migration 08 `public.staff_payments` rows remain `branch_id IS NULL` (`Unmapped Payroll`) until explicitly verified and assigned to a branch by Puan Hana via `public.assign_staff_payment_branch(p_business_id, p_payment_id, p_branch_id)`.
   - All **new** post-Migration 08 `INSERT` operations on `public.staff_payments` in multi-branch businesses strictly require a valid `branch_id` (enforced by `trg_enforce_staff_payment_branch`).
2. **Conservative `staff.branch_id` Default Assignment (For Future Operations Only):**
   - `public.staff.branch_id` (used only as the teacher's current default branch for future class/payment defaults) is populated **only** when a teacher in `978d2b0c-6a2b-4c28-9000-71dc23f96781` has active classes in strictly 1 active branch (`active_branch_count = 1`), zero classes (including inactive/soft-deleted classes) in any other branch (`all_branch_count = 1`), and zero historical `staff_payments` predating the branch creation date or earliest active class date (`sp.date < b.created_at::date OR sp.date < tch.earliest_active_class_date`).
   - Any teacher who transferred branches before migration (`all_branch_count > 1` or pre-transfer payment dates) is left with `staff.branch_id IS NULL` until Puan Hana sets their current branch.
3. **Diagnostic & Reconciliation RPC (`public.get_historical_payroll_audit`):**
   - Inspects every `public.staff_payments` row for `p_business_id` and classifies its historical provenance into one of five statuses:
     - `EXPLICITLY_MAPPED`: `sp.branch_id IS NOT NULL` (recorded post-Migration 08 or explicitly reconciled by Puan Hana).
     - `AMBIGUOUS_PRE_MIGRATION_TRANSFER`: `sp.branch_id IS NULL` and the teacher has active/inactive classes across multiple branches (`all_branch_count > 1` with `active_branch_count = 1`) or the payment date predates the teacher's current branch/class creation (`sp.date < current_branch_created_at OR sp.date < earliest_active_class_date`). Sets `transferred_before_migration = TRUE` and `potential_wrong_current_branch_assignment = TRUE`.
     - `AMBIGUOUS_MULTI_BRANCH`: `sp.branch_id IS NULL` and the teacher currently teaches active classes in both Pauh Jaya and Kelisa Emas (`active_branch_count > 1`).
     - `UNPROVEN_CURRENT_CLASS_INFERENCE`: `sp.branch_id IS NULL` and the teacher currently has active classes in 1 branch, but because `groups.teacher_id` is mutable without an assignment history table, historical branch ownership at the payment date is unproven (`candidate_current_branch_id` is shown as a suggestion for Puan Hana, never auto-applied).
     - `UNESTABLISHED_NO_CLASS_LINK`: `sp.branch_id IS NULL` and the teacher has zero class records in `public.groups` (`all_branch_count = 0`).

### 1.3 Five-Metric Historical Payroll Reconciliation Report
- **Live Production (`vzbazjzxonbkfpjljjdq`) Status:** Under the strict **No Production SQL** rule of Task 3, live Production `public.staff` and `public.staff_payments` rows have not been queried during Task 3 (earlier Task 2 read-only audits confirmed `4` classes, `3` students, and `0` student payments in `978d2b0c-6a2b-4c28-9000-71dc23f96781`, and we never fabricate or guess live `staff_payments` counts). Immediately after Migration 08 runs in Production, calling `SELECT * FROM public.get_historical_payroll_audit('978d2b0c-6a2b-4c28-9000-71dc23f96781')` and `SELECT * FROM public.get_payroll_reconciliation_summary('978d2b0c-6a2b-4c28-9000-71dc23f96781')` returns the exact live metrics.
- **Target-Business Dataset in Disposable PostgreSQL 16.15 (`biztrack_test`):** Seeded with all 4 historical archetypes (`Cikgu Single PJ` RM 2,200; `Cikgu Transferred PJ-to-KE` RM 1,600 paid Oct 15 before Nov 1 transfer; `Cikgu Multi Branch` RM 1,500; `Cikgu No Class` RM 1,400):

| Metric | Column in `get_historical_payroll_audit` | Before Reconciliation (Post-Migration 08) | After Puan Hana Reconciles 2 Verified Pauh Jaya Payments | Notes |
|---|---|---|---|---|
| **1. Total historical payment records** | `total_historical_payments` | **4** (`RM 6,700.00`) | **4** (`RM 6,700.00`) | All pre-Migration 08 `staff_payments` rows preserved (`0` deleted) |
| **2. Records confidently mapped to a branch** | `confidently_mapped_payments` | **0** (`RM 0.00`) | **2** (`RM 3,800.00`) | `0` auto-mapped by migration; `2` mapped only after explicit Puan Hana reconciliation |
| **3. Records remaining unmapped** | `unmapped_payments` | **4** (`RM 6,700.00`) | **2** (`RM 2,900.00`) | Held in `Unmapped Payroll` (`branch_id IS NULL`); never silently allocated to a branch |
| **4. Records with potentially ambiguous historical ownership** | `ambiguous_ownership_payments` | **3** (`RM 5,300.00`) | **1** (`RM 1,500.00`) | Includes `AMBIGUOUS_PRE_MIGRATION_TRANSFER` (`1`), `AMBIGUOUS_MULTI_BRANCH` (`1`), and `UNPROVEN_CURRENT_CLASS_INFERENCE` (`1`) |
| **5. Records whose historical branch cannot be established** | `unestablished_branch_payments` | **1** (`RM 1,400.00`) | **1** (`RM 1,400.00`) | `UNESTABLISHED_NO_CLASS_LINK` (`Cikgu No Class`, `0` class assignments in `public.groups`) |

---

## 2. Consolidated vs Branch Reconciliation Table (Issue 2)

### 2.1 Explicit Reconciliation Rule
Across all SQL RPCs (`get_staff_expenses_summary`, `get_payroll_reconciliation_summary`) and UI views (`Dashboard.tsx`, `Reports.tsx`, `Teachers.tsx`), the explicit reconciliation equation is enforced:

$$\text{Consolidated Payroll} = \text{Pauh Jaya Payroll} + \text{Kelisa Emas Payroll} + \text{Unmapped Payroll}$$

- **Consolidated View (`p_branch_id IS NULL`, authorized business-wide view):** Sums all non-deleted `public.staff_payments` for the business/period, including `branch_id IS NULL` (`Unmapped Payroll`).
- **Pauh Jaya View (`p_branch_id = '9420a109-4a28-47f3-93ff-f4be08012719'`):** Sums only `public.staff_payments` where `branch_id = '9420a109-4a28-47f3-93ff-f4be08012719'`.
- **Kelisa Emas View (`p_branch_id = 'e4f61aac-9629-4be7-ae7e-8d9b462233a4'`):** Sums only `public.staff_payments` where `branch_id = 'e4f61aac-9629-4be7-ae7e-8d9b462233a4'`.
- **Unmapped Payroll (`branch_id IS NULL`):** Reported explicitly via `get_payroll_reconciliation_summary` (`unmapped_payroll`, `unmapped_payment_count`, `reconciles_exactly`). Whenever `unmapped_payroll > 0`, `Dashboard.tsx`, `Reports.tsx`, and `Teachers.tsx` display an explicit amber reconciliation warning banner to Puan Hana showing the exact breakdown so the UI never implies that branch totals equal the consolidated total until `unmapped_payroll = 0`.

### 2.2 Quantified Reconciliation Table (Target Business `978d2b0c-6a2b-4c28-9000-71dc23f96781` Dataset)

| Stage / Period | Consolidated Payroll (`p_branch_id = NULL`) | Pauh Jaya Payroll (`9420a109...`) | Kelisa Emas Payroll (`e4f61aac...`) | Unmapped Payroll (`branch_id IS NULL`) | Unmapped Count | `reconciles_exactly` (`PJ + KE == Consolidated`) | Equation Check (`PJ + KE + Unmapped == Consolidated`) |
|---|---:|---:|---:|---:|---:|:---:|:---:|
| **Stage A: Immediately Post-Migration 08 (Pre-Migration Historical Payments Only)** | `RM 6,700.00` | `RM 0.00` | `RM 0.00` | `RM 6,700.00` | `4` | `FALSE` | `0 + 0 + 6,700 = 6,700` (**EXACT**) |
| **Stage B: Partial Historical Reconciliation (`Cikgu Single PJ` RM 2,200 + `Cikgu Transferred PJ-to-KE` Oct Payment RM 1,600 assigned to Pauh Jaya)** | `RM 6,700.00` | `RM 3,800.00` | `RM 0.00` | `RM 2,900.00` | `2` | `FALSE` | `3,800 + 0 + 2,900 = 6,700` (**EXACT**) |
| **Stage C: Full Historical Reconciliation (`Cikgu Multi Branch` RM 1,500 -> Kelisa Emas; `Cikgu No Class` RM 1,400 -> Pauh Jaya)** | `RM 6,700.00` | `RM 5,200.00` | `RM 1,500.00` | `RM 0.00` | `0` | `TRUE` | `5,200 + 1,500 + 0 = 6,700` (**EXACT**) |
| **Stage D: Post-Migration November 2026 Operations (Including Teacher with No Active Class & Soft-Deleted Teacher)** | `RM 5,500.00` | `RM 2,200.00` | `RM 3,300.00` | `RM 0.00` | `0` | `TRUE` | `2,200 + 3,300 + 0 = 5,500` (**EXACT**) |

---

## 3. Rollback Restoration Comparison Table (Issue 3)

### 3.1 Catalog Snapshot Methodology
Before applying `supabase/08_salary_privacy.sql` in `biztrack_test` (PostgreSQL 16.15), `run_migration_08_suite.sh` captured a baseline snapshot of the pre-Migration 08 state (`03_master_schema_fix.sql`..`07_multi_branch.sql`) in schema `audit_snapshot`:
- `audit_snapshot.pre_policies` (`pg_policies` on `staff`, `staff_payments`, `expenses`)
- `audit_snapshot.pre_relacl` (`pg_class.relacl` on `staff`, `staff_payments`, `expenses`)
- `audit_snapshot.pre_attacl` (`pg_attribute.attacl` on all columns of `staff`, `staff_payments`, `expenses`)
- `audit_snapshot.pre_table_privs` (`information_schema.role_table_grants` for `authenticated` and `anon`)
- `audit_snapshot.pre_procs` (`pg_proc` functions in `public`)
- `audit_snapshot.pre_triggers` (`pg_trigger` triggers on `staff`, `staff_payments`, `expenses`)

After applying `supabase/08_salary_privacy.sql`, running the full test suite, and executing `supabase/08_salary_privacy_rollback.sql`, the post-rollback catalog was compared programmatically against `audit_snapshot`.

### 3.2 Pre-Migration 08 vs Post-Rollback Comparison Table

| Database Object / Metadata | Pre-Migration 08 State (`03`..`07` Snapshot) | During Migration 08 (`08_salary_privacy.sql`) | Post-Rollback State (`08_salary_privacy_rollback.sql`) | Comparison Result & Security Assessment |
|---|---|---|---|---|
| **RLS Enabled (`relrowsecurity`) on `staff`, `staff_payments`, `expenses`** | `TRUE` on all 3 tables | `TRUE` on all 3 tables | `TRUE` on all 3 tables | **100% Identical** |
| **RLS Policies on `public.staff` (`pg_policies`)** | `"Manage business staff"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | `"View business staff directory"` (`FOR SELECT`) + `"Authorized salary admin full staff access"` (`FOR ALL`) | `"Manage business staff"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | **100% Identical (`0` policy diffs)** |
| **RLS Policies on `public.staff_payments` (`pg_policies`)** | `"Manage staff payments"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | `"Authorized salary admin full staff_payments access"` (`FOR ALL USING/WITH CHECK (public.is_salary_authorized(business_id))`) | `"Manage staff payments"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | **100% Identical (`0` policy diffs)** |
| **RLS Policies on `public.expenses` (`pg_policies`)** | `"Manage business expenses"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | `"View business expenses"` + `"Insert business expenses"` + `"Update business expenses"` + `"Delete business expenses"` (branch-isolated) | `"Manage business expenses"` (`FOR ALL USING (business_id IN (SELECT get_user_business_ids()))`) | **100% Identical (`0` policy diffs)** |
| **Column-Level ACLs (`pg_attribute.attacl`) on `staff`, `staff_payments`, `expenses`** | `NULL` on all columns (`0` column ACLs) | `SELECT` granted on 9 non-sensitive columns of `public.staff` to `authenticated` | `NULL` on all columns (`0` column ACLs; explicitly revoked in rollback) | **100% Identical (`0` column ACL diffs)** |
| **Table DML Privileges (`SELECT, INSERT, UPDATE, DELETE`) for `authenticated`** | `SELECT, INSERT, UPDATE, DELETE` (`arwd`) on `staff`, `staff_payments`, `expenses` | `staff`: column-level `SELECT` only; `staff_payments` & `expenses`: `SELECT, INSERT, UPDATE, DELETE` (`arwd`) | `SELECT, INSERT, UPDATE, DELETE` (`arwd`) on `staff`, `staff_payments`, `expenses` | **100% Identical DML privileges (`0` missing DML grants)** |
| **Non-DML Table Privileges (`TRUNCATE, REFERENCES, TRIGGER` = `Dxt`) & `anon` Grants** | Default table creation granted `arwdDxt` to `authenticated` and `anon` | Revoked (`REVOKE ALL FROM PUBLIC, anon, authenticated`) | Intentionally NOT re-granted (`authenticated=arwd/postgres`; `anon` has `0` grants) | **Intentional Hardening Difference:** Prevents rollback from ever granting broader privileges (`TRUNCATE, REFERENCES, TRIGGER` or `anon` table access) than required by the application |
| **Functions in `public` (`pg_proc`)** | `get_user_business_ids()`, `update_updated_at_column()` | Adds 12 Migration 08 functions (`is_salary_authorized`, `get_staff_expenses_summary`, `get_payroll_reconciliation_summary`, `get_historical_payroll_audit`, `assign_staff_payment_branch`, etc.) | All 12 Migration 08 functions dropped; only `get_user_business_ids()` and `update_updated_at_column()` remain | **100% Identical (`0` function diffs)** |
| **Triggers on `staff`, `staff_payments`, `expenses` (`pg_trigger`)** | `0` custom triggers | `trg_enforce_staff_payment_branch` on `staff_payments`; `trg_enforce_expense_branch` on `expenses` | Both triggers dropped (`0` custom triggers remain) | **100% Identical (`0` trigger diffs)** |
| **Added `branch_id` Columns on `staff`, `staff_payments`, `expenses`** | Not present | Added (`UUID` + composite FK to `branches(id, business_id)`) | Composite FKs & indexes dropped; nullable `branch_id` columns **preserved by default** (`SET LOCAL biztrack.drop_migration_08_columns = 'true'` drops them identically) | **Data-Safe Default + Exact Schema Option Verified:** Both default preservation mode and `drop_migration_08_columns = 'true'` mode verified in `run_migration_08_suite.sh` |
| **Live Production (`vzbazjzxonbkfpjljjdq`) Pre-Migration Snapshot Verification** | Captured in local `biztrack_test` from migrations `03`..`07` | N/A (Production untouched) | Verified against local `biztrack_test` snapshot | **Pending Live Production Snapshot:** Cannot be labeled "fully verified" for Production until a read-only catalog snapshot of `pg_policies`, `relacl`, and `attacl` on `staff`, `staff_payments`, and `expenses` is captured from `vzbazjzxonbkfpjljjdq` immediately before Production migration execution |

---

## 4. SQL & Code Changes Made

| File | Summary of Changes in Phase 2.2 |
|---|---|
| [08_salary_privacy.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy.sql) | Removed unproven automatic `staff_payments.branch_id` backfill so historical payments remain `branch_id IS NULL` (`Unmapped Payroll`) until explicitly reconciled by Puan Hana; restricted `staff.branch_id` default auto-assignment to teachers with strictly 1 active branch, 0 historical classes in other branches, and 0 payments predating branch/class creation; updated Section 4 safety check to compare `v_non_target_before` vs `v_non_target_after` (supporting legitimate non-target multi-branch businesses while guaranteeing 0 non-target mutations and 0 changes to protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`); revoked `ALL` on `staff_payments` and `expenses` from `PUBLIC, anon, authenticated` before granting `SELECT, INSERT, UPDATE, DELETE` to `authenticated`; tightened `enforce_staff_payment_branch()` so any `branch_id` change on `UPDATE` requires `is_salary_authorized`; added `get_payroll_reconciliation_summary`, `get_historical_payroll_audit`, and `assign_staff_payment_branch`. |
| [08_salary_privacy_rollback.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_rollback.sql) | Added `DROP FUNCTION` for `assign_staff_payment_branch`, `get_historical_payroll_audit`, and `get_payroll_reconciliation_summary`; added explicit `REVOKE ALL ON public.staff_payments` and `REVOKE ALL ON public.expenses` from `PUBLIC, anon, authenticated` before granting `SELECT, INSERT, UPDATE, DELETE` (`arwd`) to `authenticated`. |
| [08_salary_privacy_test.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_test.sql) | Expanded the automated PostgreSQL test suite to test pre-migration teacher branch transfers (`Cikgu Transferred PJ-to-KE`), ambiguous multi-branch teachers (`Cikgu Multi Branch`), teachers with no class links (`Cikgu No Class`), `get_historical_payroll_audit` 5-metric verification, `get_payroll_reconciliation_summary` equation checks before and after `assign_staff_payment_branch`, Staff/Creator access rejection on reconciliation RPCs, and non-target multi-branch business coexistence. |
| [Dashboard.tsx](file:///c:/Users/user/BizTrack/src/pages/Dashboard.tsx) | Queries `get_payroll_reconciliation_summary` for Puan Hana (`isSalaryAuthorized`) and renders an explicit amber reconciliation banner whenever `unmapped_payroll > 0`, displaying `Consolidated Payroll = Pauh Jaya + Kelisa Emas + Unmapped Payroll`. |
| [Reports.tsx](file:///c:/Users/user/BizTrack/src/pages/Reports.tsx) | Queries `get_payroll_reconciliation_summary` for Puan Hana (`isSalaryAuthorized`) and renders an explicit reconciliation warning banner whenever `unmapped_payroll > 0` for the selected period. |
| [Teachers.tsx](file:///c:/Users/user/BizTrack/src/pages/Teachers.tsx) | Queries `get_historical_payroll_audit` and `get_payroll_reconciliation_summary` for Puan Hana, displays the consolidated vs. branch reconciliation equation banner, and provides an interactive Historical Payroll Reconciliation panel listing all unmapped payments (`branch_id IS NULL`) with their provenance classification badge and one-click branch assignment (`assign_staff_payment_branch`). |
| [salary_privacy.test.tsx](file:///c:/Users/user/BizTrack/tests/salary_privacy.test.tsx) | Added unit/integration tests for unmapped historical payments (`branchId: null`), the explicit reconciliation equation `Consolidated = Pauh Jaya + Kelisa Emas + Unmapped`, access control on `getPayrollReconciliationSummary` and `assignStaffPaymentBranch`, and static source/SQL verification for Phase 2.2. |

---

## 5. Test Execution Results

1. **Disposable PostgreSQL 16.15 End-to-End Suite (`run_migration_08_suite.sh` + `supabase/08_salary_privacy_test.sql`):**
   - **Command:** `wsl -d Ubuntu-24.04 -u postgres -- bash /mnt/c/Users/user/.gemini/antigravity/brain/cdf63e99-2192-497d-a052-5a41bd39a5d5/scratch/run_migration_08_suite.sh`
   - **Result:** **PASSED (Exit Code 0)** across all 9 stages:
     - `[1/9]` Baseline schema `03`..`07` + Supabase `auth` mock loaded.
     - `[2/9]` Pre-Migration 08 catalog snapshot (`audit_snapshot`) captured.
     - `[3/9]` Multi-tenant seed data loaded (including `PUSAT TUISYEN AKADEMIK MEGA` with 4 historical payment archetypes, protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, and non-target multi-branch business `MK Venture`).
     - `[4/9]` `supabase/08_salary_privacy.sql` applied cleanly (verified `0` non-target mutations, `0` single-tenant branch assignments, `0` changes to protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, `0` unproven historical payment backfills).
     - `[5/9]` `supabase/08_salary_privacy_test.sql` passed all role simulations under `SET LOCAL ROLE authenticated` (`rolsuper = false`, `rolbypassrls = false`): Puan Hana full access + reconciliation workflow, Pauh Jaya Staff & Kelisa Emas Staff strict isolation, Non-Hana Creator fail-closed denial, Unassigned Staff denial, Outsider denial, and permanent historical branch payroll invariants.
     - `[6/9]` `supabase/08_salary_privacy_rollback.sql` (default data-safe mode) verified against `audit_snapshot`: `0` policy diffs, `0` column ACL diffs, `0` function diffs, `0` trigger diffs, `0` missing DML grants, `0` broader grants, and 100% historical payment preservation.
     - `[7/9]` Re-application idempotency of `08_salary_privacy.sql` + `08_salary_privacy_test.sql` passed.
     - `[8/9]` Exact schema rollback mode (`SET LOCAL biztrack.drop_migration_08_columns = 'true'`) verified `0` remaining `branch_id` columns on `staff`, `staff_payments`, and `expenses`.
     - `[9/9]` Final re-application of `08_salary_privacy.sql` + `08_salary_privacy_test.sql` passed.
2. **Frontend & Payroll Allocation Model Test Suite (`npx tsx tests/salary_privacy.test.tsx`):**
   - **Result:** **46 PASSED, 0 FAILED (Exit Code 0)**.
3. **Linter & TypeScript Production Build (`npm run lint` & `npm run build`):**
   - **Result:** `0` lint errors and clean production bundle build (`tsc -b && vite build` succeeded with Exit Code 0).

---

## 6. Remaining Risks

1. **Historical Unmapped Payments Require Puan Hana's Confirmation:**
   - Any pre-Migration 08 rows in `public.staff_payments` will initially have `branch_id IS NULL` (`Unmapped Payroll`) and will be included in Puan Hana's Consolidated (`All Branches`) payroll total while excluded from Pauh Jaya and Kelisa Emas branch totals until Puan Hana assigns each historical payment to its verified branch in the **Teachers -> Unmapped Historical Payroll Reconciliation** panel.
   - This is intentional: it prevents silent historical misallocation and surfaces an explicit reconciliation banner on `Dashboard.tsx`, `Reports.tsx`, and `Teachers.tsx` until `Unmapped Payroll = RM 0.00`.
2. **Pre-Migration `public.expenses` Rows:**
   - Any pre-Migration 08 general `public.expenses` rows with `branch_id IS NULL` remain visible to Puan Hana in Consolidated (`All Branches`) view and are hidden from Branch Staff until assigned a `branch_id`. All new expenses created in multi-branch workspaces require a valid `branch_id`.
3. **Live Production Pre-Migration Catalog Snapshot Pending Approval:**
   - While rollback restoration is proven against the local pre-Migration 08 catalog snapshot (`03`..`07`), live Production (`vzbazjzxonbkfpjljjdq`) has not been queried during Task 3 due to the strict no-Production-SQL constraint. Immediately before executing `08_salary_privacy.sql` in Production, we must capture a read-only snapshot of `pg_policies`, `pg_class.relacl`, and `pg_attribute.attacl` on `public.staff`, `public.staff_payments`, and `public.expenses` in `vzbazjzxonbkfpjljjdq` so the rollback script is 100% verified against live Production metadata.

---

## 7. Production Approval Request

No Production SQL has been executed, no Git commit or push has been performed, and no deployment has been triggered.

To proceed to Production deployment, please confirm approval for the following sequential steps:
1. **Capture Pre-Migration Production Snapshot (Read-Only):** Query `pg_policies`, `relacl`, `attacl`, and current `staff` / `staff_payments` counts on Production (`vzbazjzxonbkfpjljjdq`) to archive the exact pre-migration Production baseline.
2. **Execute Migration 08 in Production:** Apply `supabase/08_salary_privacy.sql` to `vzbazjzxonbkfpjljjdq` and run `get_historical_payroll_audit('978d2b0c-6a2b-4c28-9000-71dc23f96781')` and `get_payroll_reconciliation_summary('978d2b0c-6a2b-4c28-9000-71dc23f96781')` to verify post-migration state.
3. **Commit, Push & Deploy Frontend:** Commit the verified Task 3 changes to `main`, push to GitHub (`https://github.com/khairultajudin/BizTrack.git`), and deploy to Vercel (`https://biz-track-eight.vercel.app/`).
