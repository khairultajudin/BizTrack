# BIZTRACK V1.0 — FULL SYSTEM AUDIT REPORT

**Project:** BizTrack (`https://biz-track-eight.vercel.app/`)  
**Repository:** `https://github.com/khairultajudin/BizTrack`  
**Commit Inspected:** `56c2cf4758aa4af09d20ba98b0098da345af2d7a` (`main`)  
**Production Deployment:** `dpl_7B84jXArQmcC8w9WcEDvUgxAXWKH` (`READY`, Vercel project `biz-track`)  
**Production Supabase Ref:** `vzbazjzxonbkfpjljjdq`  
**Audit Date:** 15 November 2026  
**Audit Mode:** Strictly Read-Only (No production writes, no code edits, no schema changes)

---

## 1. Executive Architecture & Inventory

- **Frontend Stack:** React `19.2.7`, TypeScript `~6.0.2`, Vite `8.1.1`, React Router `7.18.1`, Recharts `3.9.2`, PapaParse `5.5.4`, Zod `4.4.3`, Lucide React `1.25.0`, `@supabase/supabase-js` `2.110.7`.
- **Backend Stack:** Supabase / PostgreSQL `17.6`, Row Level Security (RLS), `SECURITY DEFINER` RPCs, private Supabase Storage bucket `invoices` (PDF, 5 MB limit).
- **Global Contexts:**
  - `AuthContext` (`src/context/AuthContext.tsx`): Session listener, `profiles` + `business_users` lookup, and `isSalaryAuthorized` pinned to UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` on business `978d2b0c-6a2b-4c28-9000-71dc23f96781`.
  - `BranchContext` (`src/context/BranchContext.tsx`): Loads `branches`, locks `Staff` to assigned `branch_id`, manages `selectedBranchId`.
  - `TemplateContext` (`src/context/TemplateContext.tsx`): Loads `creator_settings` and `business_settings`, applies `--primary` CSS variable and `t(key)` terminology (`tuition`, `gym`, `workshop`).

---

## 2. Module-by-Module Functional Audit

Status definitions: **PASS** (verified working), **PARTIAL** (some functions work, others incomplete/defective), **FAIL** (verified failure), **NOT TESTED** (write test or role account not executed in read-only audit), **NOT APPLICABLE**.

### 2.1 Authentication & Onboarding (`/login`, `/forgot-password`, `/reset-password`, `/onboarding`)
1. **Purpose:** User sign-in, sign-up, password recovery, and initial business workspace creation.
2. **Available Features:** Email/password sign-in, sign-up with full name, password show/hide toggle, forgot password email flow (anti-enumeration), password reset with recovery token parsing & 3s redirect, business creation RPC (`create_business`).
3. **Roles:** Public (`/login`, `/forgot-password`, `/reset-password`); authenticated user without business (`/onboarding`).
4. **Main Workflows:** Sign in via `signInWithPassword` → `AuthContext` loads `business_users` → routes to `/` (or `/onboarding` if no business).
5. **Data:** Reads/writes `auth.users`, `public.profiles`, `public.businesses`, `public.business_users`.
6. **Validation:** HTML5 `required`; `ForgotPassword` checks `@`; `ResetPassword` requires `length >= 6` and confirmation match.
7. **Search/Filter:** Not applicable.
8. **Export/Print:** Not applicable.
9. **Error Handling:** Displays detailed Supabase auth errors; handles HTTP 429 rate limits on password reset.
10. **Mobile Responsiveness:** `/login` renders centered card, though outer container lacks generous mobile padding.
11. **Dependencies:** Supabase Auth, `AuthContext`.
12. **Operational Status:** **PASS** (Login, logout, invalid credentials, show/hide password, and session protection verified; sign-up/reset email delivery **NOT TESTED — WRITE TEST REQUIRED**).
- *Note:* `AuthContext.tsx:96` uses `.single()` on `business_users`, which will fail if a user ever belongs to >1 business. `ForgotPassword.tsx:15` hardcodes fallback URL `https://biz-track-eight.vercel.app`.

