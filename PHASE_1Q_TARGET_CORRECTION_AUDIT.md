# BIZTRACK TASK 2 MULTI-BRANCH — PHASE 1Q: PRODUCTION TARGET CORRECTION & SCOPE AUDIT REPORT

**Date:** 2026-11-06  
**Repository:** `c:\Users\user\BizTrack` (`https://github.com/khairultajudin/BizTrack`)  
**Supabase Project Ref:** `vzbazjzxonbkfpjljjdq`  
**Confirmed Production Target:**
- **Account Name:** `NORHANA ABDUL RANI`
- **Email:** `akademikmega.admin@gmail.com`
- **Supabase Auth User ID:** `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`
- **Supabase Business ID:** `978d2b0c-6a2b-4c28-9000-71dc23f96781` (`public.businesses.name = 'PUSAT TUISYEN AKADEMIK MEGA'`)
- **Target Branches:** `Pauh Jaya` (Main/Default) & `Kelisa Emas`

**Protected Workspace — DO NOT MODIFY:**
- **Business ID:** `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (`public.businesses.name = 'Akademik Mega'`, owned by `a11c9c2b-364d-4aca-b6f1-90e9024c4a6e` / `khairultajudin13@gmail.com`)
- **Additional Non-Target Workspaces Excluded:**
  - `44ec5d67-7189-44ca-b12b-5420d8fea356` (`PUSAT TUISYEN AKADEMIK MEGA`, owned by `6428ee90-21ea-4ad9-b2bc-02edc569844a` / `hanarani17@yahoo.com`)
  - `f126001a-7ce1-4ed4-819b-a82ebf3f826d` (`MK Venture`, owned by `2318bf65-3aac-4a98-bad8-04e3d64fb6d5` / `mkventuremakersolution+test1@gmail.com`)

**Production Database Status:** **UNTOUCHED (Strictly Local Audit & Isolated PostgreSQL 16.15 Verification Only)**

---

## 1. Executive Summary

During Phases 1G through 1P, the Multi-Branch Migration 07 scripts (`supabase/07_multi_branch.sql` and `supabase/07_multi_branch_rollback.sql`) and audit reports targeted Business ID `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (`Akademik Mega`) and treated `978d2b0c-6a2b-4c28-9000-71dc23f96781` (`PUSAT TUISYEN AKADEMIK MEGA`) as a secondary/duplicate workspace.

