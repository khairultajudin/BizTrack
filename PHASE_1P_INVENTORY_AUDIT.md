# BizTrack — Phase 1P: Production RLS Inventory Detector Hardening & Audit Report

**Date:** 2026-11-06  
**Project:** BizTrack — Task 2 Multi-Branch Management (RM350 Package)  
**Repository:** `https://github.com/khairultajudin/BizTrack`  
**Target Business:** `Akademik Mega` (`ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad`)

---

## 1. Confirmed Finding in Phase 1O Inventory Script

### Vulnerability Identified in [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql) (Preserved as Audit Artifact)

In [phase_1o_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1o_production_rls_inventory.sql#L61-L114), Section 3 (`UNKNOWN LEGACY POLICY & OR-BYPASS CONFLICT DETECTOR`) evaluated policies primarily by `policyname`:

```sql
WHEN policyname NOT IN (
  'Business members can view branches',
  'Business admins can manage branches',
  ...
)
  THEN 'UNKNOWN_POLICY_REQUIRES_REVIEW'
ELSE 'EXPECTED_POLICY'
```

**Why This Was Insufficient (Confirmed Finding):**
1. **Trusted Name Without Definition Verification:** If an existing Production policy reused an expected `policyname` (e.g., `"Business members can view students"` on `public.customers`), Section 3 classified it as `EXPECTED_POLICY` without inspecting whether its `cmd` had been changed to `ALL`, its `roles` had been broadened to `{public}`, its `permissive` mode had been altered, or its `USING` (`qual`) / `WITH CHECK` (`with_check`) expressions had been broadened (e.g., `USING (true)` or missing `has_branch_access(...)`).
2. **Unsafe Default-Allow Fallback (`ELSE 'EXPECTED_POLICY'`):** Any policy not matching the explicit negative checks fell into `ELSE 'EXPECTED_POLICY'` rather than defaulting to `MANUAL_REVIEW_REQUIRED`.
3. **Table-Mismatch Blindness on `NOT IN (...)`:** A policy reusing an expected name on the wrong table (e.g., `"Business members can view branches"` created on `public.customers`) bypassed the `policyname NOT IN (...)` check and fell into `ELSE 'EXPECTED_POLICY'`.

---

## 2. Phase 1P Detector Hardening Architecture ([phase_1p_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1p_production_rls_inventory.sql))

### 2.1 Complete 8-Tuple Definition Matching (Default-Deny)

Section 3A of [phase_1p_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1p_production_rls_inventory.sql#L58-L492) replaces name-based matching with a **Complete 8-Tuple Baseline Catalog** (`approved_policy_catalog`) and a **Default-Deny (`ELSE 'MANUAL_REVIEW_REQUIRED'`)** classification engine.

Every live policy in `pg_policies` across `public.branches`, `public.business_users`, `public.customers`, `public.groups`, `public.payments`, and `storage.objects` is evaluated against all 8 attributes simultaneously:
1. `schemaname`
2. `tablename`
3. `policyname`
4. `permissive` (`'PERMISSIVE'` vs `'RESTRICTIVE'`)
5. `roles` (`name[]`, e.g., `{authenticated}` vs `{public}`)
6. `cmd` (`'SELECT'`, `'INSERT'`, `'UPDATE'`, `'DELETE'`, `'ALL'`)
7. Normalized `USING` expression (`qual_norm`)
8. Normalized `WITH CHECK` expression (`with_check_norm`)

`definition_matches_baseline` evaluates to `true` **if and only if all 8 attributes match the approved baseline for the active migration stage**.

### 2.2 Explicit Inspection Columns Exposed in Section 3A Output

| Column | Type | Purpose |
| :--- | :--- | :--- |
| `is_permissive` | ` boolean` | Explicitly tests `permissive = 'PERMISSIVE'` (`false` when `'RESTRICTIVE'`). |
| `is_for_all` | `boolean` | Explicitly tests `cmd = 'ALL'`. |
| `grants_to_public` | `boolean` | Explicitly tests `'public'::name = ANY(roles)`. |
| `is_business_users_write` | `boolean` | Explicitly tests `schemaname = 'public' AND tablename = 'business_users' AND cmd IN ('ALL', 'INSERT', 'UPDATE', 'DELETE')`. |
| `is_known_policy_name` | `boolean` | True only if `(schemaname, tablename, policyname)` exists in `approved_policy_catalog`. |
| `definition_matches_baseline` | `boolean` | True only if all 8 attributes match the stage-appropriate baseline row. |
| `audit_verdict` | `text` | Top-level gate verdict: `PASS_EXPECTED_BASELINE`, `PASS_PRE_MIG07_LEGACY_TO_DROP`, `FAIL_UNSAFE_POLICY_DETECTED`, or `MANUAL_REVIEW_REQUIRED`. |
| `audit_classification` | `text` | Granular diagnostic classification code. |
| `violation_flags` | `text` | Semicolon-delimited list of every individual mismatch/risk flag triggered by the policy (`NONE` only when `definition_matches_baseline = true`). |

### 2.3 Section 3B — Missing Baseline Policy Detector

In addition to inspecting existing policies, Section 3B ([phase_1p_production_rls_inventory.sql](file:///c:/Users/user/BizTrack/phase_1p_production_rls_inventory.sql#L494-L556)) performs a reverse `LEFT JOIN` from `required_stage_policies` to `pg_policies` so that if any required policy (such as `"Restrict business_users updates to admins"`) has been dropped or omitted, it is explicitly reported as `MISSING_REQUIRED_BASELINE_POLICY`.

---

## 3. Local Isolated Detector Verification ([phase_1p_detector_test.sql](file:///c:/Users/user/BizTrack/phase_1p_detector_test.sql))

The hardened detector was executed against the local disposable PostgreSQL 16.15 database (`biztrack_test` in WSL 2 `Ubuntu-24.04`) using real `CREATE POLICY` / `DROP POLICY` statements inside a rolled-back transaction.

### 3.1 Summary of Executed Detector Test Cases (15 / 15 Passed)

| Test ID | Scenario / Policy Tested | Expected Detector Verdict & Classification | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- |
| **P.1** | **Positive:** All 21 Post-Migration 07 expected policies with exact definitions | `21/21` `PASS_EXPECTED_BASELINE`, `definition_matches_baseline = true`, `0` unsafe, `0` missing in Section 3B | `21/21` `PASS_EXPECTED_BASELINE`, `0` unsafe, `0` missing | **PASS** |
| **P.2** | **Negative:** Unknown permissive `SELECT` policy (`"Temp debug view students"` on `public.customers`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY` (`flags=UNKNOWN_POLICY_NAME`) | Exact match | **PASS** |
| **P.3** | **Negative:** Unknown permissive `FOR ALL` policy (`"Emergency admin all access"` on `public.payments`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY` (`flags=UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND`) | Exact match | **PASS** |
| **P.4** | **Negative:** Policy granted to `PUBLIC` (`"Public read branches"` on `public.branches`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_POLICY_GRANTED_TO_PUBLIC` (`flags=UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE`) | Exact match | **PASS** |
| **P.5** | **Negative:** Expected policy name (`"Business members can view students"`) changed from `FOR SELECT` to `FOR ALL` | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL` (`flags=CMD_MISMATCH(expected=SELECT,actual=ALL); WITH_CHECK_EXPRESSION_MISMATCH; BROAD_FOR_ALL_COMMAND`) | Exact match | **PASS** |
| **P.6** | **Negative:** Expected policy name (`"Business members can view students"`) changed from `TO authenticated` to `TO public` | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC` (`flags=ROLES_MISMATCH(expected={authenticated},actual={public}); GRANTED_TO_PUBLIC_ROLE`) | Exact match | **PASS** |
| **P.7** | **Negative:** Expected policy name (`"Business members can view students"`) with unexpectedly broad `USING` expression (`business_id IN (SELECT public.user_businesses())`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH` (`flags=USING_EXPRESSION_MISMATCH`) | Exact match | **PASS** |
| **P.8** | **Negative:** Expected policy name (`"Business write users can insert students"`) with unexpectedly broad `WITH CHECK (true)` | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH` (`flags=WITH_CHECK_EXPRESSION_MISMATCH`) | Exact match | **PASS** |
| **P.9a** | **Negative:** Unexpected `business_users` `UPDATE` policy (`"Users can update own membership"`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY` (`flags=UNKNOWN_POLICY_NAME; UNAUTHORIZED_BUSINESS_USERS_WRITE`) | Exact match | **PASS** |
| **P.9b** | **Negative:** Expected `business_users` `UPDATE` policy (`"Admins can update business user branch and role"`) tampered to `USING (user_id = auth.uid())` | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_BUSINESS_USERS_WRITE_POLICY_TAMPERED` (`flags=USING_EXPRESSION_MISMATCH; WITH_CHECK_EXPRESSION_MISMATCH; UNAUTHORIZED_BUSINESS_USERS_WRITE`) | Exact match | **PASS** |
| **P.10a** | **Negative:** Unexpected `RESTRICTIVE` policy (`"Lockdown student reads to admins only"` on `public.customers`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY` (`flags=UNKNOWN_POLICY_NAME; UNEXPECTED_RESTRICTIVE_POLICY`) | Exact match | **PASS** |
| **P.10b** | **Negative:** Expected `PERMISSIVE` policy (`"Business members can view students"`) changed to `AS RESTRICTIVE` | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_CHANGED_TO_RESTRICTIVE` (`flags=PERMISSIVE_MISMATCH(expected=PERMISSIVE,actual=RESTRICTIVE); UNEXPECTED_RESTRICTIVE_POLICY`) | Exact match | **PASS** |
| **P.11** | **Negative:** Stale legacy policy (`"Users can access data in their business"`) surviving on `public.customers` after Migration 07 | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07` | Exact match | **PASS** |
| **P.12** | **Uncertain Policy (`MANUAL_REVIEW_REQUIRED`):** Non-`invoices` bucket policy (`"Users can view avatars bucket"` on `storage.objects`) | `MANUAL_REVIEW_REQUIRED` / `MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)` | Exact match | **PASS** |
| **P.13** | **Negative (Section 3B):** Required restrictive policy (`"Restrict business_users updates to admins"`) dropped | Detected by Section 3B with `presence_status = 'MISSING_REQUIRED_BASELINE_POLICY'` | Exact match | **PASS** |
| **P.14** | **Negative:** Expected policy name (`"Business members can view branches"`) reused on wrong table (`public.customers`) | `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY` (`flags=UNKNOWN_POLICY_NAME; REUSED_EXPECTED_NAME_ON_WRONG_TABLE`) | Exact match | **PASS** |
| **P.15** | **Positive & Negative (Pre-Migration 07 State):** Legacy `"Users can access data in their business"` before `public.branches` exists vs tampered `USING (true)` | Untampered: `PASS_PRE_MIG07_LEGACY_TO_DROP`; Tampered `USING (true)`: `FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH` | Exact match | **PASS** |

---

### 3.2 Verbatim Test Execution Output (PostgreSQL 16.15)

```text
BEGIN
CREATE VIEW
CREATE VIEW
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  STARTING PHASE 1P RLS INVENTORY DETECTOR TEST SUITE
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.1 PASSED: Correct expected policy definitions verified (21/21 exact 8-tuple matches, 0 unsafe, 0 missing).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.2 PASSED: Unknown permissive SELECT policy detected (UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY, flags=UNKNOWN_POLICY_NAME).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.3 PASSED: Unknown permissive FOR ALL policy detected (UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY, flags=UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.4 PASSED: Policy granted to PUBLIC detected (UNSAFE_POLICY_GRANTED_TO_PUBLIC, flags=UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.5 PASSED: Expected policy name changed to FOR ALL detected (UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL, flags=CMD_MISMATCH(expected=SELECT,actual=ALL); WITH_CHECK_EXPRESSION_MISMATCH; BROAD_FOR_ALL_COMMAND).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.6 PASSED: Expected policy name changed to PUBLIC detected (UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC, flags=ROLES_MISMATCH(expected={authenticated},actual={public}); GRANTED_TO_PUBLIC_ROLE).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.7 PASSED: Expected policy name with unexpectedly broad USING expression detected (UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH, flags=USING_EXPRESSION_MISMATCH).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.8 PASSED: Expected policy name with unexpectedly broad WITH CHECK expression detected (UNSAFE_EXPECTED_POLICY_WITH_CHECK_EXPRESSION_MISMATCH, flags=WITH_CHECK_EXPRESSION_MISMATCH).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.9 PASSED: Unexpected & tampered business_users UPDATE policies detected (P.9a & P.9b).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.10 PASSED: Unexpected & mode-changed RESTRICTIVE policies detected (P.10a & P.10b).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.11 PASSED: Stale legacy FOR ALL TO public policy surviving after Migration 07 detected (UNSAFE_LEGACY_FOR_ALL_PUBLIC_POLICY_SURVIVED_MIG07).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.12 PASSED: Uncertain non-invoices storage policy returned MANUAL_REVIEW_REQUIRED (MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.13 PASSED: Missing required baseline policy detected by Section 3B.
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.14 PASSED: Expected policy name reused on wrong table detected (UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY, flags=UNKNOWN_POLICY_NAME; REUSED_EXPECTED_NAME_ON_WRONG_TABLE).
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  Test P.15 PASSED: Pre-Migration 07 legacy baseline and tampered pre-migration policy detection verified.
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  ============================================================
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  PHASE 1P DETECTOR TEST HARNESS COMPLETE: 15 / 15 TEST CASES PASSED
psql:/mnt/c/Users/user/BizTrack/phase_1p_detector_test.sql:1014: NOTICE:  ============================================================
```

### 3.3 Verbatim Detector Result Table with Simultaneously Injected Unsafe Policies

```text
 schemaname |   tablename    |                    policyname                     | permissive  |      roles      |  cmd   | is_permissive | is_for_all | grants_to_public | is_business_users_write | is_known_policy_name | definition_matches_baseline |        audit_verdict        |                           audit_classification                           |                                         violation_flags                                         
------------+----------------+---------------------------------------------------+-------------+-----------------+--------+---------------+------------+------------------+-------------------------+----------------------+-----------------------------+-----------------------------+--------------------------------------------------------------------------+-------------------------------------------------------------------------------------------------
 public     | branches       | Public read branches                              | PERMISSIVE  | {public}        | SELECT | t             | f          | t                | f                       | f                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_POLICY_GRANTED_TO_PUBLIC                                          | UNKNOWN_POLICY_NAME; GRANTED_TO_PUBLIC_ROLE
 public     | business_users | Users can update own membership                   | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | t                       | f                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_UNEXPECTED_BUSINESS_USERS_WRITE_POLICY                            | UNKNOWN_POLICY_NAME; UNAUTHORIZED_BUSINESS_USERS_WRITE
 public     | customers      | Business members can view students                | PERMISSIVE  | {authenticated} | ALL    | t             | t          | f                | f                       | t                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_EXPECTED_POLICY_CHANGED_TO_FOR_ALL                                | CMD_MISMATCH(expected=SELECT,actual=ALL); WITH_CHECK_EXPRESSION_MISMATCH; BROAD_FOR_ALL_COMMAND
 public     | customers      | Lockdown student reads to admins only             | RESTRICTIVE | {authenticated} | SELECT | f             | f          | f                | f                       | f                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_UNEXPECTED_RESTRICTIVE_POLICY                                     | UNKNOWN_POLICY_NAME; UNEXPECTED_RESTRICTIVE_POLICY
 public     | customers      | Temp debug view students                          | PERMISSIVE  | {authenticated} | SELECT | t             | f          | f                | f                       | f                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_UNKNOWN_PERMISSIVE_SELECT_POLICY                                  | UNKNOWN_POLICY_NAME
 public     | groups         | Business members can view classes                 | PERMISSIVE  | {public}        | SELECT | t             | f          | t                | f                       | t                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_EXPECTED_POLICY_CHANGED_TO_PUBLIC                                 | ROLES_MISMATCH(expected={authenticated},actual={public}); GRANTED_TO_PUBLIC_ROLE
 public     | payments       | Business members can view payments                | PERMISSIVE  | {authenticated} | SELECT | t             | f          | f                | f                       | t                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH                         | USING_EXPRESSION_MISMATCH
 public     | payments       | Emergency admin all access                        | PERMISSIVE  | {authenticated} | ALL    | t             | t          | f                | f                       | f                    | f                           | FAIL_UNSAFE_POLICY_DETECTED | UNSAFE_UNKNOWN_PERMISSIVE_FOR_ALL_POLICY                                 | UNKNOWN_POLICY_NAME; BROAD_FOR_ALL_COMMAND
 storage    | objects        | Users can view avatars bucket                     | PERMISSIVE  | {authenticated} | SELECT | t             | f          | f                | f                       | f                    | f                           | MANUAL_REVIEW_REQUIRED      | MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)                     | UNKNOWN_POLICY_NAME
 public     | branches       | Business admins can manage branches               | PERMISSIVE  | {authenticated} | ALL    | t             | t          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | branches       | Business members can view branches                | PERMISSIVE  | {authenticated} | SELECT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | business_users | Admins can update business user branch and role   | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | t                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | business_users | Restrict business_users updates to admins         | RESTRICTIVE | {authenticated} | UPDATE | f             | f          | f                | t                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | business_users | Users can view users in their business            | PERMISSIVE  | {public}        | SELECT | t             | f          | t                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY (MIG03_SELECT_PUBLIC_ROLE_WITH_AUTH_UID_FILTER) | NONE
 public     | customers      | Business write users can delete students          | PERMISSIVE  | {authenticated} | DELETE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | customers      | Business write users can insert students          | PERMISSIVE  | {authenticated} | INSERT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | customers      | Business write users can update students          | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | groups         | Business write users can delete classes           | PERMISSIVE  | {authenticated} | DELETE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | groups         | Business write users can insert classes           | PERMISSIVE  | {authenticated} | INSERT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | groups         | Business write users can update classes           | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | payments       | Business write users can delete payments          | PERMISSIVE  | {authenticated} | DELETE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | payments       | Business write users can insert payments          | PERMISSIVE  | {authenticated} | INSERT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 public     | payments       | Business write users can update payments          | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 storage    | objects        | Business users can view their business invoices   | PERMISSIVE  | {authenticated} | SELECT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 storage    | objects        | Business write users can delete business invoices | PERMISSIVE  | {authenticated} | DELETE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 storage    | objects        | Business write users can update business invoices | PERMISSIVE  | {authenticated} | UPDATE | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
 storage    | objects        | Business write users can upload business invoices | PERMISSIVE  | {authenticated} | INSERT | t             | f          | f                | f                       | t                    | t                           | PASS_EXPECTED_BASELINE      | EXPECTED_BASELINE_POLICY                                                 | NONE
(27 rows)
```

---

## 4. Known Limitations & Cases Requiring Manual Operator Review

1. **Syntactically Different But Semantically Equivalent SQL Expressions (`FAIL_UNSAFE_POLICY_DETECTED` False Positive — Never False Negative):**
   - `pg_policies` exposes `pg_get_expr(pol.polqual, pol.polrelid)`, which decompiles PostgreSQL's internal parse tree. Our detector normalizes whitespace and optional `public.` schema prefixes.
   - However, if a policy in Production was manually created with a different role array order (e.g., `ARRAY['Admin', 'Creator', 'Staff']` instead of `ARRAY['Creator', 'Admin', 'Staff']`) or different table alias (e.g., `FROM business_users b` instead of `FROM business_users bu`), `qual_norm = expected_qual_norm` will evaluate to `false`.
   - **Behavior:** The detector errs on the side of caution (`FAIL_UNSAFE_POLICY_DETECTED` / `UNSAFE_EXPECTED_POLICY_USING_EXPRESSION_MISMATCH`) and prints `actual_using_expression` alongside `expected_using_normalized` so a human operator can inspect the diff. It will **never** silently pass an unrecognized expression.
2. **Non-`invoices` Bucket Policies on `storage.objects` (`MANUAL_REVIEW_REQUIRED`):**
   - Because `storage.objects` is shared across all Supabase Storage buckets in a project, Production may contain policies created for other buckets (e.g., `bucket_id = 'avatars'` or `bucket_id = 'logos'`).
   - If a policy on `storage.objects` is `PERMISSIVE`, not `FOR ALL`, not granted to `public`, and contains a `bucket_id = ...` clause that does not reference `invoices`, the detector classifies it as `MANUAL_REVIEW_REQUIRED (NON_INVOICES_STORAGE_POLICY)`. The operator must manually verify that its `USING` / `WITH CHECK` expression cannot match `bucket_id = 'invoices'` (for example, ensuring there is no `OR` precedence bug such as `bucket_id = 'avatars' OR auth.role() = 'authenticated'`).
3. **Helper Function Body Tampering (Requires Section 5 Inspection):**
   - Section 3A verifies that policies on `customers`, `groups`, `payments`, `branches`, and `business_users` call `has_branch_access(...)`, `is_business_admin(...)`, and `user_businesses()`.
   - If a policy calls the expected function name, Section 3A alone cannot see inside the PL/pgSQL body of `has_branch_access()`. Therefore, the operator must also review **Section 4** (triggers), **Section 5** (`SECURITY DEFINER` function owners, `search_path`, and ACLs), and `pg_get_functiondef()` if any helper function was modified outside Migration 07.
4. **Legacy Migration 03 `Users can view users in their business` Role Scope:**
   - In `03_master_schema_fix.sql`, `"Users can view users in their business"` on `public.business_users` was created without `TO authenticated` (`roles = {public}`), relying on `user_businesses()` (`WHERE user_id = auth.uid()`) to return zero rows for unauthenticated callers.
   - Section 3A explicitly sets `grants_to_public = true` on this row and labels it `EXPECTED_BASELINE_POLICY (MIG03_SELECT_PUBLIC_ROLE_WITH_AUTH_UID_FILTER)` so the operator has full visibility into this inherited Migration 03 attribute.