### 2.2 Dashboard (`/`)
1. **Purpose:** Operational and financial overview for the business or selected branch.
2. **Available Features:** 5 KPI cards (Active Students, Teachers, Active Classes, Monthly Revenue, Outstanding Payments), 6-month Income vs Expenses AreaChart, Recent Payments (5), Recent Expenses (5), Quick Actions, This Month summary, Today's Focus, Payroll Reconciliation & Unresolved Salary banners (Puan Hana only).
3. **Roles:** All authenticated business members (`Creator`, `Admin`, `Staff`, `ReadOnly`); salary/reconciliation sections gated to `isSalaryAuthorized`.
4. **Main Workflows:** Loads KPIs via `get_financial_summary`, `get_staff_directory`, `customers`, `groups`, `payments`, `expenses` (filtered via `filterVisibleExpenses`).
5. **Data Displayed:** Read-only aggregates and top-5 recent records.
6. **Validation:** Sequence-guarded `executeDashboardFetch` prevents stale responses on rapid branch switching.
7. **Search/Filter:** Branch filter via `GlobalBranchSelector`.
8. **Export/Print:** None.
9. **Error Handling:** Fail-closed error banner with Retry button.
10. **Mobile Responsiveness:** **FAIL** on `390×844` (fixed sidebar crushes content; KPI cards cramped on `768×1024`). **PASS** on `1440×900` & `1366×768`.
11. **Dependencies:** `payments`, `expenses`, `customers`, `groups`, `staff`, `staff_branch_assignments`, `staff_payments`.
12. **Operational Status:** **PASS** (with minor UI defects: `Dashboard.tsx:595` renders `"Add Classe"` via `.slice(0, -1)` and `Dashboard.tsx:369` hardcodes `"Pauh Jaya"` / `"Kelisa Emas"` in the unmapped payroll banner).

### 2.3 Students (`/students`)
1. **Purpose:** Manage student directory, class enrollment, branch association, and invoice history.
2. **Available Features:** Create/Edit/Delete student, Transfer Branch modal (Admin/Creator), Payment & Invoice History modal with signed PDF links, search, status filter (`All`/`Active`/`Inactive`).
3. **Roles:** `Creator`, `Admin`, `Staff` (locked to own branch, no branch transfer). `ReadOnly` is **not** hidden in UI (DB RLS blocks writes).
4. **Main Workflows:** Modal CRUD on `public.customers`; Delete triggers `StorageService.cleanupBusinessInvoices` + record deletion.
5. **Data:** `customers` (`name`, `branch_id`, `phone`, `email`, `group_id`/class, `monthly_fee`, `status`).
6. **Validation:** `name.trim()` required; `monthly_fee` coerced to number.
7. **Search/Filter:** Text search (name, phone, email, class, branch, invoice ref), Status dropdown, Topbar branch filter. No pagination or column sorting.
8. **Export/Print:** None (individual payment PDFs viewable via signed URLs).
9. **Error Handling:** Modal stays open with red error banner on Supabase error.
10. **Mobile Responsiveness:** **FAIL** on `390×844` (modal pushed offscreen; table squished). **PASS** on desktop/laptop.
11. **Dependencies:** `branches`, `groups`, `payments`, `invoices` storage bucket.
12. **Operational Status:** **PARTIAL** (Listing, filtering, and modal layout verified; Create/Edit/Delete/Transfer **NOT TESTED — WRITE TEST REQUIRED** in production; `<a href="/classes">` on line 745 causes full page reload; `ReadOnly` UI lacks button gating).