In **Phase 1Q**, we performed a full repository-wide target audit and corrected all active SQL migration, rollback, test harness, and read-only Production inventory detector artifacts so that:
1. **Exclusive Production Target (`978d2b0c-6a2b-4c28-9000-71dc23f96781`)**: Multi-branch seeding (`'Pauh Jaya'` and `'Kelisa Emas'`) and data backfill (`groups`, `customers`, `payments`, and `business_users` where `role = 'Staff'`) apply **exclusively** to `978d2b0c-6a2b-4c28-9000-71dc23f96781`, owned by `NORHANA ABDUL RANI` (`akademikmega.admin@gmail.com`, Auth UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`).
2. **Dual-Attribute Identity Pre-Flight Verification**: Because two workspaces in Production share the exact display string `'PUSAT TUISYEN AKADEMIK MEGA'` (`978d2b0c-6a2b-4c28-9000-71dc23f96781` and `44ec5d67-7189-44ca-b12b-5420d8fea356`), Section 1 of [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L47-L97) now verifies **both**:
   - `public.businesses.id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'` with `name = 'PUSAT TUISYEN AKADEMIK MEGA'`, **AND**
   - `public.business_users` links `user_id = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'` with `role = 'Creator'` to `business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
3. **Strict Exclusion & Invariant Protection for `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`**:
   - [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L59-L63) aborts immediately if `v_target_biz_id = v_protected_biz_id` and executes a post-backfill invariant check ([lines 459–472](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L459-L472)) asserting that `0` branches and `0` non-null `branch_id` rows exist in any workspace where `business_id <> '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
   - [07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L58-L72) includes **Check 0**, which aborts rollback before dropping `public.branches` if any non-target or protected workspace (`business_id <> '978d2b0c-6a2b-4c28-9000-71dc23f96781'`) ever contains branch configuration or `branch_id` assignments.
4. **Staff Backfill Trigger Dependency Ordering Fix**: Moving `public.is_business_admin(UUID)` definition to Section 4a ([07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L237-L261)) before `protect_business_users_immutability()` and Section 8 Staff backfill resolved a latent dependency ordering bug when backfilling existing `Staff` memberships in `978d2b0c-6a2b-4c28-9000-71dc23f96781`.
5. **Phase 1P Detector Hardening Concerns Resolved**: Created [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql) and [phase_1q_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1q_detector_test.sql) (19/19 detector tests passed), while preserving `phase_1p_production_rls_inventory.sql`, `phase_1p_detector_test.sql`, `PHASE_1P_INVENTORY_AUDIT.md`, `phase_1o_production_rls_inventory.sql`, and `PHASE_1O_SECURITY_AUDIT.md` completely untouched as historical artifacts.

---

## 2. Task 1: Repository-Wide Business ID & User ID Reference Audit

Every occurrence of Business IDs and User IDs across all repository SQL files, documentation artifacts, and local scratch test scripts was inspected and classified into one of five categories:
- `Production target` (`978d2b0c-6a2b-4c28-9000-71dc23f96781` / `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`)
- `Protected workspace` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` / `a11c9c2b-364d-4aca-b6f1-90e9024c4a6e` / `44ec5d67-7189-44ca-b12b-5420d8fea356` / `f126001a-7ce1-4ed4-819b-a82ebf3f826d`)
- `Test fixture` (Synthetic disposable UUIDs `00000000-...` used only inside rolled-back local test transactions)
- `Historical reference` (Untouched Phase 1O/1P audit artifacts preserved per instructions)
- `Documentation` (Phase 1Q audit documentation)

| File Path | Line(s) | UUID / Identifier | Classification | Context & Phase 1Q Action |
| :--- | :--- | :--- | :--- | :--- |
| [supabase/07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L4-L5) | 4–5, 49–50, 55–56, 388, 392, 416 | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` | `Production target` | **Updated in Phase 1Q**: Exclusive target Business ID and Creator Auth UID in Section 1 pre-flight check, Section 7 branch seeding, and Section 8 operational + Staff backfill. |
| [supabase/07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L6) | 6, 51, 57, 393, 459 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Protected workspace` | **Updated in Phase 1Q**: Explicit exclusion constant `v_protected_biz_id` in Section 1 guard and Section 8 post-backfill invariant check (`business_id <> v_target_biz_id`). |
| [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L4-L5) | 4–5, 38 | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` | `Production target` | **Updated in Phase 1Q**: Exclusive rollback target Business ID (`v_target_biz_id`) for secondary-branch and unassigned-record pre-flight safety checks. |
| [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L6) | 6, 39, 58 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Protected workspace` | **Updated in Phase 1Q**: Explicit `v_protected_biz_id` exclusion check (Check 0) aborting rollback if any non-target workspace has branch data. |
| [supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql#L4-L6) | 4–6, 1670–1831 | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` | `Production target` | **Updated in Phase 1Q**: Section 11 (`Tests 9.1` – `9.5`) verifying target inclusion, Creator linkage, and RLS isolation. |
| [supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql#L6) | 6, 1671, 1678–1679, 1710–1831 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, `a11c9c2b-364d-4aca-b6f1-90e9024c4a6e` | `Protected workspace` | **Updated in Phase 1Q**: Section 11 (`Tests 9.2` – `9.5`) verifying zero backfill leakage, cross-business RLS isolation, single-tenant operation, and rollback guard protection. |
| [supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql#L40-L85) | 40–85 | `00000000-0000-0000-0001-...`, `00000000-0000-0000-0002-...` | `Test fixture` | Synthetic UUIDs used strictly inside `BEGIN ... ROLLBACK` for role-matrix unit tests (`Tests 1.1` – `8.6`). |
| [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L9-L92) | 9–10, 19–20, 48, 65, 73–75, 90 | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` | `Production target` | **Created in Phase 1Q**: Section 0 read-only target identity & scope verification query. |
| [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L15-L91) | 15, 21, 49, 66, 91 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Protected workspace` | **Created in Phase 1Q**: Section 0 read-only protected workspace classification (`PROTECTED_WORKSPACE_DO_NOT_MODIFY`). |
| [phase_1q_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1q_detector_test.sql#L24-L35) | 24–35, 1053–1073 | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`, `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Production target` / `Protected workspace` | **Created in Phase 1Q**: Detector Test `Q.16` verifying Section 0 target and protected workspace classification. |
| [PHASE_1O_SECURITY_AUDIT.md](file:///c:/Users/user/BizTrack/PHASE_1O_SECURITY_AUDIT.md#L6-L237) | 6–9, 87–89, 175–237 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `f126001a-7ce1-4ed4-819b-a82ebf3f826d` | `Historical reference` | **Preserved untouched** as historical Phase 1O audit record. Superseded by `PHASE_1Q_TARGET_CORRECTION_AUDIT.md`. |
| [PHASE_1P_INVENTORY_AUDIT.md](file:///c:/Users/user/BizTrack/PHASE_1P_INVENTORY_AUDIT.md#L6) | 6 | `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Historical reference` | **Preserved untouched** as historical Phase 1P audit record. Superseded by `PHASE_1Q_TARGET_CORRECTION_AUDIT.md`. |
| `phase_1o_production_rls_inventory.sql`, `phase_1p_production_rls_inventory.sql`, `phase_1p_detector_test.sql` | N/A | *(No hardcoded Business UUIDs)* | `Historical reference` | **Preserved untouched** as historical Phase 1O/1P SQL artifacts. |
| `PHASE_1Q_TARGET_CORRECTION_AUDIT.md` | All sections | `978d2b0c-6a2b-4c28-9000-71dc23f96781`, `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`, `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Documentation` | Current Phase 1Q audit report documenting target correction and verification evidence. |

---

## 3. Task 3: Account-to-Workspace Verification Evidence

Without connecting to Supabase Production during Phase 1Q, we audited the read-only catalog/table snapshots captured earlier in this conversation's system log (`transcript.jsonl` Steps 240, 242, 244, and 246, executed `2026-11-01T11:37:09Z`–`11:37:37Z` against project `vzbazjzxonbkfpjljjdq`).

### 3.1 Historical Read-Only Evidence from `vzbazjzxonbkfpjljjdq`

| Business ID (`public.businesses.id`) | Business Name (`public.businesses.name`) | Creator Auth User ID (`public.business_users.user_id`) | Role | Creator Profile Full Name (`public.profiles.full_name`) | Creator Email (`public.profiles.email`) | Pre-Existing Operational Data (Step 242 / 244) | Phase 1Q Scope Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`978d2b0c-6a2b-4c28-9000-71dc23f96781`** | **`PUSAT TUISYEN AKADEMIK MEGA`** | **`d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`** | **`Creator`** | **`NORHANA ABDUL RANI`** | **`akademikmega.admin@gmail.com`** | Students: `RANDY AKASYAH ALIM JASIN`, `MOHAMAD HARRAZ FAYYADH BIN MOHAMAD SABRI`, `NUR SYUHADA` (`RM 70.00` payments) | **CONFIRMED PRODUCTION TARGET** |
| `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` | `Akademik Mega` | `a11c9c2b-364d-4aca-b6f1-90e9024c4a6e` | `Creator` | `Khairul Tajudin` | `khairultajudin13@gmail.com` | Students: `Ali`, `Abu`; Group: `Pauh` | **PROTECTED WORKSPACE — DO NOT MODIFY** |
| `44ec5d67-7189-44ca-b12b-5420d8fea356` | `PUSAT TUISYEN AKADEMIK MEGA` | `6428ee90-21ea-4ad9-b2bc-02edc569844a` | `Creator` | `NORHANA ABDUL RANI` | `hanarani17@yahoo.com` | 0 students, 0 classes, 0 payments | **NON-TARGET WORKSPACE — EXCLUDED** |
| `f126001a-7ce1-4ed4-819b-a82ebf3f826d` | `MK Venture` | `2318bf65-3aac-4a98-bad8-04e3d64fb6d5` | `Creator` | `MK Venture Test` | `mkventuremakersolution+test1@gmail.com` | Students: `Test Student 1`, `Test Student 2` | **NON-TARGET WORKSPACE — EXCLUDED** |

### 3.2 Critical Verification Finding & Pre-Flight Safeguard

- **Exact Account-to-Workspace Match**: The historical query outputs conclusively prove that `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` (`NORHANA ABDUL RANI`, `akademikmega.admin@gmail.com`) is the `Creator` of Business ID `978d2b0c-6a2b-4c28-9000-71dc23f96781` (`PUSAT TUISYEN AKADEMIK MEGA`).
- **Why Dual-Check Pre-Flight Verification Was Required**:
  1. Earlier phases (`1G`–`1P`) checked `v_biz_name <> 'Akademik Mega'`, which matched `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` (`Khairul Tajudin`) and would have aborted on `978d2b0c-6a2b-4c28-9000-71dc23f96781` (`PUSAT TUISYEN AKADEMIK MEGA`).
  2. Furthermore, because `44ec5d67-7189-44ca-b12b-5420d8fea356` (`hanarani17@yahoo.com`) also has `name = 'PUSAT TUISYEN AKADEMIK MEGA'`, checking the business name alone is insufficient.
  3. Section 1 of [07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L47-L97) now enforces all three checks before executing any DDL or DML:
     - `id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`
     - `name = 'PUSAT TUISYEN AKADEMIK MEGA'`
     - `EXISTS (SELECT 1 FROM public.business_users WHERE business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781' AND user_id = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6' AND role = 'Creator')`

---

## 4. Task 2: Migration 07 & Rollback 07 Corrections

### 4.1 Summary of Changes in [supabase/07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql)
1. **Section 1 Pre-Flight Target & Creator Verification ([lines 47–97](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L47-L97))**:
   - Sets `v_target_biz_id CONSTANT UUID := '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
   - Sets `v_target_owner_uid CONSTANT UUID := 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6'`.
   - Sets `v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'`.
   - Verifies `v_biz_name = 'PUSAT TUISYEN AKADEMIK MEGA'` and verifies `v_creator_exists = true` for `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` (`role = 'Creator'`).
2. **Section 4a Helper Function Ordering Fix ([lines 237–261](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L237-L261))**:
   - Defines `public.is_business_admin(UUID)` (`SECURITY DEFINER`, `SET search_path = public, pg_temp`, owned by `postgres`, `REVOKE ALL FROM PUBLIC`, `GRANT EXECUTE TO authenticated`) prior to creating `protect_business_users_immutability()` and running Section 8 Staff backfill.
3. **Section 7 & 8 Target Branch Seeding, Backfill & Post-Backfill Invariant ([lines 386–478](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql#L386-L478))**:
   - Seeds `'Pauh Jaya'` and `'Kelisa Emas'` strictly for `v_target_biz_id` (`978d2b0c-6a2b-4c28-9000-71dc23f96781`).
   - Backfills `groups`, `customers`, `payments`, and `business_users` (`role = 'Staff' AND branch_id IS NULL`) strictly where `business_id = '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
   - Computes `v_non_target_touched` across `branches`, `groups`, `customers`, `payments`, and `business_users` where `business_id <> v_target_biz_id` and raises an exception if `v_non_target_touched > 0`.

### 4.2 Summary of Changes in [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql)
1. **Target & Protected Constants ([lines 35–40](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L35-L40))**:
   - Sets `v_target_biz_id CONSTANT UUID := '978d2b0c-6a2b-4c28-9000-71dc23f96781'`.
   - Sets `v_protected_biz_id CONSTANT UUID := 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'`.
2. **Check 0 Non-Target / Protected Workspace Guard ([lines 58–72](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L58-L72))**:
   - Counts any branches or non-null `branch_id` records where `business_id <> v_target_biz_id`. If `> 0`, aborts rollback with:
     `Rollback Aborted: Non-target or protected workspace (including ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad) contains % branch configuration or branch_id records. Refusing to drop branches table.`
3. **Check 1 & Check 2 Target Safety Guards ([lines 74–140](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql#L74-L140))**:
   - Verifies that `978d2b0c-6a2b-4c28-9000-71dc23f96781` has no secondary branches (`name <> 'Pauh Jaya'`), no records assigned to secondary branches, and no unassigned records (`branch_id IS NULL`) before allowing unforced rollback.

---

## 5. Task 5: Resolution of Phase 1P Detector Concerns in Phase 1Q

We created [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql) and [phase_1q_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1q_detector_test.sql) to resolve all four Phase 1P detector concerns while leaving `phase_1p_production_rls_inventory.sql` and `phase_1p_detector_test.sql` untouched:

| Phase 1P Detector Concern | How Resolved in `phase_1q_production_rls_inventory.sql` | Execution Test Verification (`phase_1q_detector_test.sql`) |
| :--- | :--- | :--- |
| **1. Migration-state detection relying solely on `public.branches` existence** | `migration_state` CTE ([lines 194–278](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L194-L278)) inspects all **4 structural markers**: (a) `public.branches` table existence, (b) `branch_id` column count across `business_users`, `customers`, `groups`, `payments` (`= 4`), (c) Migration 07 function count (`= 5`), and (d) Migration 07 trigger count (`= 5`). Any mixed state sets `migration_stage_status = 'INCONSISTENT_PARTIAL_MIGRATION_STATE'` and returns `audit_verdict = 'FAIL_INCONSISTENT_MIGRATION_STATE'`. | **Verified in `Test Q.15` & `Test Q.18`**: Renaming `public.branches` while columns/functions/triggers remain triggers `FAIL_INCONSISTENT_MIGRATION_STATE` (`UNSAFE_PARTIAL_OR_INCONSISTENT_MIGRATION_07_STATE`); removing all 4 markers cleanly transitions to `PRE_MIG07`. |
| **2. Pre-migration baseline logic accepting `POST_MIG07` definitions** | Removed `'POST_MIG07'` from the pre-migration branch of `definition_matches_baseline` ([lines 483–496](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L483-L496)). When `pre_mig07_clean = true` (`PRE_MIG07`), only `baseline_stage IN ('BOTH', 'PRE_MIG07_REPLACE', 'PRE_MIG07_DROP')` matches. Any `POST_MIG07` policy present before Migration 07 is flagged as `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07`). | **Verified in `Test Q.19`**: In clean `PRE_MIG07` state, the `POST_MIG07` `storage.objects` DELETE policy is rejected with `FAIL_UNSAFE_POLICY_DETECTED` (`UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07`, `flags = POST_MIG07_POLICY_ACTIVE_BEFORE_MIG07`). |
| **3. Non-invoices Storage bucket policy handling** | Unknown `storage.objects` policies scoped to a non-`invoices` bucket are never marked `PASS`; they return `audit_verdict = 'MANUAL_REVIEW_REQUIRED'` (`MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)`) so an operator must explicitly inspect them, while any `FOR ALL`, `PUBLIC`, or `invoices`-affecting unknown storage policy returns `FAIL_UNSAFE_POLICY_DETECTED`. | **Verified in `Test Q.12`**: Unknown `SELECT` policy on `bucket_id = 'avatars'` returns `MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)`. |
| **4. Helper function body & grant verification** | Section 5 ([lines 798–865](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql#L798-L865)) inspects `prosecdef`, `proowner`, `proconfig` (`search_path=public, pg_temp`), `has_function_privilege('public', oid, 'EXECUTE')`, and `pg_get_functiondef(p.oid)` via regex to automatically detect multi-branch downgrade regressions (such as `is_active` inside `NOT EXISTS (SELECT 1 FROM public.branches ...)` in `has_branch_access`, `enforce_operational_branch_id`, or `check_student_class_branch`). | **Verified in `Test Q.17`**: All 5 Migration 07 functions pass `PASS_FUNCTION_AUDIT`; injecting `is_active = true` into `has_branch_access` is caught with `FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY`. |

---

## 6. Task 4: Local Isolated PostgreSQL 16.15 Execution Results

All tests were executed against a disposable local PostgreSQL 16.15 database (`biztrack_test` in WSL 2) with zero connection to Supabase Production.

### 6.1 Summary of Executed Test Suites

| Suite | Script | Total Assertions | Passed | Failed | Execution Status |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **1. Migration 07 & Target Scope Backfill** | [supabase/07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql) | Pre-flight + Seeding + Backfill + Invariant | **PASS** | 0 | **EXECUTION VERIFIED** |
| **2. Role-Based RLS & Target Isolation Harness** | [supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) | **68 Test Cases** (`Tests 1.1` – `9.5`) | **68 / 68** | 0 | **EXECUTION VERIFIED** |
| **3. Pre-Rollback & Rollback Safety Guards** | [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql) + `scratch/test_rollback_guards.sql` | **5 Guard Checks** (`Tests 10.1` – `10.4` + `Test 9.5`) | **5 / 5** | 0 | **EXECUTION VERIFIED** |
| **4. Clean Rollback & Post-Rollback Verification** | [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql) + `scratch/verify_post_rollback.sql` | **5 Post-Rollback Checks** (`Tests 10.5` – `10.9`) | **5 / 5** | 0 | **EXECUTION VERIFIED** |
| **5. Phase 1Q Detector Test Suite** | [phase_1q_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1q_detector_test.sql) | **19 Detector Tests** (`Tests Q.1` – `Q.19`) | **19 / 19** | 0 | **EXECUTION VERIFIED** |

### 6.2 Actual Execution Output — Migration 07, 68-Test RLS Harness & Rollback Suite

```text
=== [4/8] Executing Migration 07 (supabase/07_multi_branch.sql — Target: 978d2b0c-6a2b-4c28-9000-71dc23f96781) ===
BEGIN
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch.sql:95: NOTICE:  Target business verified: PUSAT TUISYEN AKADEMIK MEGA (ID: 978d2b0c-6a2b-4c28-9000-71dc23f96781, Creator UID: d2b660bf-10d3-4d94-94ec-0b8f6e0908e6)
...
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch.sql:476: NOTICE:  Backfill complete for target business 978d2b0c-6a2b-4c28-9000-71dc23f96781: 1 classes, 1 students, 1 payments, 1 staff assigned to Pauh Jaya.
COMMIT

=== [5/8] Executing Role-Based RLS & Target Scope Test Harness (supabase/07_multi_branch_test.sql - 68 Test Cases) ===
BEGIN
NOTICE:  ============================================================
NOTICE:  STARTING BIZTRACK MIGRATION 07 ROLE-BASED TEST HARNESS (1M)
NOTICE:  ============================================================
NOTICE:  Privileged setup complete.
NOTICE:  Test 1.1 PASSED: Staff Alpha branches SELECT positive (Alpha=1) and negative (Beta=0).
...
NOTICE:  Test 8.6 PASSED: Scenario 6 (Single-tenant business full CRUD backward compatibility) verified.
NOTICE:  Test 9.1 PASSED: Confirmed target 978d2b0c-6a2b-4c28-9000-71dc23f96781 & Creator d2b660bf-10d3-4d94-94ec-0b8f6e0908e6 verified.
NOTICE:  Test 9.2 PASSED: Backfill strictly confined to 978d2b0c-6a2b-4c28-9000-71dc23f96781; protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad untouched.
NOTICE:  Test 9.3 PASSED: Target Creator (d2b660bf-10d3-4d94-94ec-0b8f6e0908e6) isolated from protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad.
NOTICE:  Test 9.4 PASSED: Protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad single-tenant operation & cross-business isolation verified.
NOTICE:  Test 9.5 PASSED: Rollback guard protects non-target workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad from accidental branch drop.
NOTICE:  ============================================================
NOTICE:  TEST HARNESS COMPLETE: 68 / 68 TEST CASES VERIFIED UNDER authenticated ROLE
NOTICE:  ============================================================
ROLLBACK

=== [6/8] Verifying Rollback Safety Guards against ACTUAL 07_multi_branch_rollback.sql ===
Verified: 07_multi_branch_rollback.sql aborted when secondary branch 'Kelisa Emas' existed:
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:143: ERROR:  Rollback Aborted: Multi-branch configuration or secondary branch data exists for business 978d2b0c-6a2b-4c28-9000-71dc23f96781 (1 secondary branches, 0 students, 0 classes, 0 payments, 0 users)...
NOTICE:  Test 10.1 PASSED: Target 978d2b0c-6a2b-4c28-9000-71dc23f96781 backfill verified; Protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad 100% untouched.
NOTICE:  Test 10.2 PASSED: Rollback safety guard rejected secondary branch configuration (Kelisa Emas) for 978d2b0c-6a2b-4c28-9000-71dc23f96781.
NOTICE:  Test 10.2b PASSED: Rollback safety guard rejected active secondary branch data (1 student, 1 class, 1 payment, 1 user in Kelisa Emas).
Verified: 07_multi_branch_rollback.sql aborted when unassigned Staff existed:
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:143: ERROR:  Rollback Aborted: Target business 978d2b0c-6a2b-4c28-9000-71dc23f96781 contains unassigned records (0 students, 0 classes, 0 payments, 1 staff users with NULL branch_id)...

=== [7/8] Executing Clean Unforced Rollback (supabase/07_multi_branch_rollback.sql) ===
BEGIN
psql:/mnt/c/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql:143: NOTICE:  Rollback safety checks passed successfully.
...
COMMIT

=== [8/8] Executing Post-Rollback Schema, Policy, Protected Workspace & Task 1 Verification ===
NOTICE:  Test 10.5 PASSED: public.branches table and all 4 branch_id columns removed.
NOTICE:  Test 10.6 PASSED: All 5 functions, 5 triggers, and 4 composite FKs cleanly removed.
NOTICE:  Test 10.7 PASSED: All original Migration 06 policies restored; zero leftover Migration 07 policies.
NOTICE:  Test 10.8 PASSED: Target (978d2b0c...), Protected (ea5bd26f...), and MK Venture data 100% intact.
NOTICE:  Test 10.9 PASSED: Post-rollback Task 1 Invoice PDF, Payments RLS & Protected Workspace isolation verified.
NOTICE:  ALL POST-ROLLBACK VERIFICATION CHECKS (10.1 - 10.9) PASSED
```

### 6.3 Actual Execution Output — Phase 1Q Detector Test Suite (`19 / 19 PASSED`) & Section 0 Output

```text
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  STARTING PHASE 1Q TARGET & RLS INVENTORY DETECTOR TEST SUITE
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.2 PASSED: Unknown permissive SELECT policy detected (UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.3 PASSED: Unknown permissive FOR ALL policy detected (UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.4 PASSED: Policy granted to PUBLIC detected (UNSAFE_POLICY_GRANTED_TO_PUBLIC).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.5 PASSED: Expected policy name changed to FOR ALL detected (UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.6 PASSED: Expected policy name changed to PUBLIC detected (UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.7 PASSED: Expected policy name with broad USING expression detected (UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.8 PASSED: Expected policy name with broad WITH CHECK expression detected (UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.9 PASSED: Unexpected & tampered business_users UPDATE policies detected.
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected.
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected (UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED (MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.13 PASSED: Missing required baseline policy detected by Section 3B.
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.14 PASSED: Expected policy name reused on wrong table detected.
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.15 PASSED: Partial/inconsistent migration state detected across 4 structural markers (FAIL_INCONSISTENT_MIGRATION_STATE).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.16 PASSED: Section 0 accurately classifies target 978d2b0c-6a2b-4c28-9000-71dc23f96781 (NORHANA ABDUL RANI) and protected workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad.
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.17 PASSED: Section 5 function-body auditor detects multi-branch downgrade regression (FAIL_MULTI_BRANCH_DOWNGRADE_VULNERABILITY).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.18 PASSED: Clean Pre-Migration 07 state (0/4 structural markers) recognized accurately (LEGACY_PRE_MIG07_FOR_ALL_PUBLIC_POLICY (DROPPED_BY_MIG07)).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  Test Q.19 PASSED: POST_MIG07 policy present before Migration 07 rejected as unsafe (UNSAFE_POST_MIG07_POLICY_PRESENT_BEFORE_MIG07, flags=POST_MIG07_POLICY_ACTIVE_BEFORE_MIG07).
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  PHASE 1Q DETECTOR TEST HARNESS COMPLETE: 19 / 19 TEST CASES PASSED
psql:/mnt/c/Users/user/BizTrack/phase_1q_detector_test.sql:1262: NOTICE:  ============================================================

             business_id              |        business_name        |     workspace_classification      |           creator_user_id            | creator_full_name  |         creator_profile_email          | matches_confirmed_target_identity | total_members | total_classes | total_students | total_payments 
--------------------------------------+-----------------------------+-----------------------------------+--------------------------------------+--------------------+----------------------------------------+-----------------------------------+---------------+---------------+----------------+----------------
 978d2b0c-6a2b-4c28-9000-71dc23f96781 | PUSAT TUISYEN AKADEMIK MEGA | PRODUCTION_TARGET                 | d2b660bf-10d3-4d94-94ec-0b8f6e0908e6 | NORHANA ABDUL RANI | akademikmega.admin@gmail.com           | t                                 |             3 |             1 |              1 |              1
 ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad | Akademik Mega               | PROTECTED_WORKSPACE_DO_NOT_MODIFY | a11c9c2b-364d-4aca-b6f1-90e9024c4a6e | Khairul Tajudin    | khairultajudin13@gmail.com             | f                                 |             1 |             1 |              1 |              1
 44ec5d67-7189-44ca-b12b-5420d8fea356 | PUSAT TUISYEN AKADEMIK MEGA | OTHER_NON_TARGET_WORKSPACE        | 6428ee90-21ea-4ad9-b2bc-02edc569844a | NORHANA ABDUL RANI | hanarani17@yahoo.com                   | f                                 |             1 |             0 |              0 |              0
 f126001a-7ce1-4ed4-819b-a82ebf3f826d | MK Venture                  | OTHER_NON_TARGET_WORKSPACE        | 2318bf65-3aac-4a98-bad8-04e3d64fb6d5 | MK Venture Test    | mkventuremakersolution+test1@gmail.com | f                                 |             1 |             1 |              1 |              1
(4 rows)
```

---

## 7. Complete List of Changed & Preserved Files

### 7.1 Updated / Created Files in Phase 1Q
1. [PHASE_1Q_TARGET_CORRECTION_AUDIT.md](file:///c:/Users/user/BizTrack/PHASE_1Q_TARGET_CORRECTION_AUDIT.md) *(Created — Phase 1Q Target Correction & Scope Audit Report)*
2. [supabase/07_multi_branch.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch.sql) *(Updated — Target `978d2b0c-6a2b-4c28-9000-71dc23f96781`, Creator `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`, Protected exclusion `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`, Section 4a `is_business_admin` ordering fix)*
3. [supabase/07_multi_branch_rollback.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_rollback.sql) *(Updated — Target `978d2b0c-6a2b-4c28-9000-71dc23f96781`, Check 0 Protected Workspace `ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad` guard)*
4. [supabase/07_multi_branch_test.sql](file:///c:/Users/user/BizTrack/supabase/07_multi_branch_test.sql) *(Updated — Added Section 11 `Tests 9.1` – `9.5`, total `68 / 68` assertions)*
5. [phase_1q_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1q_production_rls_inventory.sql) *(Created — Hardened read-only Production inventory with Section 0 target/protected scope check, 4-marker migration state, strict stage separation, and Section 5 function-body check)*
6. [phase_1q_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1q_detector_test.sql) *(Created — `19 / 19` detector assertions)*

### 7.2 Untouched Historical Artifacts Preserved
- [PHASE_1O_SECURITY_AUDIT.md](file:///c:/Users/user/BizTrack/PHASE_1O_SECURITY_AUDIT.md) *(Untouched)*
- [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql) *(Untouched)*
- [PHASE_1P_INVENTORY_AUDIT.md](file:///c:/Users/user/BizTrack/PHASE_1P_INVENTORY_AUDIT.md) *(Untouched)*
- [phase_1p_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1p_production_rls_inventory.sql) *(Untouched)*
- [phase_1p_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1p_detector_test.sql) *(Untouched)*

---

## 8. Final Readiness Statement for Separate Human Review

- **Local Verification Status**: All Phase 1Q deliverables have been statically audited and execution-verified on an isolated local PostgreSQL 16.15 instance (`68 / 68` RLS & target scope assertions, `10 / 10` pre-rollback, guard, clean rollback, and post-rollback assertions, and `19 / 19` Production RLS detector assertions).
- **Production Authorization Boundary**: Passing local tests **does not** authorize automatic execution against Supabase Production (`vzbazjzxonbkfpjljjdq`). No SQL has been executed against Production, no Production data has been modified, and no git commits or deployments have been performed. The Phase 1Q artifacts are now ready for independent human review prior to any read-only Production inventory run (`phase_1q_production_rls_inventory.sql`).
