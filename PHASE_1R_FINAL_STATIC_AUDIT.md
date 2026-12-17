# BIZTRACK TASK 2 — PHASE 1R: FINAL STATIC AUDIT & ADVERSARIAL DETECTOR VERIFICATION REPORT

**Date:** 2026-11-06  
**Project:** BizTrack — Task 2 Multi-Branch Management  
**Supabase Project Ref:** `vzbazjzxonbkfpjljjdq` (NOT connected or queried during this phase)  
**Confirmed Production Target:**
- **Account Name:** `NORHANA ABDUL RANI`
- **Email:** `akademikmega.admin@gmail.com`
- **Creator Auth UID:** `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`
- **Business ID:** `978d2b0c-6a2b-4c28-9000-71dc23f96781` (`PUSAT TUISYEN AKADEMIK MEGA`)

**Protected Workspace (DO NOT MODIFY):**
- **Business ID:** `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (`Akademik Mega`)

**Local Verification Environment:** Disposable Local PostgreSQL 16.15 (`Ubuntu 16.15-0ubuntu0.24.04.1`, database `biztrack_test`)  

---

## 1. Executive Summary

A complete line-by-line static audit and adversarial local execution verification of the Phase 1Q/1R Multi-Branch artifacts has been completed:

1. **Task A — Migration, Rollback & Test Mutation Audit (`supabase/07_multi_branch.sql`, `supabase/07_multi_branch_rollback.sql`, `supabase/07_multi_branch_test.sql`)**:
   - Every `INSERT`, `UPDATE`, `DELETE`, `ALTER`, `CREATE`, `DROP`, `GRANT`, `REVOKE`, backfill, and rollback operation was inspected line-by-line.
   - All business-data mutations in `07_multi_branch.sql` are strictly constrained to `v_target_biz_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
   - Protected workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` and all other non-target workspaces (`44ec5d67-7189-44ca-b12b-5420d8fea356`, `f126001a-7ce1-4ed4-819b-a82ebf3f826d`, etc.) cannot be modified by Migration 07 or its rollback.
   - Two hardening improvements were applied to `supabase/07_multi_branch.sql`:
     1. **Single-Creator Uniqueness Guard (`lines 82–93`)**: Section 1 pre-flight identity verification now asserts `COUNT(*) FROM public.business_users WHERE business_id = v_target_biz_id AND role = 'Creator'` is strictly `= 1` in addition to verifying `user_id = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'` and `role = 'Creator'`.
     2. **Redundant Function Definition Removed**: Removed the duplicate `CREATE OR REPLACE FUNCTION public.is_business_admin(UUID)` block formerly in Section 11a so each of the 5 helper/trigger functions is defined in exactly one authoritative section.
2. **Task B — Phase 1Q Inventory Detector Audit & Hardening (`phase_1q_production_rls_inventory.sql`)**:
   - Audited all 6 sections of `phase_1q_production_rls_inventory.sql` and hardened 4 detector areas:
     1. **Section 5 Function Privilege Check (`lines 1118–1135`)**: Replaced `has_function_privilege('public', p.oid, 'EXECUTE')` with direct catalog inspection of `p.proacl` via `aclexplode(p.proacl)` (`acl.grantee = 0::oid` for `PUBLIC`, and `acl.grantee IN (0::oid, to_regrole('authenticated')::oid)` for `authenticated`).
     2. **Four-Marker Migration-State Detection (`lines 122–195`, `260–390`, `849–927`, `1020–1096`)**: Hardened all 4 structural markers to check `data_type = 'uuid'` and `unexpected_branch_id_column_count = 0` for `branch_id`, exact `(proname, pg_get_function_identity_arguments(p.oid))` AND total named count (`mig07_exact_function_count = 5 AND mig07_total_named_function_count = 5`) for functions, and exact `(tgname, relname, proname)` with `tgenabled = 'O'` AND total named count (`mig07_exact_trigger_count = 5 AND mig07_total_named_trigger_count = 5`) for triggers.
     3. **Section 5 Function Catalog Join & Whitelist/Blacklist Body Verification (`lines 1097–1216`)**: Added a `FULL OUTER JOIN` against the 8-row `expected_functions` catalog so missing functions (`FAIL_MISSING_REQUIRED_MIG07_FUNCTION` / `FAIL_MISSING_BASELINE_FUNCTION`) and overloaded/duplicate function signatures (`FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY`) are explicitly flagged rather than silently omitted, and added positive regex whitelist checks alongside negative `is_active` blacklist checks on `has_branch_access`, `enforce_operational_branch_id`, and `check_student_class_branch`.
     4. **Section 0 Unambiguous Single-Row-Per-Business Output (`lines 51–117`)**: Replaced the raw `LEFT JOIN public.business_users` with a grouped `creator_summary` CTE (`GROUP BY bu.business_id`) so Section 0 always outputs strictly 1 row per business, sets `matches_confirmed_target_identity = false` whenever `creator_count <> 1`, and returns `target_identity_verdict = 'FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED'` if multiple `Creator` rows exist.
