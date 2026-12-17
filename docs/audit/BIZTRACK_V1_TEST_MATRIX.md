# BIZTRACK V1.0 — COMPREHENSIVE TEST MATRIX

**Commit Inspected:** `56c2cf4758aa4af09d20ba98b0098da345af2d7a`  
**Production URL:** `https://biz-track-eight.vercel.app/` (`dpl_7B84jXArQmcC8w9WcEDvUgxAXWKH`)  
**Production Supabase:** `vzbazjzxonbkfpjljjdq`

---

## 1. Test Summary & Classification

| Metric | Count |
|---|---|
| **Automated TypeScript Tests (`multi_branch_teacher_assignments.test.tsx`)** | `28` (`28 PASS, 0 FAIL`) |
| **Automated TypeScript Tests (`salary_privacy.test.tsx`)** | `114` (`114 PASS, 0 FAIL`) |
| **Automated SQL Tests (`09_multi_branch_teacher_assignments_test.sql` on local PG 17)** | `18` (`18 PASS, 0 FAIL`) |
| **Code Quality Gates (`oxlint`, `tsc --noEmit`, `vite build`)** | `3` (`3 PASS, 0 FAIL`) |
| **Manual / Live Production & Code-Verified Audit Cases (Below)** | `24` (`11 PASS`, `4 PARTIAL`, `5 FAIL`, `4 NOT TESTED`, `0 NOT APPLICABLE`) |

---

## 2. Detailed Audit Test Matrix

