# BIZTRACK V1.0 — PROJECT STATUS & READINESS SUMMARY

**Audit Date:** 15 November 2026  
**Production URL:** `https://biz-track-eight.vercel.app/`  
**Deployment:** `dpl_7B84jXArQmcC8w9WcEDvUgxAXWKH` (`56c2cf4758aa4af09d20ba98b0098da345af2d7a`)  
**Verdict:** **READY WITH DOCUMENTED LIMITATIONS** *(for Desktop/Laptop daily tuition-centre operations by Puan Hana and Branch Staff; Mobile/Analytics/CSV Import require fixes before use)*

### Reconciled Verification Totals

| Verification Suite | Total | Breakdown |
|---|---|---|
| **Automated TypeScript Tests (`multi_branch_teacher_assignments.test.tsx`)** | `28` | `28 PASS, 0 FAIL` |
| **Automated TypeScript Tests (`salary_privacy.test.tsx`)** | `114` | `114 PASS, 0 FAIL` |
| **Automated SQL Tests (`09_multi_branch_teacher_assignments_test.sql`, local PG 17)** | `18` | `18 PASS, 0 FAIL` |
| **Code Quality Gates (`oxlint`, `tsc --noEmit`, `vite build`)** | `3` | `3 PASS, 0 FAIL` |
| **Manual / Live Production & Code-Verified Audit Scenarios (`BT-*`)** | `24` | `11 PASS`, `4 PARTIAL`, `5 FAIL`, `4 NOT TESTED`, `0 NOT APPLICABLE` |

---

## 1. What BizTrack Currently Offers

BizTrack is a multi-branch tuition-centre and business management web application built on React 19, TypeScript, Vite, Supabase (PostgreSQL 17 with RLS & `SECURITY DEFINER` RPCs), and Vercel. It provides:
- **Core Operations:** Dashboard, Students (with class assignment, branch transfer, and invoice PDF history), Classes, Teachers (with Migration 09 multi-branch assignments), and Branches.
- **Finance & Reporting:** Student Payments (with 5 MB private PDF invoice attachments), Operational Expenses, Financial Reports (with print support), and Historical Payroll Reconciliation.
- **Administration & Account:** Login / Password Recovery, Business Settings, and My Profile.

---

## 2. What Is Working Well

- **Migration 08 (Salary Privacy) & Migration 09 (Multi-Branch Teacher Assignments):** Verified end-to-end in local PostgreSQL 17 (`18/18` SQL tests), automated TypeScript suites (`114/114` salary privacy, `28/28` multi-branch UI tests), and live Production (`vzbazjzxonbkfpjljjdq`).
  - Puan Hana (`d2b660bf-10d3-4d94-94ec-0b8f6e0908e6`) can assign any teacher to Pauh Jaya only, Kelisa Emas only, both branches, or unassigned without creating duplicate teacher profiles.
  - Branch Staff (`akademikmega.pauhjaya`, `akademikmega.kelisaemas`) see only teachers assigned to their own branch, see a neutral empty state when 0 teachers are assigned, and cannot view salary fields or modify assignments.
- **Desktop & Laptop Experience (`1440×900` & `1366×768`):** Clean layout, `0` console errors, `0` failed API calls.
- **Authoritative Financial Reporting (`Dashboard` & `Reports`):** Accurately combines Paid collections, non-salary expenses, authoritative `staff_payments`, and confirmed standalone salary expenses without double-counting.

---

## 3. What Needs Improvement & Key Risks

| Severity | Area | Finding | Impact on Daily Operations |
|---|---|---|---|
| **HIGH** | **Mobile Responsiveness (`390×844`)** | Fixed `256px` sidebar does not collapse on mobile and has no hamburger drawer; `<main>` is crushed to `119px` and modals push offscreen (Tablet `768×1024` also clips Topbar user menu by ~61px). | **Use Desktop or Laptop (`>= 1280px`)** for daily operations; mobile browsers are currently unusable for data entry. |
| **HIGH** | **Data Imports (`/data-imports`)** | Wizard submits only the 5 preview rows with empty mapping `[]`, skips validation & duplicate checks, omits required `customer_id`, and reports success even on failure. | **Do not use CSV Import** in Production; record students and payments through the standard forms. |
| **HIGH** | **Analytics (`/analytics`)** | `AnalyticsService` ignores `selectedBranchId`, omits `staff_payments` (teacher payroll), ignores `salary_reconciliation_status`, and ignores `month` in payment methods. | **Use Dashboard & Reports** for accurate branch and net-profit figures, not Analytics. |
| **MEDIUM** | **Database Hardening** | `business_settings`, `creator_settings`, and `import_history` use broad `user_businesses()` RLS; 3 legacy `SECURITY DEFINER` functions lack `SET search_path` and 8 allow `anon` `EXECUTE`. | Low immediate risk with trusted staff, but should be tightened in a future Maintenance Migration 10. |
| **LOW** | **Minor UI Bugs** | Dashboard `"Add Classe"` label typo (`L595`), `Classes.tsx` missing `description` input in modal, `<a href>` full reloads in 3 links, `BranchContext` `localStorage` reload race, `CreatorSettings` reload hiding save toast, hardcoded `"Pauh Jaya"`/`"Kelisa Emas"` labels in reconciliation banner. | Cosmetic only; does not affect data integrity. |

---

## 4. Recommended Next Steps

1. **Immediate Operational Guidance:** Puan Hana and Branch Staff can operate BizTrack V1.0 normally on **Desktop/Laptop** using **Dashboard, Students, Classes, Teachers, Payments, Expenses, Reports, Branches, Settings, and Profile**, while avoiding **Analytics** and **Data Imports**.
2. **Next Engineering Sprint (V1.1):**
   - Add responsive mobile drawer + `< lg` layout fixes in `AppLayout.tsx`, `Sidebar.tsx`, and `Topbar.tsx`.
   - Fix `AnalyticsService.ts` to call `get_monthly_financial_summary` / respect `selectedBranchId`.
   - Complete or temporarily disable `DataImports.tsx` until full-file mapping and `customer_id` resolution are implemented.
   - Add Migration 10 to tighten `business_settings`/`creator_settings`/`import_history` RLS and set `search_path = public, pg_temp` + revoke `anon` on legacy functions.
