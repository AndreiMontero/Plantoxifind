"use client";

import { useEffect, useState } from "react";
import { RefreshCcw, Send } from "lucide-react";
import ProtectedRoute from "@/components/ProtectedRoute";
import { fetchAuthSession } from 'aws-amplify/auth';
import { toastSuccess, toastError } from "@/components/Toast";

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || '';

async function getAuthHeaders(): Promise<Record<string, string>> {
    try {
        const session = await fetchAuthSession();
        const token = session.tokens?.idToken?.toString();
        if (token) return { 'Authorization': token, 'Content-Type': 'application/json' };
    } catch { }
    return { 'Content-Type': 'application/json' };
}

interface Report {
    submission_id: string;
    user_id: string;
    notes: string;
    location: string;
    timestamp: string;
    image_url: string;
    status?: string;
    moderation_message?: string;
    reports?: Array<{
        report_id: string;
        reporter_id: string;
        reason: string;
        timestamp: string;
    }>;
    report_count?: number;
}

interface CommentReport {
    target_type?: 'COMMENT';
    comment_id: string;
    submission_id: string;
    user_id: string;
    expert_name?: string;
    expert_role?: string;
    comment_type?: string;
    comment_text: string;
    proposed_label?: string;
    timestamp: string;
    reports?: Array<{
        report_id: string;
        reporter_id: string;
        reason: string;
        timestamp: string;
    }>;
    report_count?: number;
}

type ModalAction = 'flag' | 'delete' | null;