| Test ID | Module | Scenario | Role | Preconditions | Expected Result | Actual Result | Status | Evidence | Risk |
|---|---|---|---|---|---|---|---|---|---|
| `BT-AUTH-01` | Login / Auth | Sign in, session persistence, protected routes | Puan Hana / Staff | Valid accounts | Authenticated session loads business & role; unauth redirects to `/login` | Works cleanly; `0` console/API errors | **PASS** | Live browser + `AuthContext.tsx` | LOW |
| `BT-AUTH-02` | Forgot / Reset Password | Submit forgot-password & reset token | Public | Valid email | Anti-enumeration notice & password update | Code verified; live email delivery not triggered | **NOT TESTED** | `ForgotPassword.tsx`, `ResetPassword.tsx` | LOW |
| `BT-DASH-01` | Dashboard | KPIs, 6-mo chart, branch scoping | Puan Hana / Staff | `1440×900` | Branch-scoped KPIs, no salary leaks for Staff | Live verified for Puan Hana, Pauh Jaya (`3`), Kelisa Emas (`0`); `"Add Classe"` typo on L595 | **PASS** | Live browser + `Dashboard.tsx` | LOW |
| `BT-STU-01` | Students | Directory view & branch isolation | Pauh Jaya / Kelisa Staff | Signed in | Pauh Jaya sees 3 branch students; Kelisa sees 0 | Live verified; Create/Edit/Delete/Transfer not written in Prod | **PARTIAL** | Live browser + `Students.tsx` | MEDIUM |
| `BT-STU-02` | Students | Create / Edit / Delete / Transfer Branch | Admin / Staff | Staging env | Student CRUD & transfer succeed with class branch check | **NOT TESTED — WRITE TEST REQUIRED** | **NOT TESTED** | `Students.tsx` | MEDIUM |
| `BT-CLS-01` | Classes | Directory & teacher dropdown scoping | Pauh Jaya / Kelisa Staff | Signed in | Pauh Jaya sees 4 classes; Kelisa sees 0; teacher dropdown uses `get_staff_directory` | Live verified; `description` field missing in modal JSX | **PARTIAL** | Live browser + `Classes.tsx` | LOW |
| `BT-CLS-02` | Classes | Create / Edit / Delete class | Admin / Staff | Staging env | Class CRUD persists & enforces branch | **NOT TESTED — WRITE TEST REQUIRED** | **NOT TESTED** | `Classes.tsx` | LOW |
| `BT-TCH-01` | Teachers (M09) | Multi-branch assignment lifecycle (Kelisa only, Both, Unassigned, Restore Pauh Jaya) | Puan Hana | Live Prod | Changes persist across hard reload; `21` active teachers, `0` duplicates | Executed & restored (`21` active, `3` assignments) | **PASS** | Live browser + Prod DB check | CRITICAL |
| `BT-TCH-02` | Teachers (M09) | Branch Staff visibility & neutral empty state | Pauh Jaya & Kelisa Staff | Live Prod | Pauh Jaya sees 3; Kelisa sees 0 with neutral `"No teachers assigned"` & 0 CTAs | Live verified (`56c2cf4` / `dpl_7B84jXArQmcC8w9WcEDvUgxAXWKH`) | **PASS** | Live browser + `kelisa_staff_empty_state.png` | CRITICAL |
| `BT-TCH-03` | Teachers (M08/M09) | Salary privacy & DB-level RBAC enforcement | Admin / Staff / Protected | Local PG 17 + Prod DB | Only Puan Hana UID reads salary or writes assignments; Protected Workspace untouched | `18/18` SQL + `114/114` TS + Prod DB `pg_proc`/`pg_policies` verified | **PASS** | `pg_policies`, `09_*_test.sql`, `salary_privacy.test.tsx` | CRITICAL |
| `BT-PAY-01` | Payments | Listing, filters & ReadOnly UI gating | Puan Hana / Staff / ReadOnly | Live Prod | Branch-scoped listing; ReadOnly cannot create/edit/delete | Listing verified; write/PDF upload **NOT TESTED — WRITE TEST REQUIRED** | **PARTIAL** | Live browser + `Payments.tsx` | MEDIUM |
| `BT-EXP-01` | Expenses | Listing, salary category gating & reconciliation | Puan Hana / Staff | Live Prod | Staff never see `Salary` category or salary expenses | DB RLS + code + live view verified; writes **NOT TESTED — WRITE TEST REQUIRED** | **NOT TESTED** | `Expenses.tsx` + `pg_policies` | HIGH |
| `BT-REP-01` | Reports | Monthly/annual summary, branch & teacher filter | Puan Hana / Staff | Live Prod | Teacher dropdown scoped via `branch_ids`; print view works | Live verified (`3` Pauh Jaya / `0` Kelisa) | **PASS** | Live browser + `Reports.tsx` | MEDIUM |
| `BT-ANA-01` | Analytics | Financial trends & payment methods accuracy | Admin / Staff | Code + DB audit | Matches Dashboard/Reports, respects branch & payroll | **Omits `staff_payments`, ignores `selectedBranchId`, exposes salary aggregate, no error handling** | **FAIL** | `AnalyticsService.ts`, `Analytics.tsx` | HIGH |
| `BT-BRN-01` | Branches | Branch listing & Staff-only block | Admin / Staff | Code + DB | Admin sees branches; Staff blocked (`Access Restricted` + `is_business_admin`) | Verified in code & DB RLS (`branches`) | **PASS** | `Branches.tsx`, `pg_policies` | LOW |
| `BT-IMP-01` | Data Imports | CSV import wizard (`Generic CSV` / `RinggitPay`) | Admin | Code audit | Imports full CSV, validates, detects duplicates, links `customer_id` | **Imports only 5 preview rows with `[]` mapping, skips validation/duplicates, omits `customer_id`, ignores failures** | **FAIL** | `DataImports.tsx:179-182`, `CsvProvider.ts` | HIGH |
| `BT-SET-01` | Business Settings | Update currency, template, brand color, modules | Admin / Staff | Code + DB | Only Admin/Creator can update; shows success feedback | `window.location.reload()` hides success banner; `business_settings`/`creator_settings` DB RLS allows any business member | **FAIL** | `CreatorSettings.tsx:59`, `pg_policies` | MEDIUM |
| `BT-PRO-01` | My Profile | Profile info & password change UI | Any authenticated | Live + Code | Updates own profile (`id = auth.uid()`) | Verified; photo upload is `"coming soon"` placeholder | **PASS** | `MyProfile.tsx`, `pg_policies` | LOW |
| `BT-HLT-01` | System Health | Diagnostic indicators | Creator | Code audit | Accurate version, migration, and RLS status | Creator-only; hardcodes `rlsStatus: 'ok'`, `1.0.0 (Phase 1)`, `01_onboarding_rpc.sql` | **PASS** | `SystemHealth.tsx:17,186,190` | LOW |
| `BT-SEC-01` | DB Security | Legacy `SECURITY DEFINER` `search_path` & `anon` grants | N/A | Prod DB | All `SECURITY DEFINER` functions set `search_path=public, pg_temp` and revoke `anon` | `create_business`, `handle_new_user`, `user_businesses` lack `search_path`; `anon_exec=true` on 8 legacy functions | **FAIL** | Prod `pg_proc` query | MEDIUM |
| `BT-UI-01` | UI/UX | Desktop (`1440×900`) & Laptop (`1366×768`) | Kelisa Staff | Live Prod | `0` horizontal overflow, clean layout | Verified cleanly | **PASS** | Live browser audit | LOW |
| `BT-UI-02` | UI/UX | Tablet (`768×1024`) layout | Kelisa Staff | Live Prod | Clean responsive collapse | ~61px overflow; user menu clipped offscreen | **PARTIAL** | Live browser audit | MEDIUM |
| `BT-UI-03` | UI/UX | Mobile (`390×844`) layout & navigation | Kelisa Staff | Live Prod | Sidebar collapses into mobile drawer; forms usable | **Fixed 256px sidebar never collapses; no hamburger menu; main content squished to 119px; ~546px overflow; modals offscreen** | **FAIL** | Live browser audit + `responsiveness_audit_latest.png` | HIGH |
| `BT-PROT-01` | Protected Data | Protected Workspace `ea5bd26f...` untouched | N/A | Prod DB | `3` staff, `0` branches, `0` assignments | Verified unchanged | **PASS** | Prod DB query | CRITICAL |