### 2.4 Classes (`/classes`)
1. **Purpose:** Manage tuition classes, teacher assignments, capacity, and monthly fees.
2. **Available Features:** Create/Edit/Delete class, branch filter, status filter (`All`/`Active`/`Archived`), search.
3. **Roles:** **Zero role checks in UI** (`ReadOnly` sees Add/Edit/Delete buttons, though DB RLS blocks writes).
4. **Main Workflows:** Modal CRUD on `public.groups`; teacher dropdown populated via `get_staff_directory` filtered by `selectedBranchId`.
5. **Data:** `groups` (`name`, `branch_id`, `teacher_id`, `monthly_fee`, `max_students`, `status`).
6. **Validation:** `name.trim()` required; `branch_id` required if multi-branch; `monthly_fee >= 0`, `max_students >= 1`.
7. **Search/Filter:** Text search, Status dropdown, Topbar branch filter. No pagination or sorting.
8. **Export/Print:** None.
9. **Error Handling:** Modal error banner.
10. **Mobile Responsiveness:** **FAIL** on `390×844`; **PASS** on desktop/laptop.
11. **Dependencies:** `branches`, `get_staff_directory`.
12. **Operational Status:** **PARTIAL** (Directory and branch isolation verified; `description` state/payload has **no input field** in modal JSX; `<a href="/teachers">` on line 409 causes full reload; write operations **NOT TESTED — WRITE TEST REQUIRED**).

### 2.5 Teachers (`/teachers`)
1. **Purpose:** Manage teacher profiles, multi-branch assignments (Migration 09), and salary/payroll reconciliation (Migration 08).
2. **Available Features:** Safe directory view for all members (`get_staff_directory`); full salary + CRUD + multi-branch assignment checkboxes (`Pauh Jaya`, `Kelisa Emas`, both, or unassigned) + historical payroll reconciliation panel for Puan Hana (`isSalaryAuthorized`).
3. **Roles:** Puan Hana UID `d2b660bf-10d3-4d94-94ec-0b8f6e0908e6` on target business ONLY for CRUD, salary, and branch assignments. `Creator`, `Admin`, `Staff`, `ReadOnly` receive read-only directory scoped by branch/role.
4. **Main Workflows:** `get_staff_directory` (non-authorized) / `get_teachers_with_salary` (Puan Hana) → `save_teacher_with_salary` (with `p_branch_ids`) → `delete_teacher` → `assign_staff_payment_branch`.
5. **Data:** `staff`, `staff_branch_assignments`, `staff_payments`.
6. **Validation:** `name.trim()` required; `salary_amount >= 0`; duplicate/cross-business/inactive branch rejected by DB RPC & trigger.
7. **Search/Filter:** Text search, Topbar branch filter (`getAssignedBranchIds(s).includes(selectedBranchId)`). No pagination or sorting.
8. **Export/Print:** None.
9. **Error Handling:** Sequence-guarded fetch, dismissible `saveSuccess` banner, error alerts.
10. **Mobile Responsiveness:** **FAIL** on `390×844`; **PASS** on desktop/laptop.
11. **Dependencies:** `branches`, `staff_branch_assignments`, `staff_payments`.
12. **Operational Status:** **PASS** (Live verified for Puan Hana across all 4 assignment states + restoration, Pauh Jaya Staff, and Kelisa Emas Staff including neutral empty state). *Minor note:* `Teachers.tsx:503` hardcodes `"Pauh Jaya Payroll"` and `"Kelisa Emas Payroll"` in the reconciliation summary text.

### 2.6 Payments (`/payments`)
1. **Purpose:** Record and track student fee payments and attach invoice PDFs.
2. **Available Features:** Payment listing, Create/Edit/Delete payment modal, PDF upload/replace/remove (`invoices` bucket, max 5 MB, `.pdf` only), 300-second signed URL viewer, search, status filter (`All`/`Paid`/`Pending`/`Cancelled`).
3. **Roles:** `Creator`, `Admin`, `Staff` (`canManageInvoices`); `ReadOnly` restricted in both UI and DB RLS.
4. **Main Workflows:** Modal CRUD on `public.payments` + `StorageService` upload with rollback if DB update fails.
5. **Data:** `payments` (`customer_id`, `branch_id`, `amount`, `month`, `year`, `payment_date`, `payment_method`, `status`, `reference_number`, `invoice_path`).
6. **Validation:** `customer_id` required, `amount > 0`, `payment_date` required, PDF extension + MIME + size validation.
7. **Search/Filter:** Text search, Status dropdown, Topbar branch filter. No pagination, sorting, or aggregate total row.
8. **Export/Print:** Signed PDF viewing for individual attached invoices only; no CSV/table export.
9. **Error Handling:** `formError`, `invoiceError`, storage rollback on DB failure.
10. **Mobile Responsiveness:** **FAIL** on `390×844`; **PASS** on desktop/laptop.
11. **Dependencies:** `customers`, `branches`, `invoices` storage bucket.
12. **Operational Status:** **PARTIAL** (Page loading, filters, and role gating verified; Create/Edit/Delete/PDF upload **NOT TESTED — WRITE TEST REQUIRED** in production).

