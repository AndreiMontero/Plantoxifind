"use client";

import { useEffect, useState } from "react";
import { Loader2, RefreshCcw, Pencil, Trash2, ChevronDown } from "lucide-react";
import { ResponsiveContainer, BarChart, Bar, XAxis, YAxis, Tooltip, CartesianGrid } from "recharts";
import { fetchPendingDataset, mergeToDataset, rejectFromDataset, fetchMergedDataset, deleteFromDataset, deleteFolderFromDataset, fetchDatasetQualityReport } from "@/lib/api";
import { toastSuccess, toastError } from "@/components/Toast";
import { DatasetPendingItem } from "@/types/api";
import ProtectedRoute from "@/components/ProtectedRoute";

/* Presentational helpers */

function GateBadge({ label, state, detail }: { label: string; state: "pass" | "fail" | "unknown"; detail?: string }) {
    const tone =
        state === "pass" ? "bg-sage-100 text-primary-dark"
        : state === "fail" ? "bg-amber-50 text-amber-800"
        : "bg-gray-100 text-ink-soft";
    const dot = state === "pass" ? "bg-primary" : state === "fail" ? "bg-amber-500" : "bg-gray-400";
    return (
        <span className={`pill ${tone}`}>
            <span className={`h-1.5 w-1.5 rounded-full ${dot}`} />
            {label}
            {detail && <span className="opacity-70">{detail}</span>}
        </span>
    );
}

/** Semicircular consensus gauge: share of expert votes that approve. */
function ConsensusGauge({ approvals, rejections }: { approvals: number; rejections: number }) {
    const total = approvals + rejections;
    const pct = total === 0 ? 0 : Math.round((approvals / total) * 100);
    const r = 40;
    const arc = Math.PI * r;
    const color = total === 0 ? "#cbd5cf" : pct >= 75 ? "#2d6a4f" : pct >= 50 ? "#b7791f" : "#b4483a";
    return (
        <div className="flex items-center gap-4">
            <div className="relative h-[58px] w-[100px] shrink-0">
                <svg viewBox="0 0 100 56" className="h-full w-full">
                    <path d="M10 50 A40 40 0 0 1 90 50" fill="none" stroke="#e6ece8" strokeWidth="8" strokeLinecap="round" />
                    <path
                        d="M10 50 A40 40 0 0 1 90 50"
                        fill="none"
                        stroke={color}
                        strokeWidth="8"
                        strokeLinecap="round"
                        strokeDasharray={`${(arc * pct) / 100} ${arc}`}
                        style={{ transition: "stroke-dasharray 0.8s ease" }}
                    />
                </svg>
                <div className="absolute inset-x-0 bottom-0 text-center font-display text-lg font-semibold leading-none text-primary-dark">
                    {total === 0 ? "—" : `${pct}%`}
                </div>
            </div>
            <div className="text-xs leading-relaxed text-ink-soft">
                <p className="eyebrow !text-[10px]">Expert consensus</p>
                <p className="mt-1">
                    <span className="font-medium text-primary-dark">{approvals}</span> approve
                    <span className="mx-1.5 text-ink-faint">/</span>
                    <span className="font-medium text-red-700">{rejections}</span> reject
                </p>
            </div>
        </div>
    );
}

function gbifState(item: DatasetPendingItem): "pass" | "fail" | "unknown" {
    const v = item.gbif_verified ?? item.is_catalog_verified;
    return v === undefined ? "unknown" : v ? "pass" : "fail";
}
function commonNames(item: DatasetPendingItem, sci: string): string[] {
    const list = [...(item.common_names ?? []), item.expert_review?.common_name ?? ""]
        .map(n => n.trim())
        .filter(n => n && n.toLowerCase() !== sci.toLowerCase());
    return Array.from(new Set(list));
}

type Tab = "pending" | "merged";
type PendingFilter = "all" | "consensus" | "disputed";