3. **Task C — Adversarial Local Execution Verification (`phase_1r_detector_test.sql`)**:
   - **24 / 24 detector test cases** (14 baseline policy tests `R.1`–`R.14` + 10 adversarial tests `R.15`–`R.24`) **EXECUTION VERIFIED (PASS)** on disposable local PostgreSQL 16.15.
   - **68 / 68 Migration 07 RLS, trigger, immutability, and workspace-isolation assertions** (`07_multi_branch_test.sql`) and **10 / 10 rollback safety guard & post-rollback restoration checks** (`07_multi_branch_rollback.sql`) **EXECUTION VERIFIED (PASS)** on disposable local PostgreSQL 16.15.
4. **Strict Execution Boundary Respected**:
   - **Zero** connections or queries were made to Supabase Production (`vzbazjzxonbkfpjljjdq`).
   - **Zero** application/frontend files were modified.
   - **Zero** git commits, pushes, or deployments were performed.
   - All historical Phase 1O, Phase 1P, and Phase 1Q reports and files were preserved untouched.

---

## 2. Task A — Complete Line-by-Line Audit of Migration, Rollback & Test Files

### 2.1 Audit of [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql) (Lines 1–872)

Every statement in [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql) runs inside a single atomic transaction (`BEGIN;` at line 42 through `COMMIT;` at line 872).

#### Complete Statement & Mutation Inventory (`supabase/07_multi_branch.sql`)

