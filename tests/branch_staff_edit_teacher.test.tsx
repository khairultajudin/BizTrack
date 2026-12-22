import fs from 'fs';
import path from 'path';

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

const teachersSrc = fs.readFileSync(path.resolve('src/pages/Teachers.tsx'), 'utf8').replace(/\r\n/g, '\n');
const m11Sql = fs.readFileSync(path.resolve('supabase/11_branch_staff_edit_teacher.sql'), 'utf8');
const m11Rollback = fs.readFileSync(path.resolve('supabase/11_branch_staff_edit_teacher_rollback.sql'), 'utf8');
const m11TestSql = fs.readFileSync(path.resolve('supabase/11_branch_staff_edit_teacher_test.sql'), 'utf8');

// 1. Frontend edit guardrails in Teachers.tsx
assert(
  teachersSrc.includes("'update_branch_teacher'") && teachersSrc.includes("'create_branch_teacher'"),
  'Teachers.tsx routes branch staff edits to update_branch_teacher and creates to create_branch_teacher'
);
assert(
  teachersSrc.includes('p_teacher_id: editingId'),
  'Teachers.tsx passes p_teacher_id to update_branch_teacher when editing'
);
assert(
  !teachersSrc.includes(".from('staff')"),
  'Teachers.tsx still has zero direct .from("staff") queries or mutations'
);
assert(
  teachersSrc.includes('{canAddTeacher && <th className="text-right actions-col">Actions</th>}'),
  'Teachers.tsx renders sticky Actions header for authorized Admin and branch-assigned Staff'
);
assert(
  teachersSrc.includes('{isSalaryAuthorized && (\n                          <button') &&
    teachersSrc.includes('title="Delete Teacher"'),
  'Teachers.tsx strictly restricts Delete Teacher button to isSalaryAuthorized (Admin only)'
);
assert(
  teachersSrc.includes('{isSalaryAuthorized && entityToDelete && businessId && ('),
  'Teachers.tsx strictly restricts DeleteConfirmationModal to isSalaryAuthorized'
);
assert(
  teachersSrc.includes('Update teacher name or role for your branch. Salary details are managed separately by Admin.'),
  'Teachers.tsx renders clear branch-staff edit helper text'
);

// 2. Migration 11 SQL security & isolation guardrails
assert(
  m11Sql.includes('CREATE OR REPLACE FUNCTION public.update_branch_teacher('),
  'Migration 11 defines public.update_branch_teacher'
);
assert(
  !m11Sql.includes('p_branch_id'),
  'update_branch_teacher never accepts a client-supplied p_branch_id'
);
assert(
  !m11Sql.includes('p_salary_amount') && !m11Sql.includes('p_salary_type') && !m11Sql.includes('p_phone'),
  'update_branch_teacher never accepts salary or phone parameters'
);
assert(
  m11Sql.includes("v_user_role <> 'Staff'"),
  'update_branch_teacher restricts execution strictly to Staff role'
);
assert(
  m11Sql.includes('v_user_branch_id IS NULL'),
  'update_branch_teacher rejects unassigned staff'
);
assert(
  m11Sql.includes('b.is_active'),
  'update_branch_teacher verifies assigned branch is active'
);
assert(
  m11Sql.includes('sba.branch_id = v_user_branch_id'),
  'update_branch_teacher verifies teacher belongs to staff branch'
);
assert(
  m11Sql.includes('sba.branch_id <> v_user_branch_id') &&
    m11Sql.includes('This teacher is assigned to multiple branches. Please ask Admin to edit their details.'),
  'update_branch_teacher blocks editing shared multi-branch teachers with a clear message'
);
assert(
  m11Sql.includes('branch_staff_update_teacher'),
  'update_branch_teacher writes non-sensitive activity_logs audit entry'
);
assert(
  m11Sql.includes('REVOKE ALL ON FUNCTION public.update_branch_teacher(UUID, UUID, TEXT, TEXT) FROM PUBLIC, anon'),
  'Migration 11 revokes PUBLIC/anon execute on update_branch_teacher'
);
assert(
  m11Sql.includes('Safety invariant violated'),
  'Migration 11 checks protected workspace invariant'
);

// 3. Rollback & SQL test suite guardrails
assert(
  m11Rollback.includes('DROP FUNCTION IF EXISTS public.update_branch_teacher(UUID, UUID, TEXT, TEXT)'),
  'Rollback 11 cleanly drops update_branch_teacher'
);
assert(
  m11TestSql.includes('BEGIN;') &&
    m11TestSql.includes('ROLLBACK;') &&
    m11TestSql.includes('ALL MIGRATION 11 BRANCH STAFF EDIT TEACHER TESTS PASSED!'),
  'Migration 11 SQL verification suite runs in an isolated ROLLBACK transaction'
);

console.log(`\nSUMMARY: ${passed} PASSED, ${failed} FAILED`);
if (failed > 0) process.exit(1);
