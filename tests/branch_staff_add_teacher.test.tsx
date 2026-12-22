import React from 'react';
import fs from 'fs';
import path from 'path';
import { renderToString } from 'react-dom/server';
import { MemoryRouter } from 'react-router-dom';
import { AuthContext } from '../src/context/AuthContext';
import { BranchContext } from '../src/context/BranchContext';
import { TemplateContext } from '../src/context/TemplateContext';
import {
  Teachers,
  TeachersEmptyState,
  canStaffAddBranchTeacher,
} from '../src/pages/Teachers';

const TARGET_SALARY_ADMIN_UID = 'd2b660bf-10d3-4d94-94ec-0b8f6e0908e6';
const TARGET_SALARY_BIZ_ID = '978d2b0c-6a2b-4c28-9000-71dc23f96781';
const PAUH_STAFF_UID = '1d602572-2048-4526-bac0-05839ac06471';
const KELISA_STAFF_UID = '2877f207-c3ff-4339-ad4e-823a3bd24e5f';
const GENERIC_ADMIN_UID = 'a11c9c2b-364d-4aca-b6f1-90e9024c4a6e';
const READONLY_UID = 'c22c9c2b-364d-4aca-b6f1-90e9024c4a6e';
const PAUH_BRANCH_ID = '9420a109-4a28-47f3-93ff-f4be08012719';
const KELISA_BRANCH_ID = 'e4f61aac-9629-4be7-ae7e-8d9b462233a4';
const INACTIVE_BRANCH_ID = 'f5f61aac-9629-4be7-ae7e-8d9b462233a5';

let passed = 0;
let failed = 0;

function assert(condition: boolean, label: string) {
  if (condition) {
    console.log(`[PASS] ${label}`);
    passed += 1;
  } else {
    console.error(`[FAIL] ${label}`);
    failed += 1;
  }
}

const defaultTemplate = {
  template: 'tuition',
  settings: {},
  modules: { students: true, classes: true, teachers: true, payments: true, expenses: true, reports: true },
  updateSettings: async () => {},
  toggleModule: async () => {},
  changeTemplate: async () => {},
  t: (key: string) => (key === 'teachers' ? 'Teachers' : key),
};

const allBranches = [
  { id: PAUH_BRANCH_ID, business_id: TARGET_SALARY_BIZ_ID, name: 'Pauh Jaya', is_active: true, created_at: '2026-10-01T00:00:00Z' },
  { id: KELISA_BRANCH_ID, business_id: TARGET_SALARY_BIZ_ID, name: 'Kelisa Emas', is_active: true, created_at: '2026-10-01T00:00:00Z' },
  { id: INACTIVE_BRANCH_ID, business_id: TARGET_SALARY_BIZ_ID, name: 'Archived Branch', is_active: false, created_at: '2026-10-01T00:00:00Z' },
];

function renderTeachersPage({
  userId,
  role,
  staffBranchId = null,
  isMultiBranch = true,
  authLoading = false,
}: {
  userId: string;
  role: string;
  staffBranchId?: string | null;
  isMultiBranch?: boolean;
  authLoading?: boolean;
}) {
  const isSalaryAuthorized = userId === TARGET_SALARY_ADMIN_UID;
  const mockAuth = {
    user: { id: userId, email: 'test@biztrack.local' },
    profile: null,
    loading: authLoading,
    displayName: 'Test User',
    initials: 'TU',
    businessId: TARGET_SALARY_BIZ_ID,
    businessName: 'PUSAT TUISYEN AKADEMIK MEGA',
    role,
    isSalaryAuthorized,
    refreshAuth: async () => {},
    refreshProfile: async () => {},
  };

  const selectedBranch = staffBranchId ? allBranches.find(b => b.id === staffBranchId) || null : null;
  const mockBranch = {
    branches: isMultiBranch ? allBranches : [],
    activeBranches: isMultiBranch ? allBranches.filter(b => b.is_active) : [],
    selectedBranchId: staffBranchId,
    selectedBranch,
    isMultiBranch,
    canSelectAll: role === 'Creator' || role === 'Admin',
    isStaff: role === 'Staff',
    staffBranchId,
    loading: false,
    setSelectedBranchId: () => {},
    refreshBranches: async () => {},
  };

  return renderToString(
    <AuthContext.Provider value={mockAuth as any}>
      <BranchContext.Provider value={mockBranch as any}>
        <TemplateContext.Provider value={defaultTemplate as any}>
          <MemoryRouter>
            <Teachers />
          </MemoryRouter>
        </TemplateContext.Provider>
      </BranchContext.Provider>
    </AuthContext.Provider>
  );
}

