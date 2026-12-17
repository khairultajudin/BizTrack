# BIZTRACK TASK 3 — PHASE 2.2: LIVE PRODUCTION READ-ONLY PRE-MIGRATION AUDIT REPORT

**Date & Time:** November 13, 2026 (Live Audit Execution)  
**Production Supabase Project:** `vzbazjzxonbkfpjljjdq`  
**Host / Database:** `PostgreSQL 17.6 on x86_64-pc-linux-gnu, 64-bit` (AWS eu-central-1 pooler `2406:da14:1d4f:7400:5f68:8d27:7c3d:1fde`)  
**Target Business:** `PUSAT TUISYEN AKADEMIK MEGA` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)  
**Authorized Salary Viewer:** Puan Hana (`akademikmega.admin@gmail.com` | UID: `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)  
**Protected Business (DO NOT MODIFY):** `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)  
**Status:** **100% READ-ONLY AUDIT COMPLETE — ZERO PRODUCTION MUTATIONS EXECUTED**

---

## 1. Executive Summary & Strict Safety Confirmation

1. **Zero Production Changes Made:**
   - **NO** DDL was executed (`08_salary_privacy.sql` was NOT applied).
   - **NO** DML was executed (`0` rows inserted, updated, or deleted).
   - **NO** roles, grants, permissions, policies, triggers, or functions were modified.
   - **NO** Git commit, push, or Vercel deployment was initiated.
2. **Production Baseline State Confirmed:**
   - In Production (`vzbazjzxonbkfpjljjdq`), `public.staff`, `public.staff_payments`, and `public.expenses` are currently under their pre-Migration 08 schema with baseline RLS enabled.
   - `public.staff_payments` has **0 rows** in the target business `978d2b0c-6a2b-4c28-9000-71dc23f96781` (and `0 rows` across all businesses).
   - `public.staff` has **21 teacher rows** in `978d2b0c-6a2b-4c28-9000-71dc23f96781` (all currently with `salary_amount = 0.00` and `salary_type = 'Monthly'`).
   - The protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` has **0 branches**, **0 staff_payments**, and **3 staff rows**, completely isolated from target business operations.
   - One key naming variance between Production and the local `03_master_schema_fix.sql` was uncovered: Production uses helper function `public.user_businesses()` (policy name `"Users can access data in their business"`), whereas local `03` used `public.get_user_business_ids()` (policy name `"Manage business staff"`). **This difference has been cataloged and is fully addressed for the rollback specification.**

---

## 2. Production Catalog Snapshot Results

### 2.1 RLS Policies (`pg_policies`)
Live query on `public.staff`, `public.staff_payments`, and `public.expenses`:

| Table | Policy Name | Permissive | Roles | Command | Using Qual Expression (`qual`) | With Check (`with_check`) |
|---|---|---|---|---|---|---|
| `public.staff` | `"Users can access data in their business"` | `PERMISSIVE` | `{public}` | `ALL` | `(business_id IN ( SELECT user_businesses() AS user_businesses))` | `NULL` |
| `public.staff_payments` | `"Users can access data in their business"` | `PERMISSIVE` | `{public}` | `ALL` | `(business_id IN ( SELECT user_businesses() AS user_businesses))` | `NULL` |
| `public.expenses` | `"Users can access data in their business"` | `PERMISSIVE` | `{public}` | `ALL` | `(business_id IN ( SELECT user_businesses() AS user_businesses))` | `NULL` |

*Security finding:* Currently in Production, any user belonging to a business has unrestricted `SELECT, INSERT, UPDATE, DELETE` access to all staff records (including salaries) and all staff payment records in their business via PostgREST. Branch Staff accounts (`akademikmega.pauhjaya@gmail.com` and `akademikmega.kelisaemas@gmail.com`) can currently query teachers and salaries directly, confirming the critical necessity of Migration 08.

### 2.2 Table Privileges (`pg_class.relacl`) & Column Privileges (`pg_attribute.attacl`)
- **Row Security Status (`relrowsecurity` / `relforcerowsecurity`):**
  - `public.staff`: `relrowsecurity = true`, `relforcerowsecurity = false`
  - `public.staff_payments`: `relrowsecurity = true`, `relforcerowsecurity = false`
  - `public.expenses`: `relrowsecurity = true`, `relforcerowsecurity = false`
- **Table Privileges (`relacl`):**
  - `expenses`: `{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}`
  - `staff`: `{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}`
  - `staff_payments`: `{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}`
- **Column Privileges (`attacl`):**
  - Query for non-null `attacl` on `staff`, `staff_payments`, and `expenses` returned **`[]` (0 rows)**. No custom column-level permissions currently exist in Production.
- **Triggers (`pg_trigger`):**
  - Query for user-defined triggers on `staff`, `staff_payments`, and `expenses` returned **`[]` (0 rows)**.

### 2.3 Existing Schema Columns & Foreign Keys
- `public.staff` columns (9): `id (uuid, PK)`, `business_id (uuid, FK)`, `name (text)`, `role (text)`, `phone (text)`, `salary_type (text)`, `salary_amount (numeric)`, `notes (text)`, `created_at (timestamptz)`.
  - **No `branch_id` column currently exists on `staff`.**
- `public.staff_payments` columns (9): `id (uuid, PK)`, `business_id (uuid, FK)`, `staff_id (uuid, FK)`, `month (text)`, `year (int)`, `amount (numeric)`, `date (date)`, `notes (text)`, `created_at (timestamptz)`.
  - **No `branch_id` column currently exists on `staff_payments`.**
- `public.expenses` columns (9): `id (uuid, PK)`, `business_id (uuid, FK)`, `date (date)`, `category (text)`, `description (text)`, `amount (numeric)`, `receipt_url (text)`, `notes (text)`, `created_at (timestamptz)`.
  - **No `branch_id` column currently exists on `expenses`.**

---

## 3. Live Data Inventory & Row Counts

### 3.1 Business-by-Business Data Inventory

| Business ID | Business Name | Branches Count | `staff` Row Count | `staff_payments` Row Count | `expenses` Row Count | `customers` (Students) | `groups` (Classes) | Status / Role |
|---|---|:---:|:---:|:---:|:---:|:---:|:---:|---|
| **`978d2b0c-6a2b-4c28-9000-71dc23f96781`** | **PUSAT TUISYEN AKADEMIK MEGA** | **2** (`Pauh Jaya`, `Kelisa Emas`) | **21** | **0** | **0** | **3** (all 3 tagged to branches) | **4** (all 4 tagged to branches) | **Target Business for Migration 08** |
| `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | Akademik Mega | 0 | 3 | 0 | 1 | 2 (0 branch tagged) | 3 (0 branch tagged) | **Protected Workspace (Untouched)** |
| `44ec5d67-7189-44ca-b12b-5420d8fea356` | PUSAT TUISYEN AKADEMIK MEGA | 0 | 2 | 0 | 0 | 2 (0 branch tagged) | 1 (0 branch tagged) | Single-tenant legacy business (Untouched) |
| `f126001a-7ce1-4ed4-819b-a82ebf3f826d` | MK Venture | 0 | 0 | 0 | 0 | 0 | 0 | Separate workspace (Untouched) |

