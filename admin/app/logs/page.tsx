"use client";

import { useEffect, useState, useCallback } from "react";
import {
    ShieldAlert, RefreshCcw, Loader2, ChevronDown,
    UserCog, UserX, UserCheck, UserMinus, CheckCircle,
    XCircle, GitMerge, Trash2, Flag, ShieldOff, Settings,
    FileCheck, Download, Leaf,
} from "lucide-react";
import { fetchAdminLogs } from "@/lib/api";
import { AdminLog } from "@/types/api";
import ProtectedRoute from "@/components/ProtectedRoute";
import ExportModal from "@/components/ExportModal";

const ACTION_META: Record<string, { label: string; icon: React.ElementType; color: string; bg: string }> = {
    ROLE_CHANGED:            { label: "Role Changed",            icon: UserCog,    color: "text-blue-600",   bg: "bg-blue-50" },
    USER_DISABLED:           { label: "User Disabled",           icon: UserX,      color: "text-red-600",    bg: "bg-red-50" },
    USER_ENABLED:            { label: "User Enabled",            icon: UserCheck,  color: "text-green-600",  bg: "bg-green-50" },
    USER_DELETED:            { label: "User Deleted",            icon: UserMinus,  color: "text-red-700",    bg: "bg-red-50" },
    VERIFICATION_APPROVED:   { label: "Verification Approved",   icon: CheckCircle,color: "text-green-600",  bg: "bg-green-50" },
    VERIFICATION_REJECTED:   { label: "Verification Rejected",   icon: XCircle,    color: "text-red-600",    bg: "bg-red-50" },
    SUBMISSION_REVIEWED:     { label: "Submission Reviewed",     icon: FileCheck,  color: "text-blue-600",   bg: "bg-blue-50" },
    DATASET_MERGED:          { label: "Dataset Merged",          icon: GitMerge,   color: "text-emerald-600",bg: "bg-emerald-50" },
    DATASET_REJECTED:        { label: "Dataset Rejected",        icon: XCircle,    color: "text-orange-600", bg: "bg-orange-50" },
    POST_FLAGGED:            { label: "Post Flagged",            icon: Flag,       color: "text-yellow-600", bg: "bg-yellow-50" },
    POST_DELETED:            { label: "Post Deleted",            icon: Trash2,     color: "text-red-600",    bg: "bg-red-50" },
    REPORT_DISMISSED:        { label: "Report Dismissed",        icon: ShieldOff,  color: "text-gray-600",   bg: "bg-gray-50" },
    SETTINGS_UPDATED:        { label: "Settings Updated",        icon: Settings,   color: "text-purple-600", bg: "bg-purple-50" },
    PLANT_CREATED:           { label: "Plant Created",           icon: Leaf,       color: "text-green-600",  bg: "bg-green-50" },
    PLANT_UPDATED:           { label: "Plant Updated",           icon: Leaf,       color: "text-blue-600",   bg: "bg-blue-50" },
    PLANT_DELETED:           { label: "Plant Deleted",           icon: Trash2,     color: "text-red-600",    bg: "bg-red-50" },
};

const ALL_ACTIONS = Object.keys(ACTION_META);

function formatTimestamp(ts: string) {
    const d = new Date(ts);
    return d.toLocaleString("en-US", {
        month: "short", day: "numeric", year: "numeric",
        hour: "2-digit", minute: "2-digit",
    });
}

function formatDetails(action: string, details: Record<string, unknown>): string {
    if (action === "ROLE_CHANGED") return `→ ${details.new_role}`;
    if (action === "VERIFICATION_APPROVED") return `${details.name || details.user || ""}`;
    if (action === "VERIFICATION_REJECTED") return details.reason ? `Reason: ${details.reason}` : "";
    if (action === "SUBMISSION_REVIEWED") return `${details.scientific_name || ""} · ${details.verdict || ""}`;
    if (action === "DATASET_MERGED") return `${details.scientific_name || ""}`;
    if (action === "PLANT_CREATED" || action === "PLANT_UPDATED" || action === "PLANT_DELETED") {
        return `${details.common_name || ""}`;
    }
    if (action === "POST_FLAGGED" || action === "POST_DELETED") return String(details.post_title || "").slice(0, 60);
    return "";
}

