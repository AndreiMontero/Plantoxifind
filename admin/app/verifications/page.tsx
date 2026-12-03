"use client";

import { useEffect, useState } from "react";
import { ExternalLink, Loader2 } from "lucide-react";
import { fetchPendingVerifications, approveVerification, rejectVerification } from "@/lib/api";
import { VerificationRequest } from "@/types/api";
import ProtectedRoute from "@/components/ProtectedRoute";
import { toastSuccess, toastError } from "@/components/Toast";

export default function VerificationsPage() {
    const [verifications, setVerifications] = useState<VerificationRequest[]>([]);
    const [loading, setLoading] = useState(true);
    const [processingId, setProcessingId] = useState<string | null>(null);
    const [selectedImage, setSelectedImage] = useState<string | null>(null);
    const [selectedImageLabel, setSelectedImageLabel] = useState("Verification Image");
    const [showRejectDialog, setShowRejectDialog] = useState<string | null>(null);
    const [rejectionReason, setRejectionReason] = useState("");

    useEffect(() => {
        loadVerifications();
    }, []);

    async function loadVerifications() {
        setLoading(true);
        const data = await fetchPendingVerifications();
        setVerifications(data);
        setLoading(false);
    }

    async function handleApprove(verificationId: string) {
        if (!confirm('Approve this verification? The user will be granted Expert role.')) return;

        setProcessingId(verificationId);
        const success = await approveVerification(verificationId);
        if (success) {
            setVerifications(verifications.filter(v => v.verification_id !== verificationId));
            toastSuccess('Verification approved — user is now an Expert.');
        } else {
            toastError('Failed to approve verification. Please try again.');
        }
        setProcessingId(null);
    }

    async function handleReject(verificationId: string) {
        if (!rejectionReason.trim()) {
            toastError('Please enter a rejection reason.');
            return;
        }
        if (!confirm('Reject this verification request? The user will be notified.')) return;

        setProcessingId(verificationId);
        const success = await rejectVerification(verificationId, rejectionReason);
        if (success) {
            setVerifications(verifications.filter(v => v.verification_id !== verificationId));
            setShowRejectDialog(null);
            setRejectionReason("");
            toastSuccess('Verification rejected — user has been notified.');
        } else {
            toastError('Failed to reject verification. Please try again.');
        }
        setProcessingId(null);
    }

    function formatDate(dateString: string): string {
        const date = new Date(dateString);
        const now = new Date();
        const diffMs = now.getTime() - date.getTime();
        const diffHours = Math.floor(diffMs / 3600000);
        const diffDays = Math.floor(diffHours / 24);

        if (diffHours < 1) return 'Just now';
        if (diffHours < 24) return `${diffHours} hour${diffHours > 1 ? 's' : ''} ago`;
        if (diffDays < 7) return `${diffDays} day${diffDays > 1 ? 's' : ''} ago`;
        return date.toLocaleDateString();
    }

    function openImagePreview(imageUrl: string, label: string) {
        setSelectedImageLabel(label);
        setSelectedImage(imageUrl);
    }

    function renderImagePanel(label: string, imageUrl?: string, emptyText = "No image provided") {
        return (
            <div
                className={`relative h-full min-h-[220px] overflow-hidden rounded-2xl bg-sage-50 group ${imageUrl ? 'cursor-zoom-in' : ''}`}
                onClick={() => imageUrl && openImagePreview(imageUrl, label)}
            >
                {imageUrl ? (
                    <>
                        <img src={imageUrl} alt={label} className="absolute inset-0 h-full w-full object-cover transition-transform duration-500 group-hover:scale-[1.03]" />
                        <span className="absolute left-3 top-3 pill bg-white/90 text-primary-dark backdrop-blur">{label}</span>
                        <span className="absolute bottom-3 right-3 pill bg-primary-dark/80 text-white opacity-0 transition-opacity group-hover:opacity-100">Click to expand</span>
                    </>
                ) : (
                    <div className="flex h-full min-h-[220px] items-center justify-center text-sm text-ink-faint">{emptyText}</div>
                )}
            </div>
        );
    }

    return (
        <ProtectedRoute>
            <div className="mx-auto max-w-[1400px] px-10 py-10 space-y-8 animate-fade-in">
                {/* Header */}
                <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
                    <div>
                        <p className="eyebrow">Credential review</p>
                        <h1 className="mt-2 font-display text-4xl font-semibold tracking-tight text-primary-dark">Expert Verification</h1>
                        <p className="mt-2 text-sm text-ink-soft">Review and approve expert credential requests.</p>
                    </div>
                    <span className="pill bg-sage-100 text-primary-dark !px-4 !py-2 !text-xs">
                        {verifications.length} pending request{verifications.length !== 1 ? 's' : ''}
                    </span>
                </div>

                {loading ? (
                    <div className="flex items-center justify-center py-24">
                        <Loader2 className="w-7 h-7 animate-spin text-primary/50" />
                    </div>
                ) : verifications.length === 0 ? (
                    <div className="card p-20 text-center">
                        <h3 className="font-display text-2xl text-primary-dark">No pending verifications</h3>
                        <p className="mx-auto mt-2 max-w-sm text-sm text-ink-soft">
                            All verification requests have been processed. New expert applications will appear here.
                        </p>
                    </div>
                ) : (
                    <div className="grid grid-cols-1 gap-7 2xl:grid-cols-2">
                        {verifications.map((verification, index) => (
                            <article
                                key={verification.verification_id}
                                className="card overflow-hidden animate-slide-up"
                                style={{ animationDelay: `${Math.min(index, 6) * 60}ms` }}
                            >
                                <div className="grid grid-cols-1 md:grid-cols-5">
                                    {/* Applicant */}
                                    <div className="flex flex-col p-7 md:col-span-3">
                                        <div className="flex items-start justify-between gap-3">
                                            <div className="flex items-center gap-4 min-w-0">
                                                <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-sage-100 font-display text-lg font-semibold text-primary-dark">
                                                    {(verification.full_name || "?").trim().charAt(0).toUpperCase()}
                                                </div>
                                                <div className="min-w-0">
                                                    <h3 className="truncate font-display text-xl font-semibold text-primary-dark">{verification.full_name}</h3>
                                                    <p className="truncate text-sm text-ink-soft">{verification.email}</p>
                                                </div>
                                            </div>
                                            <span className="pill shrink-0 bg-gray-100 text-ink-soft">{formatDate(verification.submitted_at)}</span>
                                        </div>

                                        <dl className="mt-6 grid grid-cols-2 gap-5 border-y border-line py-5">
                                            <div>
                                                <dt className="eyebrow !text-[10px]">Profession</dt>
                                                <dd className="mt-1 text-sm font-medium text-ink">{verification.profession}</dd>
                                            </div>
                                            <div>
                                                <dt className="eyebrow !text-[10px]">PRC ID number</dt>
                                                <dd className="mt-1 font-mono text-sm font-medium text-ink">{verification.prc_id_number}</dd>
                                            </div>
                                        </dl>

                                        <a
                                            href="https://verification.prc.gov.ph/"
                                            target="_blank"
                                            rel="noopener noreferrer"
                                            className="group mt-5 inline-flex w-fit items-center gap-1.5 text-xs font-medium text-primary underline decoration-sage-300 underline-offset-4 hover:text-primary-dark"
                                        >
                                            Verify on PRC Portal
                                            <ExternalLink className="h-3.5 w-3.5 transition-transform group-hover:translate-x-0.5" />
                                        </a>

                                        {/* Actions */}
                                        <div className="mt-auto flex gap-3 pt-7">
                                            <button
                                                onClick={() => handleApprove(verification.verification_id)}
                                                disabled={processingId === verification.verification_id}
                                                className="flex-1 rounded-full bg-primary-dark px-4 py-2.5 text-xs font-medium text-white transition-colors hover:bg-primary disabled:opacity-50"
                                            >
                                                {processingId === verification.verification_id ? 'Processing...' : 'Approve & Grant Expert Role'}
                                            </button>
                                            <button
                                                onClick={() => setShowRejectDialog(verification.verification_id)}
                                                disabled={processingId === verification.verification_id}
                                                className="rounded-full px-5 py-2.5 text-xs font-medium text-red-700 transition-colors hover:bg-red-50 disabled:opacity-50"
                                            >
                                                Reject Application
                                            </button>
                                        </div>
                                    </div>

                                    {/* Document */}
                                    <div className="p-3 md:col-span-2 md:pl-0">
                                        {renderImagePanel("PRC ID Document", verification.prc_id_image_url, "No document image provided")}
                                    </div>
                                </div>

                                {/* Reject dialog */}
                                {showRejectDialog === verification.verification_id && (
                                    <div className="border-t border-red-100 bg-red-50/50 p-6 animate-fade-in">
                                        <h4 className="eyebrow !text-red-800">Reason for rejection</h4>
                                        <textarea
                                            value={rejectionReason}
                                            onChange={(e) => setRejectionReason(e.target.value)}
                                            placeholder="Enter detailed reason for rejection..."
                                            className="mt-3 min-h-[80px] w-full resize-y rounded-xl border border-red-200 bg-white p-3 text-sm focus:border-red-400 focus:outline-none focus:ring-2 focus:ring-red-500/20"
                                            rows={3}
                                        />
                                        <div className="mt-3 flex gap-2">
                                            <button
                                                onClick={() => { setShowRejectDialog(null); setRejectionReason(""); }}
                                                className="btn-ghost flex-1 bg-white"
                                            >
                                                Cancel
                                            </button>
                                            <button
                                                onClick={() => handleReject(verification.verification_id)}
                                                disabled={!rejectionReason.trim()}
                                                className="flex-1 rounded-full bg-red-700 px-3 py-2 text-xs font-medium text-white hover:bg-red-800 disabled:opacity-50"
                                            >
                                                Confirm Rejection
                                            </button>
                                        </div>
                                    </div>
                                )}
                            </article>
                        ))}
                    </div>
                )}

                {/* Image Modal */}
                {selectedImage && (
                    <div
                        className="fixed inset-0 z-50 flex items-center justify-center bg-primary-dark/90 p-4 backdrop-blur-sm"
                        onClick={() => setSelectedImage(null)}
                    >
                        <div className="relative flex max-h-full w-full max-w-5xl flex-col items-center">
                            <img
                                src={selectedImage}
                                alt={`${selectedImageLabel} Full Size`}
                                className="max-h-[85vh] max-w-full rounded-2xl object-contain shadow-2xl"
                            />
                            <button
                                onClick={() => setSelectedImage(null)}
                                className="mt-4 rounded-full bg-white px-6 py-2 text-sm font-medium text-primary-dark transition-colors hover:bg-sage-100"
                            >
                                Close Preview
                            </button>
                        </div>
                    </div>
                )}
            </div>
        </ProtectedRoute>
    );
}