// 1. Unit tests for canStaffAddBranchTeacher
assert(
  canStaffAddBranchTeacher({ role: 'Staff', isMultiBranch: true, staffBranchId: PAUH_BRANCH_ID, branches: allBranches }) === true,
  'Pauh Jaya branch-assigned Staff is allowed to add branch teachers'
);
assert(
  canStaffAddBranchTeacher({ role: 'Staff', isMultiBranch: true, staffBranchId: KELISA_BRANCH_ID, branches: allBranches }) === true,
  'Kelisa Emas branch-assigned Staff is allowed to add branch teachers'
);
assert(
  canStaffAddBranchTeacher({ role: 'Staff', isMultiBranch: true, staffBranchId: null, branches: allBranches }) === false,
  'Unassigned Staff (staffBranchId = null) cannot add branch teachers'
);
assert(
  canStaffAddBranchTeacher({ role: 'Staff', isMultiBranch: true, staffBranchId: INACTIVE_BRANCH_ID, branches: allBranches }) === false,
  'Staff assigned to an inactive branch cannot add branch teachers'
);
assert(
  canStaffAddBranchTeacher({ role: 'Staff', isMultiBranch: false, staffBranchId: PAUH_BRANCH_ID, branches: [] }) === false,
  'Single-tenant Staff cannot use branch teacher creation'
);
assert(
  canStaffAddBranchTeacher({ role: 'Admin', isMultiBranch: true, staffBranchId: PAUH_BRANCH_ID, branches: allBranches }) === false,
  'Generic Admin does not satisfy canStaffAddBranchTeacher'
);
assert(
  canStaffAddBranchTeacher({ role: 'ReadOnly', isMultiBranch: true, staffBranchId: PAUH_BRANCH_ID, branches: allBranches }) === false,
  'ReadOnly user cannot add branch teachers'
);

// 2. Role SSR rendering checks
const pauhStaffHtml = renderTeachersPage({ userId: PAUH_STAFF_UID, role: 'Staff', staffBranchId: PAUH_BRANCH_ID });
assert(pauhStaffHtml.includes('Add Teacher'), 'Pauh Jaya branch-assigned Staff sees Add Teacher button');
assert(
  pauhStaffHtml.includes('View and add teachers for your branch directory.'),
  'Pauh Jaya branch-assigned Staff sees branch directory + add subtitle'
);
assert(
  !pauhStaffHtml.includes('Monthly Amount') &&
  !pauhStaffHtml.includes('Salary Type') &&
  !pauhStaffHtml.includes('Branch Assignments') &&
  !pauhStaffHtml.includes('Edit Teacher') &&
  !pauhStaffHtml.includes('Delete Teacher'),
  'Pauh Jaya Staff Teachers page exposes zero salary, multi-branch assignment, edit, or delete controls'
);

const kelisaStaffHtml = renderTeachersPage({ userId: KELISA_STAFF_UID, role: 'Staff', staffBranchId: KELISA_BRANCH_ID });
assert(kelisaStaffHtml.includes('Add Teacher'), 'Kelisa Emas branch-assigned Staff sees Add Teacher button');
assert(
  kelisaStaffHtml.includes('View and add teachers for your branch directory.'),
  'Kelisa Emas branch-assigned Staff sees branch directory + add subtitle'
);
assert(
  !kelisaStaffHtml.includes('Monthly Amount') &&
  !kelisaStaffHtml.includes('Salary Type') &&
  !kelisaStaffHtml.includes('Branch Assignments'),
  'Kelisa Emas Staff Teachers page exposes zero salary or multi-branch assignment controls'
);

const unassignedStaffHtml = renderTeachersPage({ userId: PAUH_STAFF_UID, role: 'Staff', staffBranchId: null });
assert(!unassignedStaffHtml.includes('Add Teacher'), 'Unassigned Staff does not see Add Teacher button');
assert(unassignedStaffHtml.includes('View your branch teacher directory.'), 'Unassigned Staff sees directory-only subtitle');

const inactiveStaffHtml = renderTeachersPage({ userId: PAUH_STAFF_UID, role: 'Staff', staffBranchId: INACTIVE_BRANCH_ID });
assert(!inactiveStaffHtml.includes('Add Teacher'), 'Inactive-branch Staff does not see Add Teacher button');

const genericAdminHtml = renderTeachersPage({ userId: GENERIC_ADMIN_UID, role: 'Admin', staffBranchId: null });
assert(!genericAdminHtml.includes('Add Teacher'), 'Generic Admin does not see Add Teacher button');