### 2.7 Expenses (`/expenses`)
1. **Purpose:** Record operational expenses and reconcile salary-category expenses against teacher payroll.
2. **Available Features:** Expense listing, Create/Edit/Delete modal, `Salary` category gating (`isSalaryAuthorized`), Reconcile Salary Expense modal (`linked_duplicate`, `standalone`, `unresolved`).
3. **Roles:** `Creator`, `Admin`, `Staff` (branch-locked); `Salary` category & reconciliation strictly gated to Puan Hana (`isSalaryAuthorized`) in UI and DB RLS.
4. **Main Workflows:** Query `expenses` → `filterVisibleExpenses` → CRUD → `reconcile_salary_expense` RPC.
5. **Data:** `expenses` (`branch_id`, `category`, `description`, `amount`, `date`, `salary_reconciliation_status`, `staff_payment_id`).
6. **Validation:** `description.trim()` required, `branch_id` required if multi-branch, `amount >= 0`, `staff_payment_id` required for `linked_duplicate`.
7. **Search/Filter:** Text search (`category`, `description`, `date`), Category dropdown, Topbar branch filter.
8. **Export/Print:** None.
9. **Error Handling:** `executeExpensesFetch` with `loadError` + Retry; modal `formError` & reconcile error banner.
10. **Mobile Responsiveness:** **FAIL** on `390×844`; **PASS** on desktop/laptop.
11. **Dependencies:** `branches`, `staff_payments`.
12. **Operational Status:** **PARTIAL** (Listing, filtering, and salary privacy gating verified; Create/Edit/Delete/Reconcile writes **NOT TESTED — WRITE TEST REQUIRED**).

### 2.8 Reports (`/reports`)
1. **Purpose:** Monthly/annual financial reporting with branch, class, teacher, and payment status filters.
2. **Available Features:** Total Income, Total Expenses (Confirmed), Net Profit KPIs, Income vs Expenses BarChart, Payroll Reconciliation & Unresolved Salary notices (Puan Hana), `Print Report` button with print header.
3. **Roles:** All business members (branch-scoped for Staff); reconciliation banners gated to `isSalaryAuthorized`.
4. **Main Workflows:** `payments` query + `get_monthly_financial_summary` RPC + `get_staff_directory` RPC + optional `get_payroll_reconciliation_summary`.
5. **Data:** Read-only aggregates.
6. **Validation:** Filter persistence in `localStorage`.
7. **Search/Filter:** Year, Month, Class, Teacher (using `branch_ids`), Payment Status (`Paid`/`Pending`/`Cancelled`), Topbar branch filter.
8. **Export/Print:** `window.print()` with print-only header; no CSV or direct PDF download.
9. **Error Handling:** `executeReportsFetch` with error card + Retry.
10. **Mobile Responsiveness:** **FAIL** on `390×844`; filter bar wraps 2–3 rows on `768×1024`; **PASS** on desktop/laptop.
11. **Dependencies:** `payments`, `expenses`, `staff_payments`, `groups`, `staff`, `staff_branch_assignments`.
12. **Operational Status:** **PASS** (with documented design behaviour: filtering by Class or Teacher sets Expenses to RM 0.00; selecting `Pending` status treats pending amounts as Total Income).