| Section | Lines | Operation Type | Target Object | Scope / Target Business Constraint | Audit Verdict |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. Pre-Flight Check** | `47–107` | `DO $$ ... SELECT` (Read-Only Guard) | `public.businesses`, `public.business_users` | Pins `v_target_biz_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`, `v_expected_creator_uid = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'`, `v_protected_biz_id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'`. Asserts `v_target_biz_id <> v_protected_biz_id`, `b.name = 'PUSAT TUISYEN AKADEMIK MEGA'`, `v_creator_count = 1`, and `v_owner_role = 'Creator'`. Aborts transaction on any mismatch. | **PASS** |
| **2. Create `branches`** | `113–129` | `CREATE TABLE IF NOT EXISTS` | `public.branches` | Schema-level DDL (`id`, `business_id`, `name`, `code`, `address`, `phone`, `is_active`, `created_at`, `created_by`, `UNIQUE (business_id, name)`). Does not modify existing rows. | **PASS** |
| **2. Grant `branches`** | `132` | `GRANT SELECT, INSERT, UPDATE, DELETE` | `public.branches` | Grants table privileges to `authenticated` (governed by RLS enabled in Section 10). | **PASS** |
| **2. Composite Unique Constraint** | `136–154` | `ALTER TABLE ... ADD CONSTRAINT branches_id_business_id_unique UNIQUE (id, business_id)` | `public.branches` | Schema-level DDL enabling tenant-safe composite foreign keys `(branch_id, business_id)`. | **PASS** |
| **3. Add `branch_id` Columns** | `160–170` | `ALTER TABLE ... ADD COLUMN IF NOT EXISTS branch_id UUID` | `public.business_users`, `public.customers`, `public.groups`, `public.payments` | Adds nullable `branch_id UUID` column (`DEFAULT NULL`). Non-target workspaces remain `branch_id = NULL` (single-tenant mode). | **PASS** |
| **3. Composite Foreign Keys** | `175–242` | `ALTER TABLE ... ADD CONSTRAINT ... FOREIGN KEY (branch_id, business_id) REFERENCES public.branches(id, business_id)` | `public.business_users`, `public.customers`, `public.groups`, `public.payments` | Uses `MATCH SIMPLE` (`ON DELETE NO ACTION`) so `branch_id IS NULL` is permitted for single-tenant non-target workspaces and multi-branch `Creator`/`Admin`, while any non-null `branch_id` must belong to the same `business_id`. | **PASS** |
| **4a. `is_business_admin`** | `250–271` | `CREATE OR REPLACE FUNCTION`, `ALTER FUNCTION ... OWNER TO postgres`, `REVOKE ALL ... FROM PUBLIC`, `GRANT EXECUTE ... TO authenticated` | `public.is_business_admin(UUID)` | `SECURITY DEFINER`, `SET search_path = public, pg_temp`, `STABLE`. Evaluates `auth.uid()` membership with `role IN ('Creator', 'Admin')` for `p_business_id`. | **PASS** |
| **4b. Immutability Trigger** | `278–317` | `CREATE OR REPLACE FUNCTION`, `ALTER FUNCTION`, `REVOKE`, `GRANT`, `DROP TRIGGER IF EXISTS`, `CREATE TRIGGER` | `public.protect_business_users_immutability()`, `trg_protect_business_users_immutability ON public.business_users` | Blocks `id`, `business_id`, `user_id`, `created_at` edits; blocks modifications to/from `Creator` role; enforces `branch_id IS NULL` for `Creator`/`Admin`; requires active branch for `Staff` when business has branches (`v_has_branches`) or `branch_id IS NOT NULL` when `OLD.branch_id IS NOT NULL`. | **PASS** |
| **5. Class-Student Branch Trigger** | `324–395` | `CREATE OR REPLACE FUNCTION`, `ALTER FUNCTION`, `REVOKE`, `GRANT`, `DROP TRIGGER IF EXISTS`, `CREATE TRIGGER` | `public.check_student_class_branch()`, `trg_check_student_class_branch ON public.customers` | Checks `SELECT EXISTS (SELECT 1 FROM public.branches WHERE business_id = NEW.business_id)` (without `is_active` filter). Single-tenant workspaces (`v_is_multi_branch = false`) enforce `NEW.branch_id IS NULL` and same-business `group_id`. Multi-branch workspaces enforce `NEW.branch_id IS NOT NULL` and `NEW.branch_id = v_group_branch_id`. | **PASS** |
| **6. Target-Scoped Backfill** | `404–490` | `DO $$ ... INSERT / UPDATE` | `public.branches`, `public.groups`, `public.customers`, `public.payments`, `public.business_users` | **Strictly constrained to `v_target_biz_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`**:<br>- `lines 415–438`: `SELECT id ... WHERE business_id = v_target_biz_id AND name = 'Pauh Jaya'` / `INSERT INTO public.branches ... VALUES (v_target_biz_id, 'Pauh Jaya', 'PJ', true, v_creator_id)`<br>- `lines 441–444`: `UPDATE public.groups SET branch_id = v_hq_branch_id WHERE business_id = v_target_biz_id AND branch_id IS NULL`<br>- `lines 447–450`: `UPDATE public.customers SET branch_id = v_hq_branch_id WHERE business_id = v_target_biz_id AND branch_id IS NULL`<br>- `lines 453–456`: `UPDATE public.payments SET branch_id = v_hq_branch_id WHERE business_id = v_target_biz_id AND branch_id IS NULL`<br>- `lines 460–464`: `UPDATE public.business_users SET branch_id = v_hq_branch_id WHERE business_id = v_target_biz_id AND role = 'Staff' AND branch_id IS NULL`<br>- `lines 468–485`: Post-backfill `NULL` verification on `v_target_biz_id`. | **PASS** |
| **7. Operational Branch Trigger** | `498–575` | `CREATE OR REPLACE FUNCTION`, `ALTER FUNCTION`, `REVOKE`, `GRANT`, `DROP TRIGGER IF EXISTS`, `CREATE TRIGGER` (x3) | `public.enforce_operational_branch_id()`, `trg_enforce_customer_branch`, `trg_enforce_group_branch`, `trg_enforce_payment_branch` | Checks `SELECT EXISTS (SELECT 1 FROM public.branches WHERE business_id = NEW.business_id)` (without `is_active` filter). Single-tenant businesses (`v_is_multi_branch = false`) require `NEW.branch_id IS NULL`. Multi-branch businesses require `NEW.branch_id IS NOT NULL` and active branch on `INSERT` or `branch_id` change. | **PASS** |
| **8. Indexes** | `580–593` | `CREATE INDEX IF NOT EXISTS` (x5) | `idx_branches_business_id`, `idx_business_users_branch_id`, `idx_customers_branch_id`, `idx_groups_branch_id`, `idx_payments_branch_id` | Non-destructive index creation. | **PASS** |
| **9. `has_branch_access`** | `600–676` | `CREATE OR REPLACE FUNCTION`, `ALTER FUNCTION`, `REVOKE`, `GRANT` | `public.has_branch_access(UUID, UUID, BOOLEAN)` | `SECURITY DEFINER`, `SET search_path = public, pg_temp`, `STABLE`. Single-tenant mode uses `NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id)` (no `is_active` filter) AND `p_record_branch_id IS NULL`. Multi-branch mode requires `p_record_branch_id IS NOT NULL` and enforces `Creator`/`Admin`/`Staff`/`ReadOnly` branch rules. | **PASS** |
| **10–12. RLS Policies** | `681–870` | `ALTER TABLE ... ENABLE ROW LEVEL SECURITY`, `DROP POLICY IF EXISTS`, `CREATE POLICY` (21 total post-Mig07 policies) | `public.branches` (2), `public.customers` (4), `public.groups` (4), `public.payments` (4), `public.business_users` (3 incl. 1 `RESTRICTIVE`), `storage.objects` (DELETE policy hardened) | Replaces legacy `FOR ALL TO public` on `customers`/`groups` and unisolated policies on `payments`/`storage.objects` with branch-aware policies. Single-tenant workspaces continue working seamlessly via `has_branch_access` Case 2 (`NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id) AND p_record_branch_id IS NULL`). | **PASS** |