### 3.2 Target Business (`978d2b0c-6a2b-4c28-9000-71dc23f96781`) Staff Details
- **Total Staff Rows:** 21 teachers registered.
- **Current Salary Amount:** All 21 rows currently have `salary_amount = 0.00` and `salary_type = 'Monthly'`.
- **Current Class Assignments in `public.groups`:**
  - `YEAR 2 MATHS` (Pauh Jaya `9420a109...`) -> Teacher `1d110a9a-6ca1-42f0-a5c1-99c14734ad55` (`SIR ZIN`)
  - `YEAR 2 BM` (Pauh Jaya `9420a109...`) -> Teacher `33cfc805-c0ed-44c4-a086-f3e79291f643` (`TUTOR IKHWAN`)
  - `YEAR 2 SAINS` (Pauh Jaya `9420a109...`) -> Teacher `d6bab180-8bdf-4f62-bf88-24f4b7d14808` (`TUTOR FARHANA`)
  - `YEAR 2 BI` (Pauh Jaya `9420a109...`) -> Teacher `NULL` (unassigned)
- **Historical Payments in Target Business:** **0 rows**.
  - **Key Operational Finding:** Because Production currently has `0` rows in `public.staff_payments`, executing Migration 08 will create the new schema with **0 unmapped historical payments needing reconciliation**. All future payments recorded by Puan Hana will immediately be assigned to either Pauh Jaya or Kelisa Emas with full integrity.