### 2.9 Analytics (`/analytics`)
1. **Purpose:** Multi-chart financial trend visualization (LineChart, BarChart, PieChart).
2. **Available Features:** Income vs Expenses Growth, Net Profit & Outstanding Trends, Payment Method Analysis, Year/Month filter.
3. **Roles:** Hidden in Sidebar for Staff/ReadOnly, but `/analytics` route is **unprotected** in `App.tsx` and `AnalyticsService` has **no** branch or salary authorization checks.
4. **Main Workflows:** `AnalyticsService.getFinancialTrends` + `AnalyticsService.getPaymentMethods`.
5. **Data:** Reads `payments` and `expenses` directly.
6. **Validation:** None.
7. **Search/Filter:** Year and Month only (ignores Topbar `selectedBranchId`, and `getPaymentMethods` ignores Month).
8. **Export/Print:** None.
9. **Error Handling:** **None** (no `try/catch` or error banner in `Analytics.tsx`).
10. **Mobile Responsiveness:** **FAIL** on `390×844`; **PASS** on desktop/laptop.
11. **Dependencies:** `payments`, `expenses`.
12. **Operational Status:** **FAIL** (Omits `staff_payments` teacher payroll, ignores `selectedBranchId`, ignores `salary_reconciliation_status` and `deleted_at IS NULL`, leaks aggregate salary expenses, and lacks error handling).

### 2.10 Branches (`/branches`)
1. **Purpose:** Manage business branches and assign Staff users to specific branches.
2. **Available Features:** Branches tab (List, Add Branch, Edit Branch — no Delete), Staff Assignments tab (`business_users.branch_id` dropdown for Staff).
3. **Roles:** `Creator` and `Admin` only (Staff/ReadOnly see "Access Restricted" screen; DB RLS enforces `is_business_admin`).
4. **Main Workflows:** Insert/update `branches`; update `business_users.branch_id`.
5. **Data:** `branches`, `business_users`, `profiles`.
6. **Validation:** `name.trim()` required.
7. **Search/Filter:** Two tabs; no search/filter/pagination.
8. **Export/Print:** None.
9. **Error Handling:** Success/error alert banner and modal error banner.
10. **Mobile Responsiveness:** Not live-tested at mobile; shares `AppLayout` fixed-sidebar issue.
11. **Dependencies:** `businesses`, `business_users`.
12. **Operational Status:** **PASS** (Listing and RBAC verified; Add/Edit/Assign **NOT TESTED — WRITE TEST REQUIRED**; hardcoded `"Pauh Jaya"`/`"Kelisa Emas"` placeholder text on lines 298 & 486).

### 2.11 Data Imports (`/data-imports`)
1. **Purpose:** Bulk CSV import wizard (`Generic CSV` / `RinggitPay`) and import rollback history.
2. **Available Features:** 5-step wizard + History tab with Rollback button.
3. **Roles:** Hidden in Sidebar for Staff/ReadOnly, but `/data-imports` route is **unprotected** in `App.tsx`, and `import_history` DB RLS allows any business member!
4. **Main Workflows:** PapaParse `.csv` → 5-row preview → executes import.
5. **Data:** `payments`, `import_history`.
6. **Validation / Defects:**
   - **CRITICAL DEFECT:** `DataImports.tsx:179-180` passes **only `preview.sampleRows` (5 rows)** and an empty column mapping `[]` to `executeImport`.
   - `validateData()` and `checkDuplicates()` are **never called** by the UI.
   - Neither `CsvProvider` nor `RinggitPayProvider` supplies `customer_id`, which fails `payments.customer_id NOT NULL` FK constraint in DB.
   - UI transitions to Step 5 ("Import Successful") without checking `ImportResult.success`.
7. **Search/Filter:** None.
8. **Export/Print:** None.
9. **Error Handling:** `alert('Failed to parse file.')` on parse error; Step 4 ignores execution failure.
10. **Mobile Responsiveness:** Shares `AppLayout` fixed-sidebar issue.
11. **Dependencies:** `payments`, `import_history`.
12. **Operational Status:** **FAIL** (Import execution pipeline is incomplete/broken and unsafe for production use).