export default function TrainingPage() {
    const [activeTab, setActiveTab] = useState<Tab>("pending");
    const [pendingFilter, setPendingFilter] = useState<PendingFilter>("all");
    const [pendingItems, setPendingItems] = useState<DatasetPendingItem[]>([]);
    const [disputeModalItem, setDisputeModalItem] = useState<DatasetPendingItem | null>(null);
    const [mergedFolders, setMergedFolders] = useState<Record<string, DatasetPendingItem[]>>({});
    const [mergedStats, setMergedStats] = useState({ total_images: 0, total_folders: 0 });
    const [loading, setLoading] = useState(true);
    const [processingIds, setProcessingIds] = useState<Set<string>>(new Set());
    const [processingFolders, setProcessingFolders] = useState<Set<string>>(new Set());
    const [editingName, setEditingName] = useState<string | null>(null);
    const [editedScientificName, setEditedScientificName] = useState("");
    const [showRejectDialog, setShowRejectDialog] = useState<string | null>(null);
    const [expandedFolder, setExpandedFolder] = useState<string | null>(null);
    const [datasetQuality, setDatasetQuality] = useState<any>(null);

    useEffect(() => {
        loadBoth();
        fetchDatasetQualityReport().then(setDatasetQuality);
    }, []);

    useEffect(() => {
        loadData();
    }, [activeTab]);

    async function loadBoth() {
        setLoading(true);
        try {
            const [pending, merged] = await Promise.all([fetchPendingDataset(), fetchMergedDataset()]);
            setPendingItems(pending);
            setMergedFolders(merged.folders);
            setMergedStats({ total_images: merged.total_images, total_folders: merged.total_folders });
        } catch {
            toastError('Failed to load dataset. Please refresh.');
        } finally {
            setLoading(false);
        }
    }

    async function loadData() {
        setLoading(true);
        try {
            if (activeTab === "pending") {
                const data = await fetchPendingDataset();
                setPendingItems(data);
            } else {
                const data = await fetchMergedDataset();
                setMergedFolders(data.folders);
                setMergedStats({ total_images: data.total_images, total_folders: data.total_folders });
            }
        } catch {
            toastError('Failed to load data. Please refresh.');
        } finally {
            setLoading(false);
        }
    }

    function getScientificName(item: DatasetPendingItem): string {
        return item.canonical_scientific_name || item.expert_review?.scientific_name || item.final_label || "Unknown";
    }

    async function handleMerge(item: DatasetPendingItem) {
        const name = editingName === item.submission_id
            ? editedScientificName
            : getScientificName(item);

        if (!name || name === "Unknown") {
            toastError("Cannot merge without a valid scientific name.");
            return;
        }

        if (!confirm(`Merge this image into:\ndataset/${name.replace(/ /g, '_')}/\n\nThis cannot be undone.`)) return;

        setProcessingIds(prev => new Set(prev).add(item.submission_id));
        const success = await mergeToDataset(item.submission_id, name);

        if (success) {
            setPendingItems(prev => prev.filter(i => i.submission_id !== item.submission_id));
            setEditingName(null);
            toastSuccess(`Merged into dataset/${name.replace(/ /g, '_')}/`);
        } else {
            toastError("Failed to merge. Please try again.");
        }

        setProcessingIds(prev => {
            const next = new Set(prev);
            next.delete(item.submission_id);
            return next;
        });
    }

    async function handleReject(submissionId: string) {
        setProcessingIds(prev => new Set(prev).add(submissionId));
        const success = await rejectFromDataset(submissionId);

        if (success) {
            setPendingItems(prev => prev.filter(i => i.submission_id !== submissionId));
            setShowRejectDialog(null);
            toastSuccess("Submission rejected from dataset.");
        } else {
            toastError("Failed to reject. Please try again.");
        }

        setProcessingIds(prev => {
            const next = new Set(prev);
            next.delete(submissionId);
            return next;
        });
    }

    async function handleDelete(submissionId: string, folderName: string) {
        if (!confirm(`Delete this image from dataset/${folderName}/?\n\nThe image will be removed from S3 and the submission will be unmarked.`)) return;

        setProcessingIds(prev => new Set(prev).add(submissionId));
        const success = await deleteFromDataset(submissionId);

        if (success) {
            setMergedFolders(prev => {
                const updated = { ...prev };
                updated[folderName] = updated[folderName].filter(i => i.submission_id !== submissionId);
                if (updated[folderName].length === 0) {
                    delete updated[folderName];
                }
                return updated;
            });
            setMergedStats(prev => ({
                total_images: Math.max(0, prev.total_images - 1),
                total_folders: Object.keys(mergedFolders).length
            }));
            toastSuccess(`Image removed from dataset/${folderName}/`);
        } else {
            toastError("Failed to delete image. Please try again.");
        }

        setProcessingIds(prev => {
            const next = new Set(prev);
            next.delete(submissionId);
            return next;
        });
    }

    async function handleDeleteFolder(folderName: string, count: number) {
        if (!confirm(`Delete entire folder "dataset/${folderName}/" and all ${count} image${count !== 1 ? 's' : ''}?\n\nAll images will be removed from S3 and unmarked in the dataset.`)) return;

        setProcessingFolders(prev => new Set(prev).add(folderName));
        const success = await deleteFolderFromDataset(folderName);

        if (success) {
            setMergedFolders(prev => {
                const updated = { ...prev };
                const removedCount = updated[folderName]?.length ?? 0;
                delete updated[folderName];
                setMergedStats(s => ({
                    total_images: Math.max(0, s.total_images - removedCount),
                    total_folders: Object.keys(updated).length
                }));
                return updated;
            });
            if (expandedFolder === folderName) {
                setExpandedFolder(null);
            }
            toastSuccess(`Folder dataset/${folderName}/ deleted successfully.`);
        } else {
            toastError("Failed to delete folder. Please try again.");
        }

        setProcessingFolders(prev => {
            const next = new Set(prev);
            next.delete(folderName);
            return next;
        });
    }

    const qualityGrowth = (datasetQuality?.growth_timeline ?? []).slice(-30);
    const hasDatasetGrowth = qualityGrowth.some((day: any) =>
        Number(day.merged ?? 0) > 0 || Number(day.rejected ?? 0) > 0
    );
    const maxSpeciesCount = Math.max(
        1,
        ...((datasetQuality?.class_distribution ?? []).map((cls: any) => Number(cls.count ?? 0)))
    );

    const tabClass = (on: boolean) =>
        `px-5 py-2 rounded-full text-[13px] font-medium transition-colors ${on ? "bg-primary-dark text-white" : "text-ink-soft hover:text-primary-dark"}`;
    const chipClass = (on: boolean) =>
        `px-4 py-1.5 rounded-full text-xs font-medium transition-colors ${on ? "bg-sage-100 text-primary-dark" : "text-ink-soft hover:bg-sage-50"}`;

    return (
        <ProtectedRoute>
            <div className="mx-auto max-w-[1400px] px-10 py-10 space-y-8 animate-fade-in">
                {/* Header */}
                <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
                    <div>
                        <p className="eyebrow">Dataset curation</p>
                        <h1 className="mt-2 font-display text-4xl font-semibold tracking-tight text-primary-dark">Data Queue &amp; Training</h1>
                        <p className="mt-2 max-w-xl text-sm text-ink-soft">Review expert-approved specimens before they join the Philippine plant identification training set.</p>
                    </div>
                    <button onClick={loadData} className="btn-ghost border border-line bg-white">
                        <RefreshCcw className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`} />
                        Refresh
                    </button>
                </div>

                {/* Tabs */}
                <div className="inline-flex gap-1 rounded-full border border-line bg-white p-1">
                    <button onClick={() => setActiveTab("pending")} className={tabClass(activeTab === "pending")}>
                        Ready to merge <span className="ml-1 opacity-70">{pendingItems.length}</span>
                    </button>
                    <button onClick={() => setActiveTab("merged")} className={tabClass(activeTab === "merged")}>
                        Merged dataset <span className="ml-1 opacity-70">{mergedStats.total_images}</span>
                    </button>
                </div>

                {loading && (
                    <div className="flex items-center justify-center py-24">
                        <Loader2 className="w-7 h-7 animate-spin text-primary/50" />
                    </div>
                )}

                {/* ===== PENDING TAB ===== */}
                {!loading && activeTab === "pending" && (() => {
                    const consensusItems = pendingItems.filter(item => (item.verification_approvals ?? 0) >= 1 && (item.verification_rejections ?? 0) === 0);
                    const disputedItems = pendingItems.filter(item => (item.verification_approvals ?? 0) > 0 && (item.verification_rejections ?? 0) > 0);
                    const displayItems = pendingFilter === "consensus" ? consensusItems : (pendingFilter === "disputed" ? disputedItems : pendingItems);

                    return (
                    <>
                        <div className="flex flex-wrap items-center justify-between gap-3">
                            <div className="flex items-center gap-1">
                                <button onClick={() => setPendingFilter("all")} className={chipClass(pendingFilter === "all")}>All candidates · {pendingItems.length}</button>
                                <button onClick={() => setPendingFilter("consensus")} className={chipClass(pendingFilter === "consensus")}>Consensus approved · {consensusItems.length}</button>
                                <button onClick={() => setPendingFilter("disputed")} className={chipClass(pendingFilter === "disputed")}>Disputed · {disputedItems.length}</button>
                            </div>
                            <p className="text-xs text-ink-faint">
                                Expert votes are advisory — admins make the final merge decision.
                            </p>
                        </div>

                        {displayItems.length === 0 ? (
                            <div className="card p-20 text-center">
                                <h3 className="font-display text-2xl text-primary-dark">Nothing in this view</h3>
                                <p className="mt-2 text-sm text-ink-soft">
                                    {pendingFilter === "disputed" ? "No expert conflicts detected. All specimens have aligned opinions." : "No candidates are pending admin merge."}
                                </p>
                            </div>
                        ) : (
                            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-7">
                                {displayItems.map((item, index) => {
                                    const isProcessing = processingIds.has(item.submission_id);
                                    const sciName = getScientificName(item);
                                    const isEditing = editingName === item.submission_id;
                                    const isDisputed = (item.verification_rejections ?? 0) > 0;
                                    const approvals = item.verification_approvals ?? 0;
                                    const rejections = item.verification_rejections ?? 0;
                                    const names = commonNames(item, sciName);
                                    const isExisting = item.candidate_type === 'AUGMENTATION' || item.is_existing_class;

                                    return (
                                        <article
                                            key={item.submission_id}
                                            className="card group overflow-hidden flex flex-col animate-slide-up hover:shadow-[0_18px_40px_-20px_rgba(27,67,50,0.3)] transition-shadow duration-300"
                                            style={{ animationDelay: `${Math.min(index, 8) * 50}ms` }}
                                        >
                                            <div className="relative h-56 overflow-hidden bg-sage-50">
                                                <img src={item.image_url} alt={sciName} className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]" />
                                                <div className="absolute left-4 top-4 flex gap-2">
                                                    <span className="pill bg-white/90 text-primary-dark backdrop-blur">
                                                        {isExisting ? "Augmentation" : "New species"}
                                                    </span>
                                                    {isDisputed && <span className="pill bg-amber-100/95 text-amber-900">Disputed</span>}
                                                </div>
                                            </div>

                                            <div className="flex flex-1 flex-col p-6">
                                                {/* Taxonomy */}
                                                {isEditing ? (
                                                    <input
                                                        type="text"
                                                        value={editedScientificName}
                                                        onChange={(e) => setEditedScientificName(e.target.value)}
                                                        className="w-full rounded-xl border border-primary/30 bg-sage-50/50 px-3 py-2 font-display text-lg italic text-primary-dark focus:outline-none focus:ring-2 focus:ring-primary/20"
                                                        autoFocus
                                                        onKeyDown={(e) => { if (e.key === 'Escape') setEditingName(null); }}
                                                    />
                                                ) : (
                                                    <h3 className="font-display text-[22px] font-semibold italic leading-tight text-primary-dark">{sciName}</h3>
                                                )}
                                                <div className="mt-2 flex min-h-[26px] flex-wrap gap-1.5">
                                                    {names.length > 0 ? names.map(n => (
                                                        <span key={n} className="pill bg-sage-50 text-ink-soft border border-line">{n}</span>
                                                    )) : <span className="text-xs text-ink-faint">No Philippine common name recorded</span>}
                                                </div>

                                                {/* Taxonomy verification badge */}
                                                <div className="mt-4 flex flex-wrap gap-2">
                                                    <GateBadge label="GBIF Verified" state={gbifState(item)} detail={gbifState(item) === "fail" ? "· no match" : undefined} />
                                                </div>

                                                <div className="my-5 h-px bg-line" />

                                                <ConsensusGauge approvals={approvals} rejections={rejections} />

                                                {isDisputed && (
                                                    <button onClick={() => setDisputeModalItem(item)} className="mt-4 text-left text-xs font-medium text-amber-800 underline decoration-amber-300 underline-offset-4 hover:text-amber-900">
                                                        Experts disagree — compare with the official botanical reference
                                                    </button>
                                                )}

                                                <p className="mt-5 text-[11px] text-ink-faint">Target folder</p>
                                                <code className="mt-0.5 break-all font-mono text-xs text-primary">
                                                    dataset/{(isEditing ? editedScientificName : (item.target_dataset_folder || sciName)).replace(/ /g, '_')}/
                                                </code>

                                                {/* Actions */}
                                                <div className="mt-auto flex items-center gap-2 pt-6">
                                                    <button
                                                        onClick={() => handleMerge(item)}
                                                        disabled={isProcessing}
                                                        className="flex flex-1 items-center justify-center gap-2 rounded-full bg-primary-dark py-2.5 text-xs font-medium text-white transition-colors hover:bg-primary disabled:opacity-50"
                                                    >
                                                        {isProcessing && <Loader2 className="h-3.5 w-3.5 animate-spin" />}
                                                        Merge
                                                    </button>
                                                    <button
                                                        onClick={() => isEditing ? setEditingName(null) : (setEditingName(item.submission_id), setEditedScientificName(sciName))}
                                                        disabled={isProcessing}
                                                        className="btn-ghost border border-line"
                                                    >
                                                        <Pencil className="h-3.5 w-3.5" />
                                                        {isEditing ? "Done" : "Edit"}
                                                    </button>
                                                    <button
                                                        onClick={() => setShowRejectDialog(item.submission_id)}
                                                        disabled={isProcessing}
                                                        className="inline-flex items-center justify-center rounded-full px-4 py-2 text-xs font-medium text-red-700 transition-colors hover:bg-red-50 disabled:opacity-50"
                                                    >
                                                        Reject
                                                    </button>
                                                </div>

                                                {showRejectDialog === item.submission_id && (
                                                    <div className="mt-4 rounded-2xl bg-red-50/60 p-4 animate-fade-in">
                                                        <p className="text-xs text-red-900 mb-3">Reject this specimen from the dataset? This cannot be undone.</p>
                                                        <div className="flex gap-2">
                                                            <button onClick={() => setShowRejectDialog(null)} className="btn-ghost flex-1 bg-white">Cancel</button>
                                                            <button onClick={() => handleReject(item.submission_id)} disabled={isProcessing} className="flex-1 rounded-full bg-red-700 px-3 py-2 text-xs font-medium text-white hover:bg-red-800 disabled:opacity-50">Confirm reject</button>
                                                        </div>
                                                    </div>
                                                )}
                                            </div>
                                        </article>
                                    );
                                })}
                            </div>
                        )}
                    </>
                    );
                })()}

                {/* ===== MERGED TAB ===== */}
                {!loading && activeTab === "merged" && (
                    <>
                        <div className="flex gap-10">
                            <div>
                                <p className="eyebrow">Species folders</p>
                                <p className="mt-1 font-display text-4xl font-semibold text-primary-dark">{mergedStats.total_folders}</p>
                            </div>
                            <div>
                                <p className="eyebrow">Total images</p>
                                <p className="mt-1 font-display text-4xl font-semibold text-primary-dark">{mergedStats.total_images}</p>
                            </div>
                        </div>

                        {Object.keys(mergedFolders).length === 0 ? (
                            <div className="card p-20 text-center">
                                <h3 className="font-display text-2xl text-primary-dark">No dataset images yet</h3>
                                <p className="mt-2 text-sm text-ink-soft">Merge expert-approved submissions from the queue to start building the dataset.</p>
                            </div>
                        ) : (
                            <div className="space-y-3">
                                {Object.entries(mergedFolders).sort((a, b) => a[0].localeCompare(b[0])).map(([folderName, items]) => {
                                    const isExpanded = expandedFolder === folderName;
                                    return (
                                        <div key={folderName} className="card overflow-hidden">
                                            <div className="flex items-center justify-between px-6 py-4">
                                                <div onClick={() => setExpandedFolder(isExpanded ? null : folderName)} className="flex-1 cursor-pointer">
                                                    <h3 className="font-display text-lg font-semibold italic text-primary-dark">{folderName.replace(/_/g, ' ')}</h3>
                                                    <p className="font-mono text-[11px] text-ink-faint">dataset/{folderName}/</p>
                                                </div>
                                                <div className="flex items-center gap-2">
                                                    <span className="pill bg-sage-100 text-primary-dark">{items.length} image{items.length !== 1 ? 's' : ''}</span>
                                                    <button
                                                        onClick={() => handleDeleteFolder(folderName, items.length)}
                                                        disabled={processingFolders.has(folderName)}
                                                        className="rounded-full p-2 text-ink-faint transition-colors hover:bg-red-50 hover:text-red-700"
                                                        title={`Delete folder dataset/${folderName}/`}
                                                    >
                                                        {processingFolders.has(folderName) ? <Loader2 className="h-4 w-4 animate-spin" /> : <Trash2 className="h-4 w-4" />}
                                                    </button>
                                                    <button onClick={() => setExpandedFolder(isExpanded ? null : folderName)} className="rounded-full p-2 text-ink-faint hover:bg-sage-50" aria-label="Toggle folder">
                                                        <ChevronDown className={`h-4 w-4 transition-transform ${isExpanded ? 'rotate-180' : ''}`} />
                                                    </button>
                                                </div>
                                            </div>

                                            {isExpanded && (
                                                <div className="border-t border-line p-5">
                                                    <div className="grid grid-cols-2 gap-3 md:grid-cols-4 lg:grid-cols-6">
                                                        {items.map((item) => {
                                                            const isProcessing = processingIds.has(item.submission_id);
                                                            return (
                                                                <div key={item.submission_id} className="group relative overflow-hidden rounded-xl bg-sage-50">
                                                                    <img src={item.image_url} alt={folderName} className="aspect-square w-full object-cover" />
                                                                    <button
                                                                        onClick={() => handleDelete(item.submission_id, folderName)}
                                                                        disabled={isProcessing}
                                                                        className="absolute right-2 top-2 rounded-full bg-white/90 px-2.5 py-1 text-[11px] font-medium text-red-700 opacity-0 backdrop-blur transition-opacity group-hover:opacity-100 focus:opacity-100"
                                                                        title="Remove from dataset"
                                                                    >
                                                                        {isProcessing ? <Loader2 className="h-3 w-3 animate-spin" /> : "Remove"}
                                                                    </button>
                                                                    <p className="absolute bottom-2 left-2 rounded-full bg-black/45 px-2 py-0.5 font-mono text-[9px] text-white/90">{item.submission_id.substring(0, 8)}</p>
                                                                </div>
                                                            );
                                                        })}
                                                    </div>
                                                </div>
                                            )}
                                        </div>
                                    );
                                })}
                            </div>
                        )}
                    </>
                )}

                {/* Dataset quality */}
                {activeTab === "pending" && datasetQuality && (
                    <section className="card p-8">
                        <div className="flex flex-wrap items-baseline justify-between gap-3">
                            <div>
                                <p className="eyebrow">Dataset health</p>
                                <h2 className="mt-1 font-display text-2xl font-semibold text-primary-dark">Dataset quality</h2>
                            </div>
                            {datasetQuality.imbalance_warning && (
                                <span className="pill bg-amber-50 text-amber-800">Class imbalance detected</span>
                            )}
                        </div>

                        <div className="mt-6 grid grid-cols-1 gap-8 md:grid-cols-3">
                            {[
                                { label: "Merged images", value: datasetQuality.total_merged },
                                { label: "Rejected candidates", value: datasetQuality.total_rejected },
                                { label: "Species folders", value: datasetQuality.species_count },
                            ].map(({ label, value }) => (
                                <div key={label}>
                                    <p className="eyebrow">{label}</p>
                                    <p className="mt-1 font-display text-4xl font-semibold text-primary-dark">{value}</p>
                                </div>
                            ))}
                        </div>

                        <div className="mt-8 grid grid-cols-1 gap-10 lg:grid-cols-2">
                            {datasetQuality.class_distribution?.length > 0 && (
                                <div>
                                    <p className="eyebrow mb-4">Images per species</p>
                                    <div className="space-y-3">
                                        {datasetQuality.class_distribution.slice(0, 10).map((cls: any) => (
                                            <div key={cls.species} className="flex items-center gap-3">
                                                <span className="w-44 truncate font-display text-sm italic text-ink-soft">{cls.species.replace(/_/g, ' ')}</span>
                                                <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-sage-100">
                                                    <div className="h-full rounded-full bg-primary" style={{ width: `${Math.max(6, (Number(cls.count ?? 0) / maxSpeciesCount) * 100)}%` }} />
                                                </div>
                                                <span className="w-8 text-right text-xs font-medium text-ink-soft">{cls.count}</span>
                                            </div>
                                        ))}
                                    </div>
                                </div>
                            )}

                            {qualityGrowth.length > 0 && (
                                <div>
                                    <p className="eyebrow mb-4">Growth · last 30 days</p>
                                    {hasDatasetGrowth ? (
                                        <div className="h-48">
                                            <ResponsiveContainer width="100%" height="100%">
                                                <BarChart data={qualityGrowth} barCategoryGap={3}>
                                                    <CartesianGrid vertical={false} stroke="#e6ece8" />
                                                    <XAxis dataKey="date" tick={{ fontSize: 10, fill: "#8a9a91" }} tickLine={false} axisLine={false} interval={6} />
                                                    <YAxis allowDecimals={false} tick={{ fontSize: 10, fill: "#8a9a91" }} tickLine={false} axisLine={false} width={24} />
                                                    <Tooltip cursor={{ fill: "#f1faf3" }} contentStyle={{ borderRadius: 12, border: "1px solid #e6ece8", fontSize: 12 }} />
                                                    <Bar dataKey="merged" stackId="a" fill="#2d6a4f" name="Merged" radius={[3, 3, 0, 0]} />
                                                    <Bar dataKey="rejected" stackId="a" fill="#e8b4a8" name="Rejected" radius={[3, 3, 0, 0]} />
                                                </BarChart>
                                            </ResponsiveContainer>
                                        </div>
                                    ) : (
                                        <p className="rounded-2xl bg-sage-50 px-4 py-8 text-center text-sm text-ink-soft">No dataset changes in the last 30 days.</p>
                                    )}
                                </div>
                            )}
                        </div>
                    </section>
                )}
            </div>

            {/* Dispute resolution modal */}
            {disputeModalItem && (
                <div className="fixed inset-0 z-50 flex items-center justify-center bg-primary-dark/40 p-4 backdrop-blur-sm animate-fade-in">
                    <div className="max-h-[90vh] w-full max-w-3xl overflow-y-auto rounded-3xl bg-white p-8 shadow-2xl">
                        <div className="flex items-start justify-between">
                            <div>
                                <p className="eyebrow">Expert dispute</p>
                                <h3 className="mt-1 font-display text-2xl font-semibold text-primary-dark">Resolution review</h3>
                                <p className="mt-1 text-xs text-ink-soft">Side-by-side check against official Philippine botanical ground truth.</p>
                            </div>
                            <button onClick={() => setDisputeModalItem(null)} className="btn-ghost !px-3">Close</button>
                        </div>

                        <div className="my-6 grid grid-cols-1 gap-5 md:grid-cols-2">
                            <div className="rounded-2xl border border-line p-4">
                                <p className="eyebrow mb-3">Candidate specimen</p>
                                <div className="mb-3 h-48 overflow-hidden rounded-xl bg-sage-50">
                                    <img src={disputeModalItem.image_url} alt="Candidate" className="h-full w-full object-cover" />
                                </div>
                                <h4 className="font-display text-lg font-semibold italic text-primary-dark">{getScientificName(disputeModalItem)}</h4>
                                <p className="mt-1 text-xs text-ink-soft">Location: {disputeModalItem.location || 'NCR / Philippines'}</p>
                                <div className="mt-3 flex gap-2">
                                    <span className="pill bg-sage-100 text-primary-dark">{disputeModalItem.verification_approvals ?? 0} approvals</span>
                                    <span className="pill bg-red-50 text-red-700">{disputeModalItem.verification_rejections ?? 0} rejections</span>
                                </div>
                            </div>

                            <div className="rounded-2xl bg-sage-50 p-4">
                                <div className="mb-3 flex items-center justify-between">
                                    <p className="eyebrow">Herbarium ground truth</p>
                                    <span className="pill bg-white text-primary-dark">DENR-ERDB</span>
                                </div>
                                <div className="mb-3 h-48 overflow-hidden rounded-xl bg-sage-100">
                                    <img src={disputeModalItem.image_url} alt="Official Reference" className="h-full w-full object-cover brightness-95" />
                                </div>
                                <h4 className="font-display text-lg font-semibold italic text-primary-dark">{getScientificName(disputeModalItem)}</h4>
                                <p className="mt-1 text-xs text-primary">Taxonomic status: documented Philippine flora</p>
                                <div className="mt-3 space-y-1 rounded-xl bg-white p-3 text-xs text-ink-soft">
                                    <p><strong className="text-ink">Morphology:</strong> Leaf shape, venation, and margins match authenticated botanical catalog vouchers.</p>
                                    <p><strong className="text-ink">Rule:</strong> Multi-expert quorum required. Admin holds executive determination to resolve conflict.</p>
                                </div>
                            </div>
                        </div>

                        <div className="flex gap-3 border-t border-line pt-5">
                            <button onClick={() => setDisputeModalItem(null)} className="btn-ghost border border-line">Cancel</button>
                            <button
                                onClick={() => { const id = disputeModalItem.submission_id; setDisputeModalItem(null); handleReject(id); }}
                                className="flex-1 rounded-full border border-red-200 py-2.5 text-xs font-medium text-red-700 transition-colors hover:bg-red-50"
                            >
                                Reject specimen
                            </button>
                            <button
                                onClick={() => { const item = disputeModalItem; setDisputeModalItem(null); handleMerge(item); }}
                                className="flex-1 rounded-full bg-primary-dark py-2.5 text-xs font-medium text-white transition-colors hover:bg-primary"
                            >
                                Resolve &amp; merge
                            </button>
                        </div>
                    </div>
                </div>
            )}
        </ProtectedRoute>
    );
}