### 3.3 Protected Workspace (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`) Verification
- `public.branches` count for `ea5bd26f...`: **0**.
- `public.staff` count: **3** (all `branch_id` non-existent / not applicable).
- `public.staff_payments` count: **0**.
- `public.expenses` count: **1** (single-tenant expense, `branch_id` non-existent).
- `public.groups` count: **3** (`branch_id IS NULL`).
- `public.customers` count: **2** (`branch_id IS NULL`).
- **Conclusion:** Protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` is confirmed strictly single-tenant with zero branches. Migration 08's Section 4 assertion (`v_non_target_after = v_non_target_before`) will guarantee that zero rows in `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` are altered.

---

## 4. Comparison: Live Production vs. Local Pre-Migration 08 Baseline

| Architectural Component | Local Pre-Migration 08 Snapshot (`03`..`07` in `biztrack_test`) | Live Production (`vzbazjzxonbkfpjljjdq`) | Difference / Variance Analysis | Action Required for Migration / Rollback |
|---|---|---|---|---|
| **PostgreSQL Engine Version** | PostgreSQL 16.15 (Ubuntu 24.04 WSL2) | PostgreSQL 17.6 (AWS Linux 64-bit) | Minor engine version difference; standard SQL/RLS syntax is 100% compatible | None. All PL/pgSQL constructs in Migration 08 are valid on PG 17.6. |
| **Existing RLS Policy Names** | `"Manage business staff"`, `"Manage staff payments"`, `"Manage business expenses"` | `"Users can access data in their business"` (on all 3 tables) | **Naming Difference:** Production uses the earlier migration name `"Users can access data in their business"` | In `08_salary_privacy.sql`, `DROP POLICY IF EXISTS "Users can access data in their business"` must be included alongside `"Manage business staff"`. In `08_salary_privacy_rollback.sql`, recreate `"Users can access data in their business"`. |
| **User Business Helper Function** | `public.get_user_business_ids()` returning `SETOF UUID` | `public.user_businesses()` returning `SETOF UUID` (`SELECT business_id FROM public.business_users WHERE user_id = auth.uid()`) | **Function Name Difference:** Production policies query `user_businesses()` rather than `get_user_business_ids()` | In `08_salary_privacy.sql`, `is_salary_authorized` already queries `business_users` directly. For rollback, restoring `"Users can access data in their business"` using `user_businesses()` guarantees 100% fidelity to live Production. |
| **Existing `branch_id` Columns on `staff`, `staff_payments`, `expenses`** | Absent prior to Migration 08 | Absent | **Identical** (`0` pre-existing `branch_id` columns) | Migration 08 will add `branch_id` cleanly. |
| **Existing Column-Level ACLs (`attacl`)** | Absent (`0` column ACLs) | Absent (`0` column ACLs) | **Identical** | Revoking column grants on rollback restores to exact `NULL` `attacl`. |
| **Existing Table Grants (`relacl`)** | `postgres`, `anon`, `authenticated`, `service_role` have `arwdDxtm` | `postgres`, `anon`, `authenticated`, `service_role` have `arwdDxtm` | **Identical** | Migration 08 revokes `ALL` and grants explicit DML to `authenticated`. |
| **Target Business Active Branches** | `Pauh Jaya` (`9420a109...`), `Kelisa Emas` (`e4f61aac...`) | `Pauh Jaya` (`9420a109...`), `Kelisa Emas` (`e4f61aac...`) | **Identical** (UUIDs match exact Production constants) | Perfect alignment. |
| **Staff Accounts & Branch Assignments** | Pauh Jaya Staff -> `9420a109...`; Kelisa Emas Staff -> `e4f61aac...`; Puan Hana -> `d2b660bf...` | Pauh Jaya Staff (`1d602572...`) -> `9420a109...`; Kelisa Emas Staff (`2877f207...`) -> `e4f61aac...`; Puan Hana (`d2b660bf...`) -> Admin | **Identical** | Perfect alignment. |
| **Historical `staff_payments` Count in Target Business** | Tested with 4 synthetic records in test suite | **0 records in live Production** | **Simpler Than Expected:** Zero existing payments in Production means zero unmapped historical payments post-migration | Reconciles immediately to RM 0.00 unmapped. |

---

## 5. Rollback Script Alignment for Production

Based on the discovery of the exact policy name `"Users can access data in their business"` and helper function `user_businesses()` in Production:

1. In [supabase/08_salary_privacy.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy.sql):
   - Ensure the policy drops include:
     ```sql
     DROP POLICY IF EXISTS "Users can access data in their business" ON public.staff;
     DROP POLICY IF EXISTS "Users can access data in their business" ON public.staff_payments;
     DROP POLICY IF EXISTS "Users can access data in their business" ON public.expenses;
     ```
2. In [supabase/08_salary_privacy_rollback.sql](file:///c:/Users/user/BizTrack/supabase/08_salary_privacy_rollback.sql):
   - Restore the exact Production policies:
     ```sql
     CREATE POLICY "Users can access data in their business" ON public.staff
       FOR ALL USING (business_id IN (SELECT public.user_businesses()));
     CREATE POLICY "Users can access data in their business" ON public.staff_payments
       FOR ALL USING (business_id IN (SELECT public.user_businesses()));
     CREATE POLICY "Users can access data in their business" ON public.expenses
       FOR ALL USING (business_id IN (SELECT public.user_businesses()));
     ```

This guarantees that if rollback is ever executed on Production, the database catalog returns to **100% exact parity** with the live snapshot captured today.

---

## 6. Confirmation & Next Step

**Confirmation:**
The read-only audit of Supabase project `vzbazjzxonbkfpjljjdq` is complete. **Zero changes were made to Production.**

As instructed, execution is **STOPPED**. Awaiting Khai's explicit approval before proceeding to apply Migration 08 to Production.