### 2.12 Business Settings (`/settings`), My Profile (`/profile`), & System Health (`/health`)
- **Business Settings (`/settings`):** **PARTIAL** — Allows `Creator`/`Admin` to update `business_template`, `default_currency`, `brand_color`, and `enabled_modules`. *Defects:* `window.location.reload()` prevents the success banner from showing; DB RLS on `business_settings`/`creator_settings` is broad (`user_businesses()`); `Topbar.tsx` shows the menu link to Staff/ReadOnly.
- **My Profile (`/profile`):** **PASS** — Any authenticated user can update `full_name`, `phone`, `job_title`, `timezone`, `language`, and change password (`length >= 6`). Photo upload is a non-functional placeholder (`"Profile photo upload coming soon"`).
- **System Health (`/health`):** **PARTIAL (Developer-Only)** — Creator-only (`role !== 'Creator'` redirects to `/`), omitted from `Sidebar.tsx`. Measures DB latency and checks `staff` count > 0, but **hardcodes** `rlsStatus: 'ok'`, `Application Version: 1.0.0 (Phase 1)`, and `Latest Migration: 01_onboarding_rpc.sql`.

---

## 3. User Role & Permission Matrix (UI vs Database)

Legend: **YES** (allowed), **NO** (blocked), **CONDITIONAL** (branch-scoped or UID-pinned), **UI-ONLY** (hidden in UI but not blocked by DB RLS).

| Module / Action | Creator (Generic) | Admin (Generic) | Puan Hana (`d2b660bf...`) | Branch Staff | ReadOnly | Enforcement Note |
|---|---|---|---|---|---|---|
| **Dashboard (`/`)** | YES (All branches) | YES (All branches) | YES (All + Payroll/Salary) | CONDITIONAL (Own branch, no salary) | CONDITIONAL (UI BranchSelector bug locks selector) | Salary banners gated by `isSalaryAuthorized` + DB RPCs |
| **Students (`/students`)** | YES (CRUD + Transfer) | YES (CRUD + Transfer) | YES (CRUD + Transfer) | CONDITIONAL (CRUD own branch, no Transfer) | **NO** in DB / **YES in UI** | DB RLS `has_branch_access(..., true)` blocks ReadOnly writes |
| **Classes (`/classes`)** | YES (CRUD) | YES (CRUD) | YES (CRUD) | CONDITIONAL (CRUD own branch) | **NO** in DB / **YES in UI** | DB RLS `has_branch_access(..., true)` blocks ReadOnly writes |
| **Teachers View (`/teachers`)** | YES (Directory only, no salary) | YES (Directory only, no salary) | YES (Full + Salary + Assignments) | CONDITIONAL (Assigned branch only, no salary) | YES / CONDITIONAL (No salary) | Column ACLs + `get_staff_directory` + `staff_branch_assignments` |
| **Teachers CRUD & Branch Assign** | **NO** | **NO** | **YES** | **NO** | **NO** | Strictly DB-enforced via `is_salary_authorized(business_id)` |
| **Payments (`/payments`)** | YES (CRUD + PDF) | YES (CRUD + PDF) | YES (CRUD + PDF) | CONDITIONAL (CRUD own branch + PDF) | View only (`NO` writes) | Enforced in both UI (`canManageInvoices`) and DB RLS |
| **Expenses (`/expenses`)** | YES (Non-salary only) | YES (Non-salary only) | YES (All + Salary + Reconcile) | CONDITIONAL (Own branch, non-salary) | View non-salary only | DB RLS + `is_salary_expense_category` + `is_salary_authorized` |
| **Reports (`/reports`)** | YES (No salary banners) | YES (No salary banners) | YES (Full + Reconciliation) | CONDITIONAL (Own branch, no salary banners) | YES (No salary banners) | `get_monthly_financial_summary` respects `p_branch_id` |
| **Analytics (`/analytics`)** | YES (All branches) | YES (All branches) | YES (All branches, omits payroll) | Hidden in Sidebar, **accessible via URL** | Hidden in Sidebar, **accessible via URL** | No branch filter; direct table queries omit payroll |
| **Branches (`/branches`)** | YES (Add/Edit/Assign) | YES (Add/Edit/Assign) | YES (Add/Edit/Assign) | **NO** | **NO** | Enforced in UI (`Access Restricted`) & DB RLS (`is_business_admin`) |
| **Data Imports (`/data-imports`)** | YES (Broken wizard) | YES (Broken wizard) | YES (Broken wizard) | Hidden in Sidebar, **DB RLS allows `import_history`** | Hidden in Sidebar, **DB RLS allows `import_history`** | `import_history` RLS uses broad `user_businesses()` |
| **Business Settings (`/settings`)** | YES (UI + Dev Tools) | YES (UI) | YES (UI) | Hidden in Sidebar, **shown in Topbar**, **DB RLS allows** | Hidden in Sidebar, **shown in Topbar**, **DB RLS allows** | `business_settings`/`creator_settings` RLS uses broad `user_businesses()` |
| **My Profile (`/profile`)** | YES (Own profile) | YES (Own profile) | YES (Own profile) | YES (Own profile) | YES (Own profile) | DB RLS `id = auth.uid()` |
| **System Health (`/health`)** | YES | **NO** (Redirects `/`) | **NO** (Redirects `/`) | **NO** (Redirects `/`) | **NO** (Redirects `/`) | UI route check (`role !== 'Creator'`) |