export default function LogsPage() {
    const [logs, setLogs] = useState<AdminLog[]>([]);
    const [loading, setLoading] = useState(true);
    const [loadingMore, setLoadingMore] = useState(false);
    const [cursor, setCursor] = useState<string | null>(null);
    const [hasMore, setHasMore] = useState(false);
    const [filterAction, setFilterAction] = useState<string>("ALL");
    const [showExport, setShowExport] = useState(false);

    const load = useCallback(async (reset = false) => {
        if (reset) setLoading(true); else setLoadingMore(true);
        const result = await fetchAdminLogs(50, reset ? undefined : cursor ?? undefined);
        setLogs(prev => reset ? result.logs : [...prev, ...result.logs]);
        setCursor(result.next_cursor);
        setHasMore(!!result.next_cursor);
        if (reset) setLoading(false); else setLoadingMore(false);
    }, [cursor]);

    useEffect(() => { load(true); }, []);

    const filtered = filterAction === "ALL"
        ? logs
        : logs.filter(l => l.action === filterAction);

    return (
        <ProtectedRoute>
            <div className="p-8 space-y-6 animate-fade-in">
                {/* Header */}
                <div className="flex items-end justify-between">
                    <div>
                        <h1 className="text-3xl font-display font-bold text-primary uppercase tracking-tight flex items-center gap-3">
                            <ShieldAlert className="w-7 h-7" />
                            Audit Log
                        </h1>
                        <p className="text-sm text-gray-500 mt-1">
                            All admin actions — who did what and when.
                        </p>
                    </div>
                    <div className="flex items-center gap-2">
                        <button
                            onClick={() => setShowExport(true)}
                            className="flex items-center gap-2 px-4 py-2 bg-primary text-white rounded-lg shadow-sm hover:bg-primary/90 transition-colors text-sm font-medium"
                        >
                            <Download className="w-3.5 h-3.5" />
                            Export
                        </button>
                        <button
                            onClick={() => load(true)}
                            className="flex items-center gap-2 px-4 py-2 bg-surface-light rounded-lg border border-line shadow-sm hover:bg-gray-50 transition-colors text-sm font-medium text-gray-600"
                        >
                            <RefreshCcw className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`} />
                            Refresh
                        </button>
                    </div>
                </div>
                {showExport && <ExportModal onClose={() => setShowExport(false)} />}

                {/* Filter bar */}
                <div className="flex flex-wrap gap-2">
                    <button
                        onClick={() => setFilterAction("ALL")}
                        className={`px-3 py-1.5 rounded-lg text-xs font-bold border transition-colors ${filterAction === "ALL" ? "bg-primary text-white border-primary" : "bg-surface-light text-gray-500 border-line hover:border-gray-300"}`}
                    >
                        All Actions
                    </button>
                    {ALL_ACTIONS.map(action => {
                        const meta = ACTION_META[action];
                        return (
                            <button
                                key={action}
                                onClick={() => setFilterAction(action)}
                                className={`px-3 py-1.5 rounded-lg text-xs font-bold border transition-colors ${filterAction === action ? "bg-primary text-white border-primary" : "bg-surface-light text-gray-500 border-line hover:border-gray-300"}`}
                            >
                                {meta.label}
                            </button>
                        );
                    })}
                </div>

                {/* Log table */}
                <div className="bg-surface-light border border-line rounded-lg overflow-hidden shadow-sm">
                    {loading ? (
                        <div className="flex items-center justify-center py-20">
                            <Loader2 className="w-6 h-6 animate-spin text-gray-400" />
                        </div>
                    ) : filtered.length === 0 ? (
                        <div className="text-center py-16 text-gray-400">
                            <ShieldAlert className="w-10 h-10 mx-auto mb-3 opacity-30" />
                            <p className="text-sm font-medium">No log entries found.</p>
                            <p className="text-xs mt-1">Admin actions will appear here once taken.</p>
                        </div>
                    ) : (
                        <>
                            <table className="w-full text-sm">
                                <thead>
                                    <tr className="bg-gray-50 border-b border-line">
                                        <th className="text-left px-6 py-3 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Action</th>
                                        <th className="text-left px-6 py-3 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Admin</th>
                                        <th className="text-left px-6 py-3 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Target</th>
                                        <th className="text-left px-6 py-3 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Details</th>
                                        <th className="text-left px-6 py-3 text-[10px] font-bold text-gray-400 uppercase tracking-widest">When</th>
                                    </tr>
                                </thead>
                                <tbody className="divide-y divide-gray-100">
                                    {filtered.map(log => {
                                        const meta = ACTION_META[log.action] ?? {
                                            label: log.action,
                                            icon: ShieldAlert,
                                            color: "text-gray-600",
                                            bg: "bg-gray-50",
                                        };
                                        const Icon = meta.icon;
                                        const detail = formatDetails(log.action, log.details);
                                        return (
                                            <tr key={log.log_id} className="hover:bg-gray-50/60 transition-colors">
                                                <td className="px-6 py-4">
                                                    <span className={`inline-flex items-center gap-2 px-2.5 py-1 rounded-md text-xs font-bold ${meta.bg} ${meta.color}`}>
                                                        <Icon className="w-3.5 h-3.5" />
                                                        {meta.label}
                                                    </span>
                                                </td>
                                                <td className="px-6 py-4">
                                                    <p className="font-medium text-gray-800 text-xs">{log.admin_email || log.admin_id}</p>
                                                </td>
                                                <td className="px-6 py-4">
                                                    <span className="text-xs text-gray-500 font-mono bg-gray-100 px-2 py-0.5 rounded">
                                                        {log.target_id ? log.target_id.slice(0, 12) + "…" : log.target_type}
                                                    </span>
                                                </td>
                                                <td className="px-6 py-4">
                                                    <span className="text-xs text-gray-500">{detail || "—"}</span>
                                                </td>
                                                <td className="px-6 py-4 whitespace-nowrap">
                                                    <span className="text-xs text-gray-400">{formatTimestamp(log.timestamp)}</span>
                                                </td>
                                            </tr>
                                        );
                                    })}
                                </tbody>
                            </table>

                            {hasMore && (
                                <div className="flex justify-center py-4 border-t border-line">
                                    <button
                                        onClick={() => load(false)}
                                        disabled={loadingMore}
                                        className="flex items-center gap-2 px-5 py-2 text-sm font-medium text-gray-600 bg-gray-50 rounded-lg border border-line hover:bg-gray-100 transition-colors disabled:opacity-50"
                                    >
                                        {loadingMore ? <Loader2 className="w-4 h-4 animate-spin" /> : <ChevronDown className="w-4 h-4" />}
                                        Load more
                                    </button>
                                </div>
                            )}
                        </>
                    )}
                </div>
            </div>
        </ProtectedRoute>
    );
}