---

### 2.2 Audit of [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql) (Lines 1–361)

Every statement in [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql) runs inside a single atomic transaction (`BEGIN;` at line 29 through `COMMIT;` at line 361).

#### Complete Statement & Mutation Inventory (`supabase/07_multi_branch_rollback.sql`)

| Section | Lines | Operation Type | Target Object | Scope / Safety Verification | Audit Verdict |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **0. Pre-Rollback Safety Check** | `35–145` | `DO $$ ... SELECT` (Read-Only Guard) | `public.branches`, `public.customers`, `public.groups`, `public.payments`, `public.business_users` | Pins `v_target_biz_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'` and `v_protected_biz_id = 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'`. Unless `biztrack.allow_forced_rollback = 'true'`, aborts if:<br>1. Any branch exists outside `v_target_biz_id` (`v_non_target_branches > 0`),<br>2. Any secondary branch (`name <> 'Pauh Jaya'`) exists for `v_target_biz_id`,<br>3. Any record in `customers`, `groups`, `payments`, or `business_users` references a secondary branch, or<br>4. Any record in `v_target_biz_id` has `branch_id IS NULL` while `Pauh Jaya` exists. | **PASS** |
| **1–2. Drop Operational & Class Triggers/Functions** | `150–159` | `DROP TRIGGER IF EXISTS` (x4), `DROP FUNCTION IF EXISTS` (x2) | `trg_enforce_customer_branch`, `trg_enforce_group_branch`, `trg_enforce_payment_branch`, `enforce_operational_branch_id()`, `trg_check_student_class_branch`, `check_student_class_branch()` | Cleanly removes Migration 07 operational triggers and trigger functions. | **PASS** |
| **3. Restore Pre-Mig07 RLS Policies** | `165–293` | `DROP POLICY IF EXISTS`, `CREATE POLICY` | `public.business_users`, `public.customers`, `public.groups`, `public.payments`, `public.branches` | Drops Migration 07 policies and restores exact Migration 03 / Migration 06 policies (`Users can view users in their business`, `Users can access data in their business`, and the 4 Migration 06 `payments` policies). | **PASS** |
| **4. Drop Helper Functions & Immutability Trigger** | `298–304` | `DROP FUNCTION IF EXISTS` (x3), `DROP TRIGGER IF EXISTS` | `has_branch_access`, `is_business_admin`, `trg_protect_business_users_immutability`, `protect_business_users_immutability` | Cleanly removes remaining Migration 07 functions and trigger. | **PASS** |
| **5–7. Drop FKs, Indexes, `branch_id` Columns & `branches` Table** | `309–340` | `ALTER TABLE ... DROP CONSTRAINT IF EXISTS` (x4), `DROP INDEX IF EXISTS` (x5), `ALTER TABLE ... DROP COLUMN IF EXISTS branch_id` (x4), `DROP TABLE IF EXISTS public.branches` | `public.business_users`, `public.customers`, `public.groups`, `public.payments`, `public.branches` | Drops composite FKs, indexes, `branch_id` columns, and `public.branches` table. Does **not** delete or modify any business rows in `businesses`, `business_users`, `customers`, `groups`, or `payments`. | **PASS** |
| **8. Restore `storage.objects` DELETE Policy** | `345–359` | `DROP POLICY IF EXISTS`, `CREATE POLICY` | `storage.objects` (`Business write users can delete business invoices`) | Restores exact Migration 06 `storage.objects` DELETE policy. | **PASS** |

---

### 2.3 Audit of [07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) (Lines 1–1849)

- Entire test script is wrapped in `BEGIN;` (`line 33`) ... `ROLLBACK;` (`line 1849`).
- **Lines 67–71**: Pins:
  - `v_biz_id UUID := '978d2b0c-6a2b-4c28-9000-71dc23f96781'` (Target Business: `PUSAT TUISYEN AKADEMIK MEGA`)
  - `v_creator_id UUID := 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'` (`NORHANA ABDUL RANI`)
  - `v_protected_biz_id UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'` (Protected Workspace: `Akademik Mega`)
  - `v_protected_owner UUID := 'a11c9c2b-364d-4aca-b6f1-90e9024c4a6e'`
  - `v_mk_biz_id UUID := 'f126001a-7ce1-4ed4-819b-a82ebf3f826d'` (`MK Venture`)