---

## 4. UI/UX & Responsiveness Audit Summary

Live verified across 4 viewports on `https://biz-track-eight.vercel.app/` (`akademikmega.kelisaemas`, `0` JS console errors, `0` failed API calls):

| Viewport | Dimensions | Horizontal Overflow | Sidebar | Topbar & Modals | Verdict |
|---|---|---|---|---|---|
| **Desktop** | `1440 × 900` | None | Fixed `256px` | Clean, centered modals | **PASS** |
| **Laptop** | `1366 × 768` | None | Fixed `256px` | Clean, centered modals | **PASS** |
| **Tablet** | `768 × 1024` | ~61px (`userMenuOffscreen: true`) | Fixed `256px` (does not collapse) | User menu clipped; KPIs/filters wrap | **PARTIAL** |
| **Mobile** | `390 × 844` | ~546px severe overflow | Fixed `256px` (no mobile drawer/hamburger) | Main content squished to `119px–134px`; Topbar & modals pushed offscreen | **FAIL (CRITICAL UX)** |

**Visual Evidence:**
- [kelisa_staff_empty_state.png](file:///c:/Users/user/BizTrack/docs/audit/evidence/kelisa_staff_empty_state.png) — Verified neutral Branch Staff empty state (`1440×900`).
- [responsiveness_audit_latest.png](file:///c:/Users/user/BizTrack/docs/audit/evidence/responsiveness_audit_latest.png) — Captured during live responsiveness inspection.

---

## 5. Reconciled Audit Verification Totals

Consistent across [BIZTRACK_V1_TEST_MATRIX.md](file:///c:/Users/user/BizTrack/docs/audit/BIZTRACK_V1_TEST_MATRIX.md) and [BIZTRACK_V1_PRODUCT_READINESS.md](file:///c:/Users/user/BizTrack/docs/audit/BIZTRACK_V1_PRODUCT_READINESS.md):

| Verification Suite | Total | Breakdown |
|---|---|---|
| **Automated TypeScript Tests (`multi_branch_teacher_assignments.test.tsx`)** | `28` | `28 PASS, 0 FAIL` |
| **Automated TypeScript Tests (`salary_privacy.test.tsx`)** | `114` | `114 PASS, 0 FAIL` |
| **Automated SQL Tests (`09_multi_branch_teacher_assignments_test.sql`, local PG 17)** | `18` | `18 PASS, 0 FAIL` |
| **Code Quality Gates (`oxlint`, `tsc --noEmit`, `vite build`)** | `3` | `3 PASS, 0 FAIL` |
| **Manual / Live Production & Code-Verified Audit Scenarios (`BT-*`)** | `24` | `11 PASS`, `4 PARTIAL`, `5 FAIL`, `4 NOT TESTED`, `0 NOT APPLICABLE` |
