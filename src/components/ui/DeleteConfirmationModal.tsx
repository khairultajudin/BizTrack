import React, { useEffect, useState } from 'react';
import { AlertTriangle, Trash2, X } from 'lucide-react';
import { supabase } from '../../lib/supabase';

interface DeleteConfirmationModalProps {
  isOpen: boolean;
  onClose: () => void;
  onConfirm: () => void;
  entityType: 'student' | 'class' | 'teacher' | 'payment' | 'expense';
  entityId: string;
  entityName: string;
  businessId: string;
}

export const DeleteConfirmationModal: React.FC<DeleteConfirmationModalProps> = ({
  isOpen,
  onClose,
  onConfirm,
  entityType,
  entityId,
  entityName,
}) => {
  const [impact, setImpact] = useState<string[]>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (isOpen && entityId) {
      analyzeImpact();
    }
  }, [isOpen, entityId]);

  const analyzeImpact = async () => {
    setLoading(true);
    const impacts: string[] = [];

    try {
      if (entityType === 'student') {
        const { count } = await supabase.from('payments').select('*', { count: 'exact', head: true }).eq('customer_id', entityId);
        if (count && count > 0) impacts.push(`This will delete ${count} payment records associated with this student.`);
      }

      if (entityType === 'class') {
        const { count: enrollCount, error: enrollErr } = await supabase
          .from('customer_group_enrollments')
          .select('*', { count: 'exact', head: true })
          .eq('group_id', entityId);

        let affectedStudents = enrollCount || 0;
        if (enrollErr) {
          const { count: legacyCount } = await supabase
            .from('customers')
            .select('*', { count: 'exact', head: true })
            .eq('assigned_group_id', entityId);
          affectedStudents = legacyCount || 0;
        }
        if (affectedStudents > 0) {
          impacts.push(`This will unassign ${affectedStudents} active student${affectedStudents === 1 ? '' : 's'} from this class.`);
        }
      }

      if (entityType === 'teacher') {
        const { count } = await supabase.from('groups').select('*', { count: 'exact', head: true }).eq('teacher_id', entityId);
        if (count && count > 0) impacts.push(`This will unassign the teacher from ${count} active classes.`);
      }

      setImpact(impacts);
    } catch (e) {
      console.error('Impact analysis failed', e);
    }

    setLoading(false);
  };

  if (!isOpen) return null;

  return (
    <div
      className="modal-overlay"
      role="dialog"
      aria-modal="true"
      aria-label="Confirm Deletion"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div className="modal-dialog modal-dialog-sm">
        <div className="modal-header modal-header-danger">
          <h2 className="modal-title">
            <AlertTriangle size={20} />
            Confirm Deletion
          </h2>
          <button type="button" onClick={onClose} className="modal-close-btn" aria-label="Close modal">
            <X size={20} />
          </button>
        </div>
        
        <div className="modal-body">
          <p className="text-secondary" style={{ marginBottom: '1rem' }}>
            Are you sure you want to delete <strong>{entityName}</strong>?
          </p>

          {loading ? (
            <p className="text-sm text-muted">Analyzing impact...</p>
          ) : impact.length > 0 ? (
            <div style={{ backgroundColor: '#FEFCE8', border: '1px solid #FDE047', padding: '0.875rem 1rem', borderRadius: '0.5rem', marginBottom: '1rem' }}>
              <span className="text-sm" style={{ fontWeight: 700, color: '#854D0E', display: 'block', marginBottom: '0.35rem' }}>Impact Analysis:</span>
              <ul style={{ paddingLeft: '1.25rem', fontSize: '0.875rem', color: '#A16207', display: 'flex', flexDirection: 'column', gap: '0.25rem' }}>
                {impact.map((imp, i) => <li key={i}>{imp}</li>)}
              </ul>
            </div>
          ) : (
            <p className="text-sm text-muted" style={{ marginBottom: '1rem' }}>This action will soft-delete the record. No financial history will be permanently lost.</p>
          )}

          <div className="flex justify-end gap-2 mt-4">
            <button
              type="button"
              onClick={onClose}
              className="btn btn-ghost"
            >
              Cancel
            </button>
            <button
              type="button"
              onClick={() => {
                onConfirm();
                onClose();
              }}
              className="btn btn-danger"
            >
              <Trash2 size={16} />
              Yes, Archive Record
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