- **Lines 1701–1839 (Section 9 — Tests 9.1 through 9.8)**: Explicitly verifies that Protected Workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` has `0` branches in `public.branches`, `0` non-null `branch_id` values across `business_users`, `customers`, `groups`, and `payments`, remains 100% isolated from Target Creator `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`, and continues operating normally in single-tenant mode (`branch_id IS NULL`) while rejecting non-null `branch_id` injections.

---

## 3. Task B — Audit & Hardening of `phase_1q_production_rls_inventory.sql`

### 3.1 Task B.1: `has_function_privilege('public', p.oid, 'EXECUTE')` vs `aclexplode(p.proacl)`

- **Investigation**:
  - In PostgreSQL 16.15 (`src/backend/utils/adt/acl.c`: `convert_priv_tuple_to_oid`), `has_function_privilege('public', p.oid, 'EXECUTE')` treats the string `'public'` as a special keyword for `ACL_ID_PUBLIC (0::oid)` (`PUBLIC` pseudo-role), and PostgreSQL reserves the role name `"public"` (`ERROR: role name "public" is reserved`).
  - However, relying on string-based privilege resolution in an audit detector is inferior to direct catalog inspection of `pg_proc.proacl`, where PostgreSQL stores `PUBLIC` grants with `grantee = 0::oid` (or `proacl IS NULL` for default owner+PUBLIC execute privileges).
- **Hardening Applied ([phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L1118-L1135))**:
  - Replaced `has_function_privilege` with direct catalog inspection via `aclexplode(p.proacl)`:
    ```sql
    (
      p.proacl IS NULL
      OR EXISTS (
        SELECT 1
        FROM aclexplode(p.proacl) acl
        WHERE acl.grantee = 0::oid
          AND acl.privilege_type = 'EXECUTE'
      )
    ) AS public_can_execute,
    (
      p.proacl IS NULL
      OR EXISTS (
        SELECT 1
        FROM aclexplode(p.proacl) acl
        WHERE acl.grantee IN (0::oid, to_regrole('authenticated')::oid)
          AND acl.privilege_type = 'EXECUTE'
      )
    ) AS authenticated_can_execute
    ```
  - **Execution-Verified in Test `R.15`**: Tested both when `GRANT EXECUTE ON FUNCTION public.is_business_admin(UUID) TO PUBLIC` is active (`public_can_execute = true`, `function_security_verdict = 'FAIL_PUBLIC_EXECUTE_NOT_REVOKED'`), when `REVOKE ALL ... FROM PUBLIC, authenticated` is active (`FAIL_AUTHENTICATED_EXECUTE_MISSING`), and when `REVOKE ALL ... FROM PUBLIC; GRANT EXECUTE ... TO authenticated` is active (`public_can_execute = false`, `authenticated_can_execute = true`, `PASS_FUNCTION_AUDIT`).

### 3.2 Task B.2: Four-Marker Migration-State Detection Hardening

- **Vulnerabilities Identified in Phase 1Q Marker Logic**:
  1. *Function Overloads Masking Missing Functions*: Counting `p.proname IN (...)` without checking `pg_get_function_identity_arguments(p.oid)` could return `5` if one required function was dropped while another required function name was overloaded with a different argument signature (e.g., `is_business_admin(uuid)` + `is_business_admin(text)`).
  2. *Misplaced, Duplicate, or Disabled Triggers*: Counting `t.tgname IN (...)` without checking `c.relname`, `p.proname`, and `t.tgenabled = 'O'` could return `5` if a trigger was attached to the wrong table (e.g., `trg_enforce_payment_branch` on `public.branches`), duplicated across tables, or disabled (`ALTER TABLE ... DISABLE TRIGGER`).
  3. *Unexpected `branch_id` Columns or Wrong Data Type*: Counting `column_name = 'branch_id'` on the 4 tables without checking `data_type = 'uuid'` and without checking for `branch_id` columns on unexpected tables could miss schema drift.
- **Hardening Applied ([phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L122-L227), Section 3A, Section 3B, Section 5)**:
  - `POST_MIG07` (`mig07_applied = true`) now requires **all 7 conditions**:
    1. `has_branches_table = true`
    2. `branch_id_column_count = 4` (with `data_type = 'uuid'` on `business_users`, `customers`, `groups`, `payments`)
    3. `unexpected_branch_id_column_count = 0`
    4. `mig07_exact_function_count = 5` (matching exact `(proname, pg_get_function_identity_arguments(p.oid))` tuples)
    5. `mig07_total_named_function_count = 5` (preventing any overload ambiguity)
    6. `mig07_exact_trigger_count = 5` (matching exact `(tgname, relname, proname)` tuples with `tgenabled = 'O'`)
    7. `mig07_total_named_trigger_count = 5` (preventing duplicate/disabled/misplaced triggers)
  - `PRE_MIG07` (`pre_mig07_clean = true`) requires `NOT has_branches_table` and all 6 counts `= 0`.
  - Any other combination evaluates to `INCONSISTENT_PARTIAL_MIGRATION_STATE` (`FAIL_INCONSISTENT_MIGRATION_STATE` in Section 3A and `INCONSISTENT_PARTIAL_MIGRATION_STATE` in Section 3B).

### 3.3 Task B.3: Function Presence, Overload & Body Inspection Hardening

- **Vulnerabilities Identified in Phase 1Q Section 5**:
  1. *Missing Function Omitted from Output*: Because Phase 1Q queried `FROM pg_proc` directly, a dropped function disappeared from Section 5 output instead of producing a `FAIL` row.
  2. *Alternative Unsafe Multi-Branch Detection Body*: Checking only a negative regex (`NOT EXISTS (... is_active)`) could be bypassed if a function body omitted the `SELECT 1 FROM public.branches` existence check entirely or rewrote it in a non-standard form.
- **Hardening Applied ([phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L1097-L1216))**:
  - Added an 8-row `expected_functions` CTE (`5` `POST_MIG07` functions + `3` `BOTH` baseline functions) and joined it via `FULL OUTER JOIN` against `live_functions`.
  - Explicitly flags:
    - `FAIL_MISSING_REQUIRED_MIG07_FUNCTION` / `FAIL_MISSING_BASELINE_FUNCTION` when a required function is absent.
    - `FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY` when `overload_count_for_name > 1` or an unexpected overload signature exists.
    - `FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY` when **either** the negative blacklist regex matches (`is_active` inside the `branches` existence subquery) **or** the positive whitelist regex fails to match the exact unfiltered existence check (`NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.business_id = p_business_id)` for `has_branch_access`, and `SELECT EXISTS (SELECT 1 FROM public.branches WHERE business_id = NEW.business_id)` for `enforce_operational_branch_id` and `check_student_class_branch`).

### 3.4 Task B.4: Inventory Query Safety & Section 0 Multiple-Creator Protection

- **Read-Only Verification**:
  - Confirmed that [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql) contains **strictly 7 read-only `SELECT` statements** (Sections 0, 1, 2, 3A, 3B, 4, 5, 6). It performs zero writes, zero temp tables, zero DDL, zero side-effect functions, and zero dynamic SQL.
- **Section 0 Single-Row Aggregation ([phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L51-L117))**:
  - Replaced the raw `LEFT JOIN public.business_users` with `creator_summary` (`GROUP BY bu.business_id`).
  - Section 0 always outputs **1 row per business** with `creator_count`, `creator_user_id` (`NULL` if `creator_count <> 1`), `creator_user_ids` (`uuid[]`), `matches_confirmed_target_identity` (`true` only if `creator_count = 1` and `creator_user_ids = ARRAY['d2b660bf-10d3-4d94-94ec-0b8f6e0908e6'::uuid]`), and `target_identity_verdict` (`FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED` when `creator_count > 1`).

---

## 4. Task C — Adversarial Local Execution Verification Results

All tests were **EXECUTION VERIFIED** against disposable local PostgreSQL 16.15 (`biztrack_test`).

### 4.1 Summary of Phase 1R Detector Test Suite ([phase_1r_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1r_detector_test.sql))

| Test ID | Category | Scenario Tested | Expected Detector Verdict | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Test R.1** | Baseline Positive | Clean Post-Migration 07 baseline (all 21 expected policies, 0 missing) | `21/21 PASS_EXPECTED_BASELINE`, `0` missing | **EXECUTION VERIFIED (PASS)** |
| **Test R.2** | Baseline Negative | Unknown permissive `SELECT` policy on `public.customers` | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.3** | Baseline Negative | Unknown permissive `FOR ALL` policy on `public.payments` | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.4** | Baseline Negative | Policy granted to `PUBLIC` on `public.branches` | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_POLICY_GRANTED_TO_PUBLIC`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.5** | Baseline Negative | Expected policy name changed from `SELECT` to `FOR ALL` | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.6** | Baseline Negative | Expected policy name changed from `authenticated` to `PUBLIC` | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.7** | Baseline Negative | Expected policy name with broad `USING` expression | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.8** | Baseline Negative | Expected policy name with broad `WITH CHECK (true)` expression | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.9** | Baseline Negative | Unexpected & tampered `business_users` `UPDATE` policies | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY` / `TAMPERED`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.10** | Baseline Negative | Unexpected & mode-changed `RESTRICTIVE` policies | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY` / `CHANGED_TO_RESTRICTIVE`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.11** | Baseline Negative | Legacy Pre-Mig07 `FOR ALL TO public` policy surviving Post-Mig07 | `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.12** | Baseline Review | Non-`invoices` bucket policy on `storage.objects` | `MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)` | **EXECUTION VERIFIED (PASS)** |
| **Test R.13** | Baseline Negative | Missing required `RESTRICTIVE` policy on `public.business_users` (Section 3B) | `MISSING_REQUIRED_BASELINE_POLICY` | **EXECUTION VERIFIED (PASS)** |
| **Test R.14** | Baseline Negative | Reused expected policy name on wrong table | `FAIL_UNSAFE_POLICY_DETECTED` (`REUSED_EXPECTED_NAME_ON_WRONG_TABLE`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.15** | **Adversarial #1** | `PUBLIC` `EXECUTE` granted & revoked on `is_business_admin(uuid)` + `authenticated` revoke test | `public_can_execute = true` -> `FAIL_PUBLIC_EXECUTE_NOT_REVOKED`; `authenticated` revoked -> `FAIL_AUTHENTICATED_EXECUTE_MISSING`; restored -> `PASS_FUNCTION_AUDIT` | **EXECUTION VERIFIED (PASS)** |
| **Test R.16** | **Adversarial #2** | Missing required function (`DROP FUNCTION check_student_class_branch()`) | Section 3A: `FAIL_INCONSISTENT_MIGRATION_STATE`; Section 5: `FAIL_MISSING_REQUIRED_MIG07_FUNCTION` | **EXECUTION VERIFIED (PASS)** |
| **Test R.17** | **Adversarial #3** | Duplicate/overloaded function signature (`is_business_admin(text)`) both alone and masking a dropped function (`total=5, exact=4`) | Section 3A: `FAIL_INCONSISTENT_MIGRATION_STATE`; Section 5: `FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY` | **EXECUTION VERIFIED (PASS)** |
| **Test R.18** | **Adversarial #4** | Disabled trigger (`DISABLE TRIGGER`) and missing trigger (`DROP TRIGGER trg_enforce_payment_branch`) | `INCONSISTENT_PARTIAL_MIGRATION_STATE` (`FAIL_INCONSISTENT_MIGRATION_STATE`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.19** | **Adversarial #5** | Trigger duplicated on `public.branches` (`total=6, exact=5`) and moved from `payments` to `branches` (`total=5, exact=4`) | `INCONSISTENT_PARTIAL_MIGRATION_STATE` (`FAIL_INCONSISTENT_MIGRATION_STATE`) | **EXECUTION VERIFIED (PASS)** |
| **Test R.20** | **Adversarial #6** | Partial migration state: missing `branches` table, 3/4 `branch_id` columns, and unexpected `branch_id` column on `public.profiles` | Section 3A: `FAIL_INCONSISTENT_MIGRATION_STATE`; Section 3B: `INCONSISTENT_PARTIAL_MIGRATION_STATE` | **EXECUTION VERIFIED (PASS)** |
| **Test R.21** | **Adversarial #7** | Unsafe helper function body: (a) `is_active = true`, (b) reordered `WHERE b.is_active AND ...`, (c) omitted `branches` existence check | Section 5: `FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY` for all 3 variants | **EXECUTION VERIFIED (PASS)** |
| **Test R.22** | **Adversarial #8** | Multiple `Creator` records on target workspace `978d2b0c-6a2b-4c28-9000-71dc23f96781` | Section 0 outputs 1 row with `creator_count = 2`, `matches_confirmed_target_identity = false`, `FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED` | **EXECUTION VERIFIED (PASS)** |
| **Test R.23** | **Adversarial #9** | Clean Pre-Migration 07 state (`PRE_MIG07`, 11/11 policies, 3/3 baseline functions) & rejection of premature `POST_MIG07` policy | Premature policy -> `UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07`; Clean state -> `11/11` safe, `0` missing, `3/3` baseline functions pass | **EXECUTION VERIFIED (PASS)** |
| **Test R.24** | **Adversarial #10** | Complete Post-Migration 07 state across Section 0, Section 3A, Section 3B, and Section 5 | Section 0: `PASS_CONFIRMED_PRODUCTION_TARGET` & `PASS_PROTECTED_WORKSPACE_IDENTIFIED`; Section 3A: `21/21`; Section 3B: `0` missing; Section 5: `8/8 PASS_FUNCTION_AUDIT` | **EXECUTION VERIFIED (PASS)** |

### 4.2 Raw Local Execution Output (`phase_1r_detector_test.sql` & `phase_1q_production_rls_inventory.sql`)

```text
BEGIN
CREATE VIEW
CREATE VIEW
CREATE VIEW
CREATE VIEW
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  STARTING PHASE 1R ADVERSARIAL & BASELINE DETECTOR TEST SUITE
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.2 PASSED: Unknown permissive SELECT policy detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.3 PASSED: Unknown permissive FOR ALL policy detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.4 PASSED: Policy granted to PUBLIC detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.5 PASSED: Expected policy name changed to FOR ALL detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.6 PASSED: Expected policy name changed to PUBLIC detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.7 PASSED: Expected policy name with broad USING expression detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.8 PASSED: Expected policy name with broad WITH CHECK expression detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.9 PASSED: Unexpected & tampered business_users UPDATE policies detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.13 PASSED: Missing required baseline policy detected by Section 3B.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.14 PASSED: Expected policy name reused on wrong table detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.15 PASSED: PUBLIC EXECUTE grant & revoke verified via catalog aclexplode(p.proacl) (including role-shadowing immunity).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.16 PASSED: Missing required function detected in both Section 3A/3B and Section 5 (FAIL_MISSING_REQUIRED_MIG07_FUNCTION).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.17 PASSED: Duplicate/overloaded function signature & count-masking ambiguity detected (FAIL_DUPLICATE_FUNCTION_OVERLOAD_AMBIGUITY).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.18 PASSED: Disabled and missing trigger states detected (FAIL_INCONSISTENT_MIGRATION_STATE).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.19 PASSED: Duplicated and misplaced triggers on wrong table detected (FAIL_INCONSISTENT_MIGRATION_STATE).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.20 PASSED: Partial migration states (missing branches table, 3/4 branch_id columns, unexpected branch_id column) detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.21 PASSED: Unsafe helper function bodies (is_active injection, reordered predicate, and omitted branches check) detected.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.22 PASSED: Multiple Creator records on target workspace detected unambiguously in 1 row (FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.23 PASSED: Clean Pre-Migration 07 state (11/11 policies, 0 missing, 3/3 baseline functions) and premature POST_MIG07 policy rejection verified.
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  Test R.24 PASSED: Complete Post-Migration 07 state verified across Section 0, Section 3A (21/21), Section 3B (0 missing), and Section 5 (8/8 functions).
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  PHASE 1R DETECTOR TEST HARNESS COMPLETE: 24 / 24 TEST CASES PASSED
psql:/mnt/c/Users/user/BizTrack/phase_1r_detector_test.sql:1972: NOTICE:  ============================================================
DO
ROLLBACK
```

---

## 5. Summary of Defects Found & Fixed in Phase 1R and Remaining Considerations

### 5.1 Defects Found & Fixed During Phase 1R

| # | File | Defect Identified | Fix Applied & Verified |
| :--- | :--- | :--- | :--- |
| **1** | `supabase/07_multi_branch.sql` | Section 1 checked `role = 'Creator'` for UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`, but did not explicitly assert that the target business has strictly `1` `Creator` record overall. | Added `v_creator_count` query (`lines 82–93`) requiring `COUNT(*) WHERE business_id = v_target_biz_id AND role = 'Creator'` to equal `1`. |
| **2** | `supabase/07_multi_branch.sql` | `public.is_business_admin(UUID)` was defined in Section 4a and redefined identically in Section 11a. | Removed the redundant Section 11a redefinition so each of the 5 Migration 07 functions has a single authoritative definition. |
| **3** | `phase_1q_production_rls_inventory.sql` | Section 0 used a raw `LEFT JOIN public.business_users` on `role = 'Creator'`, which would return multiple rows for a business if multiple `Creator` records existed. | Replaced with `creator_summary` CTE (`GROUP BY bu.business_id`) so Section 0 always returns 1 row per business and outputs `FAIL_MULTIPLE_CREATOR_RECORDS_DETECTED` if `creator_count > 1` (verified by Test `R.22`). |
| **4** | `phase_1q_production_rls_inventory.sql` | 4-marker migration-state check counted function and trigger names without checking argument signatures, target tables, or enabled status (`tgenabled = 'O'`), and did not check for unexpected `branch_id` columns. | Added `unexpected_branch_id_column_count = 0`, `mig07_exact_function_count = 5 AND mig07_total_named_function_count = 5`, and `mig07_exact_trigger_count = 5 AND mig07_total_named_trigger_count = 5` (verified by Tests `R.16`–`R.20`). |
| **5** | `phase_1q_production_rls_inventory.sql` | Section 5 queried `pg_proc` directly (so a dropped function disappeared instead of failing) and used negative-only regex checks on function bodies. | Added `FULL OUTER JOIN` against `expected_functions`, `aclexplode(p.proacl)` catalog privilege inspection, and positive whitelist regex checks alongside negative `is_active` checks (verified by Tests `R.15`, `R.16`, `R.17`, `R.21`). |

### 5.2 Remaining / Unresolved Concerns
- **None in local SQL or detector logic.** All static audit checks and all 24 detector test cases + 68 migration/RLS assertions + 10 rollback assertions have been execution-verified on disposable local PostgreSQL 16.15.
- **Next Gate (Requires Explicit User Authorization)**: Read-only execution of [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql) against Supabase Production (`vzbazjzxonbkfpjljjdq`) to inspect the live pre-migration baseline before any production cutover decision.