export default function ReportsPage() {
    const [reports, setReports] = useState<Report[]>([]);
    const [commentReports, setCommentReports] = useState<CommentReport[]>([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState<string | null>(null);

    // Detail view state
    const [selectedReport, setSelectedReport] = useState<Report | null>(null);
    const [activeTab, setActiveTab] = useState<'reported' | 'comments' | 'appeal'>('reported');

    // Modal state
    const [modalAction, setModalAction] = useState<ModalAction>(null);
    const [modalSubmissionId, setModalSubmissionId] = useState<string>('');
    const [modalMessage, setModalMessage] = useState('');
    const [modalLoading, setModalLoading] = useState(false);

    const fetchReports = async () => {
        setLoading(true);
        setError(null);
        try {
            const headers = await getAuthHeaders();
            const response = await fetch(`${API_BASE_URL}/admin/reports`, { headers });
            if (response.status === 401 || response.status === 403) {
                throw new Error("Session expired. Please refresh the page and log in again.");
            }
            if (!response.ok) throw new Error(`Failed to fetch reports (${response.status})`);
            const data = await response.json();
            setReports(data.reports || []);
            setCommentReports(data.comment_reports || []);
        } catch (err) {
            setError(err instanceof Error ? err.message : "An error occurred");
        } finally {
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchReports();
    }, []);

    const openModal = (action: ModalAction, submissionId: string) => {
        setModalAction(action);
        setModalSubmissionId(submissionId);
        setModalMessage(
            action === 'flag'
                ? 'Your post has been flagged for review. Please edit your post to comply with community guidelines.'
                : 'Your post has been permanently removed for violating community guidelines.'
        );
    };

    const closeModal = () => {
        setModalAction(null);
        setModalSubmissionId('');
        setModalMessage('');
        setModalLoading(false);
    };

    const handleModalSubmit = async () => {
        if (!modalMessage.trim()) return;
        setModalLoading(true);

        try {
            const headers = await getAuthHeaders();
            const endpoint = modalAction === 'flag'
                ? `${API_BASE_URL}/admin/moderate/flag`
                : `${API_BASE_URL}/admin/moderate/delete`;

            const response = await fetch(endpoint, {
                method: 'POST',
                headers,
                body: JSON.stringify({
                    submission_id: modalSubmissionId,
                    message: modalMessage,
                }),
            });

            if (response.ok) {
                setReports(reports.filter(r => r.submission_id !== modalSubmissionId));
                toastSuccess(modalAction === 'flag' ? 'Post flagged — user notified.' : 'Post permanently deleted.');
                closeModal();
            } else {
                const errData = await response.json().catch(() => ({}));
                toastError(errData.error || 'Action failed. Please try again.');
                setModalLoading(false);
            }
        } catch (err) {
            alert(`Error: ${err instanceof Error ? err.message : String(err)}`);
            setModalLoading(false);
        }
    };

    const handleDismiss = async (submissionId: string) => {
        if (!confirm("Are you sure? This will clear the reports and return the post to public view.")) return;
        try {
            const headers = await getAuthHeaders();
            const response = await fetch(`${API_BASE_URL}/admin/reports/dismiss/${submissionId}`, {
                method: 'POST',
                headers,
            });
            if (response.ok) {
                setReports(reports.filter(r => r.submission_id !== submissionId));
                toastSuccess('Reports dismissed — post restored to public view.');
            } else {
                const errData = await response.json().catch(() => ({}));
                toastError(errData.error || 'Failed to dismiss reports.');
            }
        } catch {
            toastError('Network error. Please try again.');
        }
    };

    const handleDismissComment = async (commentId: string) => {
        if (!confirm("Clear reports for this comment?")) return;
        try {
            const headers = await getAuthHeaders();
            const response = await fetch(`${API_BASE_URL}/admin/comments/${commentId}/reports/dismiss`, {
                method: 'POST',
                headers,
            });
            if (response.ok) {
                setCommentReports(commentReports.filter(c => c.comment_id !== commentId));
                toastSuccess('Comment reports dismissed.');
            } else {
                const errData = await response.json().catch(() => ({}));
                toastError(errData.error || 'Failed to dismiss comment reports.');
            }
        } catch {
            toastError('Network error. Please try again.');
        }
    };

    const handleDeleteComment = async (commentId: string) => {
        if (!confirm("Delete this comment permanently?")) return;
        try {
            const headers = await getAuthHeaders();
            const response = await fetch(`${API_BASE_URL}/admin/comments/${commentId}`, {
                method: 'DELETE',
                headers,
            });
            if (response.ok) {
                setCommentReports(commentReports.filter(c => c.comment_id !== commentId));
                toastSuccess('Comment deleted.');
            } else {
                const errData = await response.json().catch(() => ({}));
                toastError(errData.error || 'Failed to delete comment.');
            }
        } catch {
            toastError('Network error. Please try again.');
        }
    };

    const ghostBtn = "rounded-full px-4 py-2 text-xs font-medium text-ink-soft transition-colors hover:bg-sage-100/60 hover:text-primary-dark";
    const flagBtn = "rounded-full border border-amber-200 bg-amber-50 px-4 py-2 text-xs font-medium text-amber-800 transition-colors hover:bg-amber-100";
    const deleteBtn = "rounded-full bg-red-700 px-4 py-2 text-xs font-medium text-white transition-colors hover:bg-red-800";

    const ReasonList = ({ reports, detailed = false }: { reports: NonNullable<Report['reports']>; detailed?: boolean }) => (
        <div className="rounded-2xl bg-sage-50/70 p-4">
            <p className="eyebrow !text-[10px] mb-3">Report reasons{detailed ? ` · ${reports.length}` : ''}</p>
            <ul className="space-y-2.5">
                {reports.map((r, i) => (
                    <li key={i} className="flex items-start gap-3 text-sm text-ink">
                        <span className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-red-400" />
                        <div>
                            <span className="font-medium">{r.reason}</span>
                            <p className="mt-0.5 text-xs text-ink-faint">
                                Reported by <span className="font-mono">{r.reporter_id.slice(0, detailed ? 12 : 8)}...</span>
                                {detailed && r.timestamp ? ` · ${new Date(r.timestamp).toLocaleString()}` : ''}
                            </p>
                        </div>
                    </li>
                ))}
            </ul>
        </div>
    );

    const tabClass = (on: boolean) =>
        `flex items-center gap-2 rounded-full px-5 py-2 text-[13px] font-medium transition-colors ${on ? 'bg-primary-dark text-white' : 'text-ink-soft hover:text-primary-dark'}`;
    const countClass = (on: boolean) =>
        `rounded-full px-1.5 py-0.5 text-[10px] font-medium ${on ? 'bg-white/20 text-white' : 'bg-sage-100 text-primary-dark'}`;

    return (
        <ProtectedRoute>
            <div className="mx-auto max-w-[1400px] px-10 py-10 space-y-8 animate-fade-in">
                <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
                    <div>
                        <p className="eyebrow">Moderation</p>
                        <h1 className="mt-2 font-display text-4xl font-semibold tracking-tight text-primary-dark">Reports</h1>
                        <p className="mt-2 text-sm text-ink-soft">Review reported and flagged content.</p>
                    </div>
                    <button onClick={() => fetchReports()} className="btn-ghost border border-line bg-white">
                        <RefreshCcw className={`h-3.5 w-3.5 ${loading ? 'animate-spin' : ''}`} />
                        Refresh Queue
                    </button>
                </div>

                {/* Tab Toggle */}
                {!loading && !error && (() => {
                    const appealCount = reports.filter(r => r.status === 'FLAGGED' && !(r.report_count && r.report_count > 0)).length;
                    const reportedCount = reports.filter(r => r.report_count && r.report_count > 0).length;
                    const commentCount = commentReports.length;
                    return (
                        <div className="inline-flex gap-1 rounded-full border border-line bg-white p-1">
                            <button onClick={() => setActiveTab('reported')} className={tabClass(activeTab === 'reported')}>
                                Reported Posts
                                {reportedCount > 0 && <span className={countClass(activeTab === 'reported')}>{reportedCount}</span>}
                            </button>
                            <button onClick={() => setActiveTab('comments')} className={tabClass(activeTab === 'comments')}>
                                Reported Comments
                                {commentCount > 0 && <span className={countClass(activeTab === 'comments')}>{commentCount}</span>}
                            </button>
                            <button onClick={() => setActiveTab('appeal')} className={tabClass(activeTab === 'appeal')}>
                                Appeal in Progress
                                {appealCount > 0 && <span className={countClass(activeTab === 'appeal')}>{appealCount}</span>}
                            </button>
                        </div>
                    );
                })()}

                {loading ? (
                    <div className="flex min-h-[400px] items-center justify-center">
                        <div className="h-7 w-7 animate-spin rounded-full border-2 border-primary/40 border-t-transparent" />
                    </div>
                ) : error ? (
                    <div className="card p-10 text-center">
                        <p className="font-display text-xl text-red-800">{error}</p>
                    </div>
                ) : reports.length === 0 && commentReports.length === 0 ? (
                    <div className="flex min-h-[50vh] items-center justify-center">
                        <div className="card w-full max-w-lg p-16 text-center">
                            <h3 className="font-display text-3xl text-primary-dark">All caught up</h3>
                            <p className="mt-2 mb-8 text-sm text-ink-soft">The moderation queue is empty. Great job keeping the ecosystem safe.</p>
                            <span className="pill bg-sage-100 text-primary-dark">
                                <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-primary" />
                                System monitoring active
                            </span>
                        </div>
                    </div>
                ) : (() => {
                    const appealPosts = activeTab === 'appeal'
                        ? reports.filter(r => r.status === 'FLAGGED' && !(r.report_count && r.report_count > 0))
                        : [];
                    const communityReports = activeTab === 'reported'
                        ? reports.filter(r => r.report_count && r.report_count > 0)
                        : [];

                    if (activeTab === 'comments') {
                        if (commentReports.length === 0) {
                            return (
                                <div className="card p-20 text-center">
                                    <h3 className="font-display text-2xl text-primary-dark">No reported comments</h3>
                                    <p className="mt-2 text-sm text-ink-soft">Comment reports appear here separately from post reports.</p>
                                </div>
                            );
                        }

                        return (
                            <div className="grid grid-cols-1 gap-5">
                                {commentReports.map(comment => (
                                    <article key={comment.comment_id} className="card p-7 transition-shadow hover:shadow-[0_18px_40px_-24px_rgba(27,67,50,0.3)]">
                                        <div className="flex flex-col gap-6 lg:flex-row lg:items-start lg:justify-between">
                                            <div className="min-w-0 flex-1">
                                                <div className="mb-4 flex flex-wrap items-center gap-2">
                                                    <span className="pill bg-red-50 text-red-700">
                                                        Comment report{(comment.report_count ?? 0) > 1 ? 's' : ''}
                                                    </span>
                                                    <span className="pill bg-sage-100 text-primary-dark">
                                                        {comment.comment_type === 'EXPERT_OPINION' ? 'Expert Opinion' : 'Community Comment'}
                                                    </span>
                                                    <span className="text-xs text-ink-faint">#{comment.comment_id.substring(0, 8)} · {new Date(Number(comment.timestamp) * 1000).toLocaleString()}</span>
                                                </div>

                                                <p className="text-sm text-ink-soft">
                                                    By <span className="font-medium text-ink">{comment.expert_name || 'Unknown user'}</span>
                                                    {comment.expert_role ? ` (${comment.expert_role})` : ''}
                                                </p>
                                                <h3 className="mt-2 font-display text-xl italic leading-snug text-primary-dark">&quot;{comment.comment_text || "No comment text"}&quot;</h3>
                                                {comment.proposed_label && (
                                                    <p className="mt-3 text-sm text-primary">Proposed label: <span className="font-display italic">{comment.proposed_label}</span></p>
                                                )}

                                                {comment.reports && comment.reports.length > 0 && (
                                                    <div className="mt-5"><ReasonList reports={comment.reports} /></div>
                                                )}
                                            </div>
                                            <div className="flex shrink-0 items-center gap-2 lg:flex-col lg:items-stretch">
                                                <button onClick={() => handleDeleteComment(comment.comment_id)} className={deleteBtn}>Delete Comment</button>
                                                <button onClick={() => handleDismissComment(comment.comment_id)} className={ghostBtn}>Dismiss Reports</button>
                                            </div>
                                        </div>
                                    </article>
                                ))}
                            </div>
                        );
                    }

                    const renderCard = (report: Report, isAppeal: boolean) => (
                        <article
                            key={report.submission_id}
                            onClick={() => setSelectedReport(report)}
                            className="card group cursor-pointer overflow-hidden transition-shadow hover:shadow-[0_18px_40px_-24px_rgba(27,67,50,0.3)]"
                        >
                            <div className="flex flex-col md:flex-row">
                                <div className="relative h-56 w-full shrink-0 overflow-hidden bg-sage-50 md:h-auto md:min-h-[260px] md:w-64">
                                    <img
                                        src={report.image_url}
                                        alt="Flagged content"
                                        className="absolute inset-0 h-full w-full object-cover transition-transform duration-500 group-hover:scale-[1.04]"
                                    />
                                    <span className={`pill absolute left-4 top-4 ${isAppeal ? 'bg-amber-100/95 text-amber-900' : 'bg-white/90 text-red-700'} backdrop-blur`}>
                                        {isAppeal ? 'Appeal' : 'Reported'}
                                    </span>
                                </div>
                                <div className="flex flex-1 flex-col p-7">
                                    <div className="flex flex-wrap items-center gap-2">
                                        {isAppeal ? (
                                            <span className="pill bg-amber-50 text-amber-800">Awaiting user edit</span>
                                        ) : (
                                            <span className="pill bg-red-50 text-red-700">
                                                {report.report_count} report{(report.report_count ?? 0) > 1 ? 's' : ''}
                                            </span>
                                        )}
                                        <span className="text-xs text-ink-faint">#{report.submission_id.substring(0, 8)} · {new Date(report.timestamp).toLocaleString()}</span>
                                    </div>

                                    <h3 className="mt-3 font-display text-xl italic leading-snug text-primary-dark">&quot;{report.notes || "No description provided"}&quot;</h3>

                                    {isAppeal && report.moderation_message && (
                                        <div className="mt-4 rounded-2xl bg-amber-50/70 p-4">
                                            <p className="eyebrow !text-[10px] !text-amber-700 mb-1.5">Message sent to user</p>
                                            <p className="text-sm text-amber-900">{report.moderation_message}</p>
                                        </div>
                                    )}

                                    {!isAppeal && report.reports && report.reports.length > 0 && (
                                        <div className="mt-4"><ReasonList reports={report.reports} /></div>
                                    )}

                                    <div onClick={e => e.stopPropagation()} className="mt-auto flex flex-wrap items-center justify-between gap-3 pt-6">
                                        <button
                                            onClick={() => setSelectedReport(report)}
                                            className="text-xs font-medium text-primary underline decoration-sage-300 underline-offset-4 hover:text-primary-dark"
                                        >
                                            View Details
                                        </button>
                                        <div className="flex flex-wrap items-center gap-2">
                                            {isAppeal ? (
                                                <>
                                                    <button onClick={() => handleDismiss(report.submission_id)} className={ghostBtn}>Dismiss Appeal</button>
                                                    <button onClick={() => openModal('delete', report.submission_id)} className={deleteBtn}>Permanently Delete</button>
                                                </>
                                            ) : (
                                                <>
                                                    <button onClick={() => handleDismiss(report.submission_id)} className={ghostBtn}>Dismiss Reports</button>
                                                    <button onClick={() => openModal('flag', report.submission_id)} className={flagBtn}>Flag for Appeal</button>
                                                    <button onClick={() => openModal('delete', report.submission_id)} className={deleteBtn}>Permanently Delete</button>
                                                </>
                                            )}
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </article>
                    );

                    const activeList = activeTab === 'appeal' ? appealPosts : communityReports;

                    if (activeList.length === 0) {
                        return (
                            <div className="card p-20 text-center">
                                <h3 className="font-display text-2xl text-primary-dark">
                                    {activeTab === 'appeal' ? 'No posts in appeal' : 'No reported posts'}
                                </h3>
                                <p className="mt-2 text-sm text-ink-soft">
                                    {activeTab === 'appeal' ? 'No posts are currently awaiting user edits.' : 'No community reports to review.'}
                                </p>
                            </div>
                        );
                    }

                    return (
                        <div className="grid grid-cols-1 gap-5">
                            {activeList.map(r => renderCard(r, activeTab === 'appeal'))}
                        </div>
                    );
                })()}
            </div>

            {/* Detail View Modal */}
            {selectedReport && (() => {
                const r = selectedReport;
                const isAppeal = r.status === 'FLAGGED' && !(r.report_count && r.report_count > 0);
                return (
                    <div className="fixed inset-0 z-50 flex items-center justify-center bg-primary-dark/40 p-4 backdrop-blur-sm" onClick={() => setSelectedReport(null)}>
                        <div className="max-h-[90vh] w-full max-w-2xl overflow-y-auto rounded-3xl bg-white shadow-2xl" onClick={e => e.stopPropagation()}>
                            <div className="flex items-start justify-between px-8 pt-8">
                                <div>
                                    <p className="eyebrow">{isAppeal ? 'Appeal in progress' : 'Community report'}</p>
                                    <h3 className="mt-1 font-display text-2xl font-semibold text-primary-dark">{isAppeal ? 'Appeal in Progress' : 'Community Report Review'}</h3>
                                    <p className="mt-1 font-mono text-[11px] text-ink-faint">ID: {r.submission_id}</p>
                                </div>
                                <button onClick={() => setSelectedReport(null)} className="btn-ghost !px-3">Close</button>
                            </div>

                            <div className="space-y-5 p-8">
                                {r.image_url && (
                                    <img src={r.image_url} alt="Post" className="h-64 w-full rounded-2xl object-cover" />
                                )}

                                <div>
                                    {isAppeal ? (
                                        <span className="pill bg-amber-50 text-amber-800">Awaiting user edit</span>
                                    ) : (
                                        <span className="pill bg-red-50 text-red-700">{r.report_count} community report{(r.report_count ?? 0) > 1 ? 's' : ''}</span>
                                    )}
                                </div>

                                <div className="rounded-2xl border border-line p-5">
                                    <p className="eyebrow !text-[10px] mb-3">Post details</p>
                                    <p className="font-display text-lg italic text-primary-dark">{r.notes || 'No description provided'}</p>
                                    <dl className="mt-4 grid grid-cols-1 gap-3 text-sm sm:grid-cols-2">
                                        {r.location && (
                                            <div><dt className="text-[11px] text-ink-faint">Location</dt><dd className="text-ink">{r.location}</dd></div>
                                        )}
                                        <div><dt className="text-[11px] text-ink-faint">Posted</dt><dd className="text-ink">{new Date(r.timestamp).toLocaleString()}</dd></div>
                                        <div className="sm:col-span-2"><dt className="text-[11px] text-ink-faint">User</dt><dd className="font-mono text-xs text-ink">{r.user_id}</dd></div>
                                    </dl>
                                </div>

                                {isAppeal && r.moderation_message && (
                                    <div className="rounded-2xl bg-amber-50/70 p-5">
                                        <p className="eyebrow !text-[10px] !text-amber-700 mb-1.5">Message sent to user</p>
                                        <p className="text-sm text-amber-900">{r.moderation_message}</p>
                                    </div>
                                )}

                                {!isAppeal && r.reports && r.reports.length > 0 && <ReasonList reports={r.reports} detailed />}

                                <div className="flex flex-wrap items-center justify-end gap-2 border-t border-line pt-5">
                                    {isAppeal ? (
                                        <>
                                            <button onClick={() => { handleDismiss(r.submission_id); setSelectedReport(null); }} className={ghostBtn}>Dismiss Appeal</button>
                                            <button onClick={() => { setSelectedReport(null); openModal('delete', r.submission_id); }} className={deleteBtn}>Permanently Delete</button>
                                        </>
                                    ) : (
                                        <>
                                            <button onClick={() => { handleDismiss(r.submission_id); setSelectedReport(null); }} className={ghostBtn}>Dismiss Reports</button>
                                            <button onClick={() => { setSelectedReport(null); openModal('flag', r.submission_id); }} className={flagBtn}>Flag for Appeal</button>
                                            <button onClick={() => { setSelectedReport(null); openModal('delete', r.submission_id); }} className={deleteBtn}>Permanently Delete</button>
                                        </>
                                    )}
                                </div>
                            </div>
                        </div>
                    </div>
                );
            })()}

            {/* Moderation Modal */}
            {modalAction && (
                <div className="fixed inset-0 z-50 flex items-center justify-center bg-primary-dark/40 backdrop-blur-sm animate-fade-in">
                    <div className="mx-4 w-full max-w-lg overflow-hidden rounded-3xl bg-white shadow-2xl">
                        <div className="flex items-start justify-between px-8 pt-8">
                            <div>
                                <p className="eyebrow">{modalAction === 'flag' ? 'Moderation' : 'Destructive action'}</p>
                                <h3 className="mt-1 font-display text-2xl font-semibold text-primary-dark">
                                    {modalAction === 'flag' ? 'Flag for Appeal' : 'Permanently Delete'}
                                </h3>
                                <p className="mt-1 text-xs text-ink-soft">
                                    {modalAction === 'flag'
                                        ? 'The user will be notified and can edit their post.'
                                        : 'The post will be permanently removed. This cannot be undone.'}
                                </p>
                            </div>
                            <button onClick={closeModal} className="btn-ghost !px-3">Close</button>
                        </div>

                        <div className="px-8 py-6">
                            <label className="mb-2 block text-sm font-medium text-ink">Message to User</label>
                            <textarea
                                value={modalMessage}
                                onChange={(e) => setModalMessage(e.target.value)}
                                rows={4}
                                className="w-full resize-none rounded-2xl border border-line px-4 py-3 text-sm focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20"
                                placeholder="Explain why this action is being taken..."
                            />
                            <p className="mt-2 text-xs text-ink-faint">This message will be shown to the user in their notifications.</p>
                        </div>

                        <div className="flex items-center justify-end gap-2 border-t border-line bg-sage-50/50 px-8 py-4">
                            <button onClick={closeModal} disabled={modalLoading} className={ghostBtn}>Cancel</button>
                            <button
                                onClick={handleModalSubmit}
                                disabled={modalLoading || !modalMessage.trim()}
                                className={`flex items-center gap-2 rounded-full px-5 py-2.5 text-xs font-medium text-white transition-colors disabled:cursor-not-allowed disabled:opacity-50 ${modalAction === 'flag' ? 'bg-amber-600 hover:bg-amber-700' : 'bg-red-700 hover:bg-red-800'}`}
                            >
                                {modalLoading ? (
                                    <div className="h-4 w-4 animate-spin rounded-full border-2 border-white border-t-transparent" />
                                ) : (
                                    <Send className="h-3.5 w-3.5" />
                                )}
                                {modalAction === 'flag' ? 'Flag & Notify User' : 'Delete & Warn User'}
                            </button>
                        </div>
                    </div>
                </div>
            )}
        </ProtectedRoute>
    );
}
