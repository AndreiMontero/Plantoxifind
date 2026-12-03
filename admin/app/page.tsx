"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import {
    Database, Users, Loader2, Sprout,
    ShieldCheck, CheckCircle2, Clock, TrendingUp, BarChart2,
    FileWarning, GitMerge, ShieldAlert, ArrowRight, RefreshCcw, Download,
} from "lucide-react";
import { fetchStats, fetchAnalytics, fetchAdminLogs, AnalyticsData } from "@/lib/api";
import { Stats, AdminLog } from "@/types/api";
import ProtectedRoute from "@/components/ProtectedRoute";
import ExportModal from "@/components/ExportModal";
import { toastError } from "@/components/Toast";

// Helpers

function getTimeAgo(timestamp: string): string {
    const diffMs = Date.now() - new Date(timestamp).getTime();
    const mins = Math.floor(diffMs / 60000);
    const hours = Math.floor(mins / 60);
    const days = Math.floor(hours / 24);
    if (mins < 1) return "Just now";
    if (mins < 60) return `${mins}m ago`;
    if (hours < 24) return `${hours}h ago`;
    return `${days}d ago`;
}

const ACTION_LABELS: Record<string, string> = {
    ROLE_CHANGED: "Role changed",
    USER_DISABLED: "User disabled",
    USER_ENABLED: "User enabled",
    USER_DELETED: "User deleted",
    VERIFICATION_APPROVED: "Verification approved",
    VERIFICATION_REJECTED: "Verification rejected",
    SUBMISSION_REVIEWED: "Submission reviewed",
    DATASET_MERGED: "Dataset merged",
    DATASET_REJECTED: "Dataset rejected",
    POST_FLAGGED: "Post flagged",
    POST_DELETED: "Post deleted",
    REPORT_DISMISSED: "Report dismissed",
    SETTINGS_UPDATED: "Settings updated",
    PLANT_CREATED: "Plant created",
    PLANT_UPDATED: "Plant updated",
    PLANT_DELETED: "Plant deleted",
};

// Sub-components

function StatCard({
    label, value, sub, icon: Icon, accent, href,
}: {
    label: string; value: number | string; sub?: string;
    icon: React.ElementType; accent: string; href?: string;
}) {
    const iconColor = accent.replace(/^bg-/, "text-");
    const inner = (
        <div className={`group relative bg-surface-light border border-line rounded-lg p-5 hover:border-gray-300 hover:shadow-soft transition-all duration-200 ${href ? "cursor-pointer hover:border-primary/30" : ""}`}>
            <div className="flex items-start justify-between">
                <div>
                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-1">{label}</p>
                    <p className="text-3xl font-display font-bold text-gray-800 leading-none">{value}</p>
                    {sub && <p className="text-xs text-gray-400 mt-1.5">{sub}</p>}
                </div>
                <Icon className={`w-5 h-5 ${iconColor}`} />
            </div>
            {href && (
                <div className="mt-3">
                    <span className="text-xs text-primary font-semibold flex items-center gap-1 opacity-0 group-hover:opacity-100 transition-opacity">
                        View <ArrowRight className="w-3 h-3" />
                    </span>
                </div>
            )}
        </div>
    );
    return href ? <Link href={href}>{inner}</Link> : inner;
}

function SectionHeader({ title, icon: Icon, href }: { title: string; icon: React.ElementType; href?: string }) {
    return (
        <div className="flex items-center justify-between mb-4">
            <h3 className="text-sm font-display font-bold text-primary uppercase tracking-widest flex items-center gap-2">
                <Icon className="w-4 h-4" />
                {title}
            </h3>
            {href && (
                <Link href={href} className="text-xs text-gray-400 hover:text-primary flex items-center gap-1 transition-colors">
                    View all <ArrowRight className="w-3 h-3" />
                </Link>
            )}
        </div>
    );
}

// Main Page