const readOnlyHtml = renderTeachersPage({ userId: READONLY_UID, role: 'ReadOnly', staffBranchId: PAUH_BRANCH_ID });
assert(!readOnlyHtml.includes('Add Teacher'), 'ReadOnly user does not see Add Teacher button');

const hanaHtml = renderTeachersPage({ userId: TARGET_SALARY_ADMIN_UID, role: 'Admin', staffBranchId: null });
assert(hanaHtml.includes('Add Teacher') && hanaHtml.includes('Manage your staff and instructors.'), 'Puan Hana retains full manager UI');

// 3. Empty state rendering checks
const staffEmptyAllowedHtml = renderToString(
  <TeachersEmptyState isSalaryAuthorized={false} canAddBranchTeacher={true} onAddTeacher={() => {}} />
);
assert(
  staffEmptyAllowedHtml.includes('Add Teacher') &&
  staffEmptyAllowedHtml.includes('assigning them to classes and organizing students') &&
  !staffEmptyAllowedHtml.includes('payroll'),
  'Branch-assigned Staff empty state renders Add Teacher CTA without payroll wording'
);

const staffEmptyBlockedHtml = renderToString(
  <TeachersEmptyState isSalaryAuthorized={false} canAddBranchTeacher={false} onAddTeacher={() => {}} />
);
assert(
  !staffEmptyBlockedHtml.includes('Add Teacher') &&
  staffEmptyBlockedHtml.includes('No teachers assigned'),
  'Non-authorized / unassigned empty state hides Add Teacher CTA'
);

// 4. Static source & Migration 10 SQL guardrails
const teachersSrc = fs.readFileSync(path.resolve('src/pages/Teachers.tsx'), 'utf8');
assert(teachersSrc.includes("supabase.rpc('create_branch_teacher'"), 'Teachers.tsx calls create_branch_teacher RPC for branch staff');
assert(!teachersSrc.includes(".from('staff')"), 'Teachers.tsx still has zero direct .from("staff") calls');
assert(!teachersSrc.includes('p_branch_id:') || teachersSrc.includes('save_teacher_with_salary'), 'Only save_teacher_with_salary accepts branch params');
assert(teachersSrc.includes('Assigned Branch'), 'Teachers.tsx renders read-only Assigned Branch display for branch staff');

const m10Sql = fs.readFileSync(path.resolve('supabase/10_branch_staff_add_teacher.sql'), 'utf8');
assert(m10Sql.includes('CREATE OR REPLACE FUNCTION public.create_branch_teacher('), 'Migration 10 defines public.create_branch_teacher');
assert(!m10Sql.includes('p_branch_id'), 'create_branch_teacher does not accept client-supplied p_branch_id');
assert(m10Sql.includes("v_user_role <> 'Staff'"), 'create_branch_teacher restricts execution strictly to Staff role');
assert(m10Sql.includes('v_user_branch_id IS NULL'), 'create_branch_teacher rejects unassigned staff');
assert(m10Sql.includes('b.is_active'), 'create_branch_teacher verifies assigned branch is active');
assert(m10Sql.includes('INSERT INTO public.staff_branch_assignments'), 'create_branch_teacher creates staff_branch_assignments link');
assert(m10Sql.includes('branch_staff_create_teacher'), 'create_branch_teacher writes non-sensitive activity_logs audit entry');
assert(m10Sql.includes('REVOKE ALL ON FUNCTION public.create_branch_teacher(UUID, TEXT, TEXT) FROM PUBLIC, anon'), 'Migration 10 revokes PUBLIC/anon execute');
assert(m10Sql.includes('Safety invariant violated'), 'Migration 10 verifies protected workspace invariant');

const m10Rollback = fs.readFileSync(path.resolve('supabase/10_branch_staff_add_teacher_rollback.sql'), 'utf8');
assert(m10Rollback.includes('DROP FUNCTION IF EXISTS public.create_branch_teacher(UUID, TEXT, TEXT)'), 'Rollback 10 cleanly drops create_branch_teacher');

const m10TestSql = fs.readFileSync(path.resolve('supabase/10_branch_staff_add_teacher_test.sql'), 'utf8');
assert(
  m10TestSql.includes('BEGIN;') &&
  m10TestSql.includes('ROLLBACK;') &&
  m10TestSql.includes('ALL MIGRATION 10 BRANCH STAFF ADD TEACHER TESTS PASSED!'),
  'Migration 10 SQL verification suite runs in an isolated ROLLBACK transaction'
);

console.log(`\nSUMMARY: ${passed} PASSED, ${failed} FAILED`);
if (failed > 0) process.exit(1);
