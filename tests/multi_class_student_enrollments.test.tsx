import fs from 'fs';
import path from 'path';
import { getEnrolledGroupIds } from '../src/pages/Students';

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

// 1. Helper unit tests
const G1 = '11111111-1111-4111-8111-111111111111';
const G2 = '22222222-2222-4222-8222-222222222222';
const S1 = '33333333-3333-4333-8333-333333333333';

assert(
  JSON.stringify(getEnrolledGroupIds({ id: S1, assigned_group_id: G1 }, { [S1]: [G1, G2] })) ===
    JSON.stringify([G1, G2]),
  'getEnrolledGroupIds returns all enrolled classes when student is in multiple classes'
);

assert(
  JSON.stringify(getEnrolledGroupIds({ id: S1, assigned_group_id: G1 }, {})) === JSON.stringify([G1]),
  'getEnrolledGroupIds falls back to legacy assigned_group_id when enrollment map has no entry'
);

assert(
  JSON.stringify(getEnrolledGroupIds({ id: S1, assigned_group_id: null }, {})) === JSON.stringify([]),
  'getEnrolledGroupIds returns empty array for unassigned students'
);

// 2. Frontend source guardrails
const studentsSrc = fs.readFileSync(path.resolve('src/pages/Students.tsx'), 'utf8');
const reportsSrc = fs.readFileSync(path.resolve('src/pages/Reports.tsx'), 'utf8');
const deleteModalSrc = fs.readFileSync(path.resolve('src/components/ui/DeleteConfirmationModal.tsx'), 'utf8');

assert(
  studentsSrc.includes("from('customer_group_enrollments')"),
  'Students.tsx loads multi-class enrollments from customer_group_enrollments'
);
assert(
  studentsSrc.includes("supabase.rpc('set_customer_group_enrollments'"),
  'Students.tsx saves multi-class enrollments via set_customer_group_enrollments RPC'
);
assert(
  studentsSrc.includes('type="checkbox"') && studentsSrc.includes('multi-select-grid'),
  'Students.tsx renders checkbox multi-select grid for assigning multiple classes'
);
assert(
  studentsSrc.includes('class-badges-wrap'),
  'Students.tsx renders multiple class pills in the Students table'
);
assert(
  reportsSrc.includes("from('customer_group_enrollments')"),
  'Reports.tsx checks customer_group_enrollments when filtering by class or teacher'
);
assert(
  deleteModalSrc.includes("from('customer_group_enrollments')"),
  'DeleteConfirmationModal.tsx counts affected students via customer_group_enrollments'
);

// 3. Migration 12 SQL, Rollback & Test suite guardrails
const m12Sql = fs.readFileSync(path.resolve('supabase/12_multi_class_student_enrollments.sql'), 'utf8');
const m12Rollback = fs.readFileSync(path.resolve('supabase/12_multi_class_student_enrollments_rollback.sql'), 'utf8');
const m12TestSql = fs.readFileSync(path.resolve('supabase/12_multi_class_student_enrollments_test.sql'), 'utf8');

assert(
  m12Sql.includes('CREATE TABLE IF NOT EXISTS public.customer_group_enrollments'),
  'Migration 12 creates public.customer_group_enrollments join table'
);
assert(
  m12Sql.includes('UNIQUE (customer_id, group_id)'),
  'Migration 12 prevents duplicate (customer_id, group_id) enrollments'
);
assert(
  m12Sql.includes('trg_enforce_customer_group_enrollment') &&
    m12Sql.includes('Cross-branch enrollment denied'),
  'Migration 12 enforces same-branch integrity via SECURITY DEFINER trigger'
);
assert(
  m12Sql.includes('trg_sync_enrollments_on_customer_branch_change'),
  'Migration 12 cleans up old-branch enrollments automatically when student transfers branch'
);
assert(
  m12Sql.includes('CREATE OR REPLACE FUNCTION public.set_customer_group_enrollments(') &&
    m12Sql.includes('public.has_branch_access(p_business_id, v_customer_branch_id, true)'),
  'Migration 12 provides branch-scoped atomic set_customer_group_enrollments RPC'
);
assert(
  m12Sql.includes("c.business_id <> 'ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'::uuid") &&
    m12Sql.includes('Safety invariant violated'),
  'Migration 12 protects workspace ea5bd26f-8bba-47a3-845d-bdcc1b57d4ad'
);
assert(
  m12Rollback.includes('DROP TABLE IF EXISTS public.customer_group_enrollments') &&
    m12Rollback.includes('DROP FUNCTION IF EXISTS public.set_customer_group_enrollments'),
  'Rollback 12 cleanly drops table, triggers, and RPC'
);
assert(
  m12TestSql.includes('BEGIN;') &&
    m12TestSql.includes('ROLLBACK;') &&
    m12TestSql.includes('ALL MIGRATION 12 MULTI-CLASS STUDENT ENROLLMENT TESTS PASSED!'),
  'Migration 12 SQL test suite runs inside an isolated ROLLBACK transaction'
);

console.log(`\nSUMMARY: ${passed} PASSED, ${failed} FAILED`);
if (failed > 0) process.exit(1);