export default function Home() {
    const [stats, setStats] = useState<Stats>({
        trainingQueue: 0, activeExperts: 0, flagged: 0, totalIds: 0,
        reported: 0, verifiedSubmissions: 0, datasetSamples: 0, pendingVerifications: 0,
        rejectedSubmissions: 0, expertTips: 0,
    });
    const [analytics, setAnalytics] = useState<AnalyticsData | null>(null);
    const [recentLogs, setRecentLogs] = useState<AdminLog[]>([]);
    const [loading, setLoading] = useState(true);
    const [showExport, setShowExport] = useState(false);

    async function loadData() {
        setLoading(true);
        try {
            const [statsData, analyticsData, logsData] = await Promise.all([
                fetchStats(),
                fetchAnalytics(),
                fetchAdminLogs(8),
            ]);
            setStats(statsData);
            setAnalytics(analyticsData);
            setRecentLogs(logsData.logs);
        } catch {
            toastError('Failed to load dashboard data. Please refresh.');
        } finally {
            setLoading(false);
        }
    }

    useEffect(() => { loadData(); }, []);

    const verifiedCount = stats.verifiedSubmissions ?? 0;
    const rejectedCount = stats.rejectedSubmissions ?? 0;
    const totalReviewed = verifiedCount + rejectedCount;
    const approvalRate = totalReviewed > 0
        ? Math.round(verifiedCount / totalReviewed * 100) : 0;
    const rejectionRate = totalReviewed > 0
        ? Math.round(rejectedCount / totalReviewed * 100) : 0;
    const waitingExpertReview = analytics?.dataset?.pending_submissions ?? 0;
    const readyToMerge = analytics?.dataset?.candidate_submissions ?? stats.trainingQueue ?? 0;
    const avgExpertReviewTime = analytics?.dataset?.avg_review_hours;

    return (
        <ProtectedRoute>
            {/* Header */}
            <header className="h-20 flex items-center justify-between px-8 bg-surface-light/90 backdrop-blur-md border-b border-line sticky top-0 z-10">
                <div>
                    <h2 className="text-2xl font-display font-bold uppercase tracking-tight text-primary">System Overview</h2>
                    <p className="text-sm text-gray-400">PlanToxiFind Admin Console</p>
                </div>
                <div className="flex items-center gap-3">
                    <button onClick={loadData} className="flex items-center gap-2 px-3 py-1.5 text-xs font-medium text-gray-500 bg-gray-50 rounded-lg border border-line hover:bg-gray-100 transition-colors">
                        <RefreshCcw className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`} />
                        Refresh
                    </button>
                    <button onClick={() => setShowExport(true)} className="flex items-center gap-2 px-3 py-1.5 text-xs font-medium text-white bg-primary rounded-lg hover:bg-primary/90 transition-colors">
                        <Download className="w-3.5 h-3.5" />
                        Export
                    </button>
                </div>
            </header>

            {showExport && <ExportModal onClose={() => setShowExport(false)} />}

            <div className="p-8 max-w-7xl mx-auto space-y-8">
                {loading ? (
                    <div className="flex items-center justify-center py-32">
                        <Loader2 className="w-8 h-8 animate-spin text-gray-300" />
                    </div>
                ) : (
                    <>
                        {/* Row 1: Core stats (8 cards) */}
                        <section>
                            <SectionHeader title="Quick Stats" icon={BarChart2} />
                            <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
                                <StatCard label="Posts Verified by Experts" value={stats.verifiedSubmissions} sub={`${approvalRate}% of all posts`} icon={CheckCircle2} accent="bg-green-500" />
                                <StatCard label="Active Posts" value={stats.flagged} sub="Submitted by users" icon={Clock} accent="bg-yellow-500" />
                                <StatCard label="Expert Tips" value={stats.expertTips} sub="Educational posts" icon={Sprout} accent="bg-primary" />
                                <StatCard label="Dataset Candidates" value={stats.trainingQueue} sub="Ready to merge" icon={Database} accent="bg-blue-500" href="/training" />
                                <StatCard label="Merged to Dataset" value={stats.datasetSamples} sub={`${analytics?.dataset?.species_count ?? 0} plant species`} icon={GitMerge} accent="bg-emerald-600" href="/training" />
                                <StatCard label="Experts" value={stats.activeExperts} sub="Verified accounts" icon={Users} accent="bg-accent-purple" href="/users" />
                                <StatCard label="Expert Applications" value={stats.pendingVerifications} sub="Pending PRC review" icon={ShieldCheck} accent="bg-orange-500" href="/verifications" />
                                <StatCard label="Reported Posts" value={stats.reported} sub="Flagged by community" icon={FileWarning} accent="bg-red-500" href="/reports" />
                            </div>
                        </section>

                        {/* Row 2: Pipeline health */}
                        <div className="grid grid-cols-1 gap-6">

                            {/* Pipeline health metrics */}
                            <section className="bg-surface-light border border-line rounded-lg p-6">
                                <SectionHeader title="Dataset Review Queue" icon={TrendingUp} href="/training" />
                                <div className="space-y-4">
                                    {/* Approval rate bar */}
                                    <div>
                                        <div className="flex justify-between text-xs text-gray-500 mb-1.5">
                                            <span>Expert approval rate</span>
                                            <span className="font-bold text-gray-700">{approvalRate}%</span>
                                        </div>
                                        <div className="h-2 bg-gray-100 rounded-full overflow-hidden">
                                            <div className="h-full bg-primary rounded-full transition-all" style={{ width: `${approvalRate}%` }} />
                                        </div>
                                    </div>
                                    {/* Rejection rate */}
                                    <div>
                                        <div className="flex justify-between text-xs text-gray-500 mb-1.5">
                                            <span>Expert rejection rate</span>
                                            <span className="font-bold text-gray-700">{rejectionRate}%</span>
                                        </div>
                                        <div className="h-2 bg-gray-100 rounded-full overflow-hidden">
                                            <div className="h-full bg-red-400 rounded-full transition-all" style={{ width: `${rejectionRate}%` }} />
                                        </div>
                                    </div>
                                    {/* Dataset review queue */}
                                    <div className="pt-2 grid grid-cols-2 md:grid-cols-4 gap-4 border-t border-line">
                                        <div className="text-center">
                                            <p className="text-2xl font-display font-bold text-gray-800">{waitingExpertReview}</p>
                                            <p className="text-[10px] text-gray-400 uppercase tracking-wide mt-0.5">Waiting expert review</p>
                                        </div>
                                        <div className="text-center md:border-l border-line">
                                            <p className="text-2xl font-display font-bold text-gray-800">{readyToMerge}</p>
                                            <p className="text-[10px] text-gray-400 uppercase tracking-wide mt-0.5">Ready to merge</p>
                                        </div>
                                        <div className="text-center md:border-l border-line">
                                            <p className="text-2xl font-display font-bold text-gray-800">{stats.datasetSamples}</p>
                                            <p className="text-[10px] text-gray-400 uppercase tracking-wide mt-0.5">Merged to dataset</p>
                                        </div>
                                        <div className="text-center md:border-l border-line">
                                            <p className="text-2xl font-display font-bold text-gray-800">
                                                {avgExpertReviewTime != null ? `${avgExpertReviewTime}h` : "—"}
                                            </p>
                                            <p className="text-[10px] text-gray-400 uppercase tracking-wide mt-0.5">Avg expert review time</p>
                                        </div>
                                    </div>
                                </div>
                            </section>

                        </div>

                        {/* Row 3: Recent admin actions */}
                        <section className="bg-surface-light border border-line rounded-lg overflow-hidden">
                            <div className="px-6 py-4 border-b border-line flex items-center justify-between">
                                <SectionHeader title="Recent Admin Actions" icon={ShieldAlert} href="/logs" />
                            </div>
                            {recentLogs.length === 0 ? (
                                <div className="py-10 text-center text-gray-400 text-sm">
                                    No admin actions recorded yet. Actions will appear here as admins use the console.
                                </div>
                            ) : (
                                <div className="divide-y divide-gray-50">
                                    {recentLogs.map(log => (
                                        <div key={log.log_id} className="px-6 py-3 flex items-center justify-between hover:bg-gray-50/60 transition-colors">
                                            <div className="flex items-center gap-3">
                                                <span className="text-xs font-bold text-gray-600 bg-gray-100 px-2.5 py-1 rounded-md">
                                                    {ACTION_LABELS[log.action] ?? log.action}
                                                </span>
                                                <span className="text-xs text-gray-400">by {log.admin_email || log.admin_id}</span>
                                            </div>
                                            <span className="text-xs text-gray-400 whitespace-nowrap">{getTimeAgo(log.timestamp)}</span>
                                        </div>
                                    ))}
                                </div>
                            )}
                            <div className="px-6 py-3 border-t border-line bg-gray-50/50">
                                <Link href="/logs" className="text-xs text-primary font-semibold flex items-center gap-1 hover:underline">
                                    View full audit log <ArrowRight className="w-3 h-3" />
                                </Link>
                            </div>
                        </section>
                    </>
                )}
            </div>
        </ProtectedRoute>
    );
}
